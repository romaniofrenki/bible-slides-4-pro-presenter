# Online sources

Verse text from an online Bible service, YouVersion first, for translations that can't be bundled, behind one seam that a second service fits by adding only its adapter.

Covers: SRC-11, SRC-12. Builds on SRC-1, SRC-6, SRC-7, SRC-8, SRC-10 and the [translations](../system/translations.md) and [sources](../system/sources.md) as built. The API's facts: [YouVersion research](../research/2026-12-10-youversion-api.md). The policy: [0007](../decisions/0007-online-verse-sources.md).

## Design

### Words

| Word | Means |
|---|---|
| **service** | a company's Bible API on the internet (YouVersion) |
| **provider** | the code that speaks one service's dialect: the requests it builds, the answers it reads, where its key goes, and its configuration. The only part written per service; also called its adapter |
| **library** | the shared code that runs a provider: the key, the transport, the cache, the retries, the errors, and turning answers into verse sources |
| **online translation** | one Bible a service offers to the key (`youversion:111`, NIV); in the app, one more translation next to the bundled, installed and imported ones |
| **index** | an online translation's books: their names, their chapter counts and, when the service gives them, each chapter's verse count. Fetched when the translation is loaded |
| **chapter text** | the verses of one chapter, verse 0 its title. The unit the library fetches |

### The tension, and the answer: index now, text per job

`VerseSource` is synchronous and the catalog's `load` returns a whole translation in memory. A service is asynchronous, rate limited, and its terms forbid downloading a whole Bible. But nothing before the passage builder needs the text: parsing the list needs book names, the builder needs verse counts, numbering needs the scheme. So an online translation arrives in two steps:

1. **Load** (`catalog.load`, as today): the index. The translation's info, book names and verse counts; `text(at:)` answers nil. Parsing the list, the book-name suggestions and the typed-in picker work on it unchanged.
2. **Fetch text, per plan:** before a job is built, the verses it will read are worked out by reading the list the way `Job.build` does, through a stand-in for each source that records every `text(at:)` asked of it; the library fetches those verses' chapters; the job is built over sources that hold them. The planner, the passage builder, the numbering and the splitter don't change: they still see a synchronous `VerseSource` with its text in memory.

In SlidesCore, these additions:

| Addition | What it is |
|---|---|
| `protocol FetchingVerseSource: VerseSource` | One member: `withText(of locations: Set<VerseLocation>) async throws -> any VerseSource`: a source holding the text of every chapter `locations` touch, and answering as this one does elsewhere. Its own `text(at:)` answers nil |
| `Job.withText(_ sources: [any VerseSource], typedIn: (any VerseSource)?, names: BookNames) async throws -> (sources: [any VerseSource], typedIn: (any VerseSource)?)` | The same sources and typed-in source, each `FetchingVerseSource` among them replaced by its `withText` for the verses this job reads from it. Sources are matched by their translation's ID, so a translation that is both shown and typed in is fetched once, for both; a typed-in translation that isn't shown (the CLI's `--typed-in`) is fetched too, since the builder asks it whether verses exist. Throws `TextFetchError` (`translationID`, the underlying error; its sentence is the underlying one's) for the first source whose fetch fails; the others' fetches are left to finish (the library shares a chapter's fetch between plans, so none is cancelled) |
| `VerseSource.hasVerse(at:) -> Bool` | Whether the translation has the verse, with text or not yet fetched. A requirement with a default, `text(at:) != nil`, so every existing source is unchanged; `OnlineTranslation` answers from its index (verse 1 up to the chapter's count). The app's reference builder (IN-10), which lists the typed-in translation's verses, asks this instead of `text(at:)`; the passage builder doesn't (it reads fetched sources) |
| `TransientError` and `Explanation.isTransient(_:)` | `protocol TransientError: Error` with `var isTransient: Bool { get }` (default true): a failure that may pass by itself, per value (`OnlineError` is transient for six of its cases). `Explanation.isTransient` is true for a `TransientError` whose `isTransient` is true, and for a `TextFetchError` whose underlying error is one |

How it finds the verses: every distinct source is wrapped in a recording stand-in that answers a placeholder for every verse 1 up to its verse count and for every chapter's verse 0, and records each location asked; every entry is read as `build` reads it (the parser and `PassageBuilder`, no measuring); each source is then fetched for what its stand-in recorded. The stand-ins ask exactly what `build` will ask, numbering's mapping included, so the two can't drift apart. Missing verses are asked for too; the fetched chapter answers nil for them, as a bundled gap does.

**Which source goes where:** the plan's `typedIn`, which the reference builder (IN-10) and the book-name suggestions read, stays the *loaded* source, so `hasVerse` answers from the whole index; only `Job.Resources` gets the fetched ones.

**The callers resolve fallbacks first, then fetch, and fetch again after any substitution.** The app's `Planner.plan` ([planning](../system/planning.md)): after loading, it calls `withText`; when it throws, the failing translation is treated as one that couldn't be loaded, for this plan only (language 2's is left out; language 1's is replaced by the default translation, which may change the typed-in translation and so the mapping), and `withText` runs again over the new set. Each round removes one online source, so it ends. The failure's sentence shows in the notice the app already has for a failed load. `slides-cli make` has no fallback: the failure ends the run with its sentence.

**Failures that may pass are tried again, without flooding the service.** The app's planner remembers a failed load as today, except one for which `Explanation.isTransient` is true; it never remembers a failed fetch (a fetch is per plan). So the next plan tries again: after the network returns, or a key is saved. Keystrokes don't become requests: after a request fails with `offline`, `connectionFailed`, `rateLimited`, `serviceFailed` or `badKey`, the library answers the same error without a request for 30 s ([below](#the-library-onlinelibrary)). Transient: `noKey`, `badKey`, `offline`, `connectionFailed`, `rateLimited`, `serviceFailed`. Not transient: `notAvailable`, `notFound`, `unreadable`, `notAllowedHost`, `networkInTests`.

### Module layout

A new library target, **`OnlineSources`** (`Sources/OnlineSources/`), depending on `SlidesCore` only and on the system's `Foundation` and `Security`. `BibleSources` depends on it (the catalog lists and loads online translations); the app reaches it through the catalog and the Keychain store for the key; the CLI makes its own libraries ([below](#the-command-line)). No third-party code; nothing from a YouVersion SDK or sample.

```
Sources/OnlineSources/
  OnlineProvider.swift        the adapter interface, and the types it speaks in
  OnlineProviders.swift       the list of the app's providers (one line each)
  OnlineLibrary.swift         the library: one provider, run
  OnlineTranslation.swift     the FetchingVerseSource
  OnlineError.swift           every failure, each its sentence
  Transport.swift             the transport seam, the URLSession transport, the no-network guard
  KeyStore.swift              the key seam: Keychain, environment, memory
  HTTPCache.swift             answers kept in memory while Cache-Control allows
  Providers/YouVersion.swift  the YouVersion adapter and its configuration
```

`TestSupport` gets what every online test uses: `FakeTransport`, `OnlineFixtureBible` and the provider contract (below).

### The adapter interface

```swift
public protocol OnlineProvider: Sendable {
    /// Who the service is and how the app uses it (below).
    var service: OnlineService { get }
    /// The request with the key attached: a header, a query item, the service's way.
    func authorize(_ request: URLRequest, key: String) -> URLRequest
    /// The translations the key may use in one language, one page; `page` is the previous page's token.
    /// Called once per language; a service without a language filter answers its whole list each time, and the library keeps only the service's languages.
    func translations(language: String, page: String?) -> OnlineCall<OnlinePage>
    /// One translation's details, for a service whose listing leaves something out; nil (the
    /// default, in an extension) when the listing holds everything.
    func translation(_ id: String) -> OnlineCall<OnlineListing>?
    /// One translation's books.
    func index(of translation: String) -> OnlineCall<OnlineIndex>
    /// One chapter's verses, verse 0 its title; a verse without words is left out.
    func chapter(_ chapter: Int, of book: Book, in translation: String) -> OnlineCall<[Int: String]>
}

public struct OnlineService: Sendable {
    public var id: String                       // "youversion": the IDs' prefix, the key's name
    public var name: String                     // "YouVersion": in every sentence
    public var host: String                     // "api.youversion.com": the only host it may reach
    public var needsKey: Bool
    public var languages: [String]              // listed, in this order: ["ru", "en"]
    public var numberings: [String: Numbering]  // by the service's translation ID, where the guess is wrong
}

public struct OnlineCall<Value>: Sendable {
    public static func request(_ request: URLRequest, decode: @escaping @Sendable (Data) throws -> Value) -> Self
    public static func answer(_ value: Value) -> Self   // for a service with no such endpoint: no request
}

public struct OnlinePage: Sendable { public var translations: [OnlineListing]; public var nextPage: String? }
public struct OnlineListing: Sendable { public var id, name, abbreviation, language: String; public var attribution: String? }
public struct OnlineIndex: Sendable {
    public struct BookEntry: Sendable { public var name: String; public var chapters: Int; public var verseCounts: [Int]? }
    public var books: [Book: BookEntry]          // books the app doesn't know are left out
}
```

Every member earns its place:

- **`service`**: who the service is, in one value: the library sends only to `https://` + `host` and refuses anything else before it leaves; the ID prefixes the translations' IDs and names the key; the name goes in every sentence; `needsKey` false lets a keyless service run without `noKey`; `languages` and `numberings` are its configuration, kept with the adapter so nothing outside it changes for a new service.
- **`authorize`**: services put the key in different places (`X-YVP-App-Key`, `Authorization: Bearer`, `api-key`). Kept apart from the calls so no call, and so no cache key, holds the key. Not called when `needsKey` is false.
- **`translations`**: what the key may use, with each one's details and copyright notice. Paged, because services page their lists.
- **`translation`** (optional): one translation's details, for a service whose listing leaves something out (YouVersion's listing has no copyright notice; only `GET /v1/bibles/{id}` has it). When a provider gives it, `load` reads the translation from it instead of the listing. A default `nil` in a protocol extension, so a provider whose listing holds everything writes nothing.
- **`index`**: names and chapter counts, with verse counts when one request gives them. A service that gives verse counts only per chapter leaves them nil: the library then counts each chapter's verses from its text when it is fetched ([below](#the-library-onlinelibrary)).
- **`chapter`**: the text. A chapter, not a passage: every service has chapters; one request covers a whole entry however much of the chapter it uses, and caches well while a list is typed.
- **`OnlineCall.answer`**: a service with no listing or index endpoint (the ESV API has neither) answers from its adapter's own data, with no request.

A provider is pure: no state, no network, no async. Its `decode`s are tested with made-up bytes in its service's shape, and the whole library over it with a fake transport. What it never does: send, retry, cache, read the key, map statuses to errors, or clean text beyond removing its own markup.

**`OnlineProviders.all`** lists the app's providers (`[YouVersion()]`); the app and the CLI make one library for each. A second real service is its adapter file plus its line here; the test-only one in the [swap test](#tests) needs not even that.

### The library (`OnlineLibrary`)

An actor, one per provider: `init(provider: any OnlineProvider, keys: any KeyStore, transport: any Transport)`.

| Member | Does |
|---|---|
| `service` | the provider's |
| `translations() async throws -> [OnlineListing]` | every page of the listing, for each of the service's languages in order, each translation once; only listings in the service's languages are kept |
| `load(_ translation: String, numbering: Numbering?) async throws -> OnlineTranslation` | its details (the provider's `translation` call when it gives one, a 403 or 404 on it `notAvailable`; else its listing, from `translations()`, through the cache; not listed is `notAvailable`), its index, and the numbering: the one given (the catalog's stored choice), else the service's `numberings[translation]`, else the language's guess (`rsc` for `ru` and `uk`, `eng` otherwise, as for an installed Bible) |

Inside, every call goes the same way:

1. **The key** from the key store, read on every call, so a new key works at once; none is `noKey` (unless the service needs none). When the key read differs from the one before, the cache is emptied first: the service's answers depend on the key (`Vary: X-YVP-App-Key`).
2. **The cache**: a fresh answer kept from before is used, with no request. A call that is an `answer` is used as it is.
3. **The cool-down**: for 30 s after a request failed with `offline`, `connectionFailed`, `rateLimited`, `serviceFailed` or `badKey`, every call that would send a request fails with that error at once (a test clock). A new key ends it.
4. **The request**: `authorize`d, checked for `https` and the service's host, sent through the transport, at most 4 at a time per library; a chapter already being fetched is awaited, not asked again.
5. **The status**, the same for every service: 2xx is decoded; 401 `badKey`; 403 `notAvailable`; 404 for a chapter is an empty chapter (every verse nil), for anything else `notFound`; 429 `rateLimited` at once (no waiting: the app's plans aren't cancelled, and the next plan tries again); 5xx is tried once more after 1 s, then `serviceFailed(status)`; anything else `serviceFailed(status)`. A transport error is `offline` when it means no network (`URLError` `.notConnectedToInternet`, `.networkConnectionLost`, `.cannotFindHost`, `.cannotConnectToHost`, `.timedOut`, `.dnsLookupFailed`, `.dataNotAllowed`), else `connectionFailed`; neither carries the system's description, whose URL could hold a key in a query.
6. **Decoding** through the call's `decode`; a failure is `unreadable`, with the decoder's reason in the service's terms (`no "data"`), never the bytes.
7. **Cleaning** each verse and title with `TextCleaner.online` ([SRC-8](#cleaning-src-8)).

**`OnlineTranslation`** is the `FetchingVerseSource`: its `translation` (with `attribution`, below), `bookName` and `verseCounts` from the index. A book whose verse counts the index lacks answers 300 for each chapter before its text is fetched (`OnlineTranslation.unknownVerseCount`, the largest verse number the app reads anywhere, as the import's caps; such a service's chapters may hold no more), so the stand-in records whole chapters. `withText(of:)` fetches every chapter the locations touch (in parallel, within the library's limit) and returns a `TranslationData` with the index's books and names, those chapters' verses, and every other chapter padded with `null`s to its verse count, so `verseCounts` stays the index's; where the index had none, a fetched chapter's count is its last verse and an unfetched chapter's is 0.

### Errors (`OnlineError`)

An `ExplainedError`, one sentence each, with the service's and the translation's names:

| Case | Sentence |
|---|---|
| `noKey(service:)` | `no API key for YouVersion: add it in the Translations sheet` (the CLI says `set YOUVERSION_API_KEY` instead) |
| `badKey(service:)` | `YouVersion doesn't accept this API key` |
| `offline(service:)` | `can't reach YouVersion: check the internet connection` |
| `connectionFailed(service:)` | `the connection to YouVersion failed: try again` |
| `rateLimited(service:)` | `YouVersion is asking the app to slow down: try again in a minute` |
| `notAvailable(service:, translation:)` | `"New International Version" isn't available to this YouVersion API key` (the ID when there's no name) |
| `notFound(service:, what:)` | `YouVersion has no translation 999` |
| `serviceFailed(service:, status:)` | `YouVersion couldn't answer (error 503)` |
| `unreadable(service:, reason:)` | `YouVersion's answer couldn't be read: no "data"` |
| `notAllowedHost(service:, host:, allowed:)` | `the app only talks to api.youversion.com, not example.com` (a provider's slip; never seen by a user) |
| `networkInTests` | `a test tried to reach the network: use FakeTransport` |

### The transport and the guard

`protocol Transport: Sendable { func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) }`. Two adapters:

- **`URLSessionTransport`**: an *ephemeral* `URLSession` with `urlCache` nil, no cookies and a 20 s timeout, so the system writes nothing the service sends to disk. Inside a test process (XCTest or Swift Testing loaded) it throws `networkInTests` unless `YOUVERSION_LIVE=1`: the default suite can't reach the network even by mistake. The CLI binary that some CLI tests run as a child process isn't a test process; no such test uses an online ID, and the CLI's in-process tests give it a `FakeTransport` through `CommandEnvironment`.
- **`FakeTransport`** (TestSupport): answers from a table of (path and query → status, headers, body), records every request, and fails on one it has no answer for.

### The key (`KeyStore`)

`protocol KeyStore: Sendable { func key(for service: OnlineService) -> String? }`. Three adapters:

| Adapter | Where | Used by |
|---|---|---|
| `KeychainKeyStore` | a generic password, service `Bible Slides`, account the service's ID. It also has `setKey(_:for:)` (nil deletes), which the app calls directly | the app |
| `EnvironmentKeyStore(environment:)` | `<ID>_API_KEY`, else `<ID>_API` (`YOUVERSION_API_KEY`, `YOUVERSION_API`), from the environment it is given (the CLI's `CommandEnvironment`, not the process's) | the CLI, the live tests |
| `MemoryKeyStore` | a dictionary | every other test |

The key is never logged, printed, put in a sentence or a URL the cache keys on, or written to a file of the app's. No test touches the Keychain: `KeychainKeyStore` is checked by hand at the app gate.

### The cache (`HTTPCache`)

In memory, never on disk, per library; gone when the app quits. An answer is kept only when its `Cache-Control` has a `max-age` and neither `no-store` nor `no-cache`, for that long (YouVersion says an hour); keyed by the request's URL before `authorize`; 4xx and 5xx are never kept. Expired answers are dropped whenever one is added. No `ETag` revalidation in the first version.

### YouVersion (`Providers/YouVersion.swift`)

The whole adapter, its configuration included:

- **`service`**: `youversion`, `YouVersion`, `api.youversion.com`, needs a key, languages `["ru", "en"]`, numberings: `143` (НРП) is `rsc` with the correction `ROM 16:25-27` → `ROM 14:24-26`. NIV (`111`) is `eng`, as the guess gives. No Bible ID is anywhere else.
- **`authorize`**: the header `X-YVP-App-Key`.
- **`translations`**: `GET /v1/bibles?language_ranges[]=<lang>&page_size=99[&page_token=…]`; each Bible gives the ID (`111`, a number written as a string), the name (`localized_title`, else `title`), the abbreviation (`localized_abbreviation`, else `abbreviation`), the language (`language_tag`), the notice (`copyright`, else `promotional_content`, else nil; the live listing sends both as null).
- **`translation`**: `GET /v1/bibles/<id>`, the same Bible shape with its notice: `copyright`, else `promotional_content`, as plain text.
- **`index`**: `GET /v1/bibles/<id>/index`; per book its USFM code (others left out), its name, its chapter count (the numbered chapters; `INTRO` isn't one) and verse counts (each numbered chapter's largest verse number). **The name** is the book's `abbreviation` when that is a whole word (no `.` and no `~`), else its `title`: NIV gives `Genesis`, `1 Samuel`, `Psalm`, `John`; НРП gives `Бытие`, `Псалтирь`, `От Иоанна`, the forms its own references use (`От Иоанна 3:16`).
- **`chapter`**: `GET /v1/bibles/<id>/passages/<BOOK>.<c>?format=html&include_headings=false&include_notes=false`, decoded with Foundation's `XMLParser` over the `content` wrapped in one root element: each `yv-v` marker starts a verse; the words before the first marker, inside `<div class="d">`, are verse 0; `yv-vlbl`, `yv-n` (notes) and `yv-h` (headings) give nothing, in case they come anyway; every other element gives its words; a paragraph or line break between words is a space. A verse with no words is left out.

### Cleaning (SRC-8)

The provider removes its own markup and nothing else; `TextCleaner.online` then collapses whitespace (one space, none at the ends). Red letters, the divine name and added words give their words unmarked, as the KJV's do; footnotes and headings give nothing, as in every bundled file; poetry lines join with a space; a Psalm's title before verse 1 is verse 0, as in the bundled files, and НРП's title in verse 1 stays verse 1, as the Synodal's does. No dash, quote or letter is changed.

### Book names (SRC-7) and verse counts

From the index ([rule above](#youversion-providersyouversionswift)), so the references on slides read `Псалтирь 23` in НРП and `Psalm 23` in NIV, and the builder's whole-chapter and to-the-end ranges use the translation's own counts. The list is parsed with the online translation's names added to the standard ones, as for any loaded translation.

### Numbering (SRC-10)

From the configuration or the guess ([above](#the-library-onlinelibrary)), changeable in the Translations sheet as an installed Bible's is (`TranslationCatalog.setScheme`, stored in the store's choices by the translation's ID). NIV matches `eng` in every chapter; НРП matches `rsc` but for the doxology of Romans, which its correction covers ([research](../research/2026-12-10-youversion-api.md#the-keys-bibles-evidence-confirmed)).

### The catalog

`TranslationCatalog.init` takes the online libraries too (`online: [OnlineLibrary] = []`), so tests pass none or one over a fake transport.

- **`entries()`** stays local: the bundled, installed and imported, never waiting on the network (SRC-6).
- **`onlineEntries() async -> OnlineEntries`** gives the group `.online` and its problems: `entries`, each library's translations, by name, ID `<service>:<translation>` (`youversion:111`, which no bundled or imported ID can be, as `propresenter:` can't; built and read only by `OnlineService.translationID(_:)` and `translation(in:)`), `shortName` the abbreviation, `scheme` the one in use, `schemeCanChange` true, `state` `.available`, `attribution` the notice; and `problems`, by service ID, the sentence of each library whose listing failed (it gives no entries). The app merges both, the online group after the imported.
- **`load(_:)`** of an online ID asks its library with the stored choice and returns the `OnlineTranslation`. `load` returns `any VerseSource` instead of `TranslationData`; its callers already take the protocol or change with it. A failed online load doesn't mark the entry unavailable.
- **`setScheme`** stores an online translation's numbering in the choices, as for an installed Bible.

### The command line

`slides-cli make` resolves an argument of the form `<service>:<id>`, where the service is one of `OnlineProviders.all` (before `isPath`, so `youversion:143` isn't taken for a bundled ID), through a library made with `EnvironmentKeyStore` over the command's environment and the environment's transport (`URLSessionTransport`, or a fake in tests); `make` becomes `async` and calls `Job.withText` before building. `slides-cli online` lists each provider's translations for its key: ID, abbreviation, language and name, one per line. Every failure ends the run with its sentence and the exit code of an unknown translation.

### Attribution

`TranslationInfo` gets `attribution: String?`: the copyright notice its licence asks to be shown with its text. Nil for the bundled, installed and imported translations (the bundled files' bytes don't change: an optional nil isn't written); for an online translation, its notice when it was loaded (from its details when the provider gives them, else its listing). A listing may leave it out (YouVersion's does), so `onlineEntries()` stays listing-only, with no request per translation, and its entries' `attribution` may be nil.

- **In the exported presentation:** one more slide at the end, made at export and not in the plan, so the review, the preview's entries and the idle decisions don't change. `Job.Resources.attributionGroup() throws -> DeckGroup?` (SlidesCore) gives it when any source has an attribution: the group `©` and the translations' short names (`© NIV, НРП`), no entry, the colour `#808080`, in the list's layout. Its slides are planned by `SlidePlanner` from one unit whose text in each language is that translation's notice, its line breaks as spaces (empty for one without), with no verse number and no reference, in the mode `As Many as Fit`: a notice longer than its box runs on over more slides as a long verse does (SPL-5), so it never overflows but for a word too wide, which is marked as on any slide. It can throw only what the plan's build would have thrown first. The app's export and `slides-cli make` append it to the deck they write, the one line each adds. The export sheet says the presentation ends with the notice; the CLI's report lists the group like any other.
- **In the app:** the Translations sheet shows a chosen online translation's notice under it, read from the loaded translation (`TranslationCatalog.load` → `info.attribution`, so the details call for a provider that has one), not from the listing's entry; a row not yet loaded shows none.

It is covered by SRC-11's wording (the notice goes with the text) and built because the service's guides ask for it; a line on every slide is proposed, not built ([open questions](#open-questions)).

### Use within the service's terms

What the app does, after the service's public guides ([research](../research/2026-12-10-youversion-api.md)); the Bibles' licences are between the service and the key's holder, the user:

- **The copyright notice with the text:** the attribution slide and the sheet.
- **The text unchanged:** only markup is removed and whitespace collapsed (SRC-8).
- **No bulk download, no own copy, no permanent storage; reuse only while `Cache-Control` allows:** only the chapters a list uses, kept in memory for their `max-age`; nothing written to disk by the app or the system (ephemeral session, no `URLCache`). The `.pro` file is the user's own output, written where the user says.
- **A key per app holder:** each user types their own; none ships with the app or the repo.
- **Free:** the app is free and open source, with no ads.

### The Translations sheet

A new group, `Online`, under the imported ones ([app](../system/app.md#the-translations-sheet-src-4-src-5)), shaped with impeccable before its ticket, following [DESIGN.md](../../DESIGN.md):

- **The key:** `YouVersion API key`, a secure field with `Save`; once saved, the field shows `Saved` with `Remove`, never the key. Saving or removing makes the planner try the online translations again.
- **Its state, one line:** no key; checking; `25 translations available to this key`; or the failure's sentence.
- **The translations:** each row as an installed Bible's (name, abbreviation, language, the numbering picker), with its notice under it in the secondary text style, once the translation is loaded (the listing may have none; see [Attribution](#attribution)).
- **The pickers** list the online translations after the others. Choosing one that then fails shows the existing failed-load notice and falls back.
- **Relisting:** an online entry never makes the sheet's listing stale (`listingIsStale` asks it of installed Bibles, whose files change); the online group is listed when the sheet opens and after the key changes.

### Offline (SRC-6)

SRC-6 still holds for every translation that is on the Mac: bundled, installed and imported ones never touch the network. With no network, the online group shows its sentence; a list in an online translation falls back as an unloadable one does, with the sentence; the bundled translations plan and export as before. Nothing online is kept for offline use.

### Tests

- **No network:** every test uses `FakeTransport`; `URLSessionTransport` refuses inside a test process, and a test checks that refusal.
- **Made-up fixtures:** `OnlineFixtureBible` (TestSupport) is a made-up Bible in code: three books of invented words, a Psalm with a title, a missing verse, a chapter of 30 verses, a book name with a dot in its abbreviation. Each provider's test fixture serves it in its service's real JSON and HTML shape. No recorded answer is committed.
- **The provider contract** (`ProviderContract` in TestSupport): given a provider and its fixture, the library over a `FakeTransport` lists the made-up Bible however many pages the fixture serves it over (a dropped page is caught by the listing's comparison; one unpaged request passes), loads it with the right names and counts, gives every verse's text and verse 0, a missing verse as nil, a 404 chapter as empty, and each status and transport failure as its `OnlineError`; no request goes to another host; the key appears in no recorded URL. Each provider's test file runs it in one line.
- **The swap test (SRC-12):** the library's own tests run over a test-only provider, `PlainJSONProvider` (in TestSupport: paths `/api/v2/…`, the key in `Authorization: Bearer`, its own JSON, an index with chapter counts only). The proof that a service needs only its adapter is a third test-only provider, `FixedListProvider`, added alone in its own PR: a keyless service (`needsKey` false) whose listing is an `OnlineCall.answer` (no listing endpoint, as the ESV API), with yet another URL scheme and JSON shape. It passes the same contract; adding it changes no file outside its own two (it and its fixture), shown by `git diff --stat` in the gate. Building it found one check in the contract that assumed a listing is always requested (E10-T10 relaxed it in its own PR first).
- **The core:** `Job.withText` with an in-memory fetching source: the verses asked for (one entry, a range to a chapter's end, a whole chapter, a Psalm's title, a reference mapped into a second translation, a typed-in translation that isn't shown), one fetch per translation shown and typed in, a failure naming its translation, and a job built over the result equal to one built over the whole translation.
- **The catalog, the planner and the CLI** over a library with a fake transport: the online group, load, the fallback and a second fetch after it, a transient failure tried again on the next plan, the sentence, offline.
- **Live tests:** run only with `YOUVERSION_LIVE=1`, reading the key from the file in `YOUVERSION_ENV_FILE` (default: the main checkout's `.env`), skipped otherwise with a reason naming the ticket: John 3:16, Psalm 3 (a title), a range across a chapter's end, in each of NIV and НРП the key has; checked for shape (verse 0, counts, non-empty text), never against a committed copy.

## Decisions

| What | Why |
|---|---|
| Index at load, text per job, through `FetchingVerseSource` and `Job.withText` | the planner, the builder, numbering and the splitter stay synchronous and unchanged; nothing downloads a whole Bible |
| The verses needed are found by reading the list through recording stand-ins, the typed-in source included | they ask exactly what `build` asks, mapping included, so the two can't drift; no second copy of the builder's logic |
| Callers resolve fallbacks, then fetch again | a fallback can change the typed-in translation and so the mapping; fetching again is simple and always right |
| `TransientError` in SlidesCore | the planner must retry a network failure but not a broken file, without knowing what a network is |
| A chapter is the unit fetched | every service has chapters; one request covers an entry and the typing that leads to it |
| One target, `OnlineSources`, under `BibleSources` | the catalog needs it; `SlidesCore` stays free of the network |
| Three calls, `authorize` and `service`; verse counts optional; `OnlineCall.answer`; `needsKey`; configuration on `service` | the least that lists, loads and reads a service, and fits the services seen (YouVersion, the ESV API, keyless ones) without a change outside the adapter. A service that asks for a usage report per display (API.Bible's FUMS, likely) needs a hook the library doesn't have yet |
| Status codes mapped in the library | their meanings are HTTP's; a hook for a service that differs can come with one |
| HTML decoded with `XMLParser` inside the YouVersion adapter | only the HTML marks verses; the answers are well-formed with no entities; a shared markup layer would only pass calls through |
| The listing drives the online group | the service's guide: build the choice from what the key may use; no ID in shared code |
| Memory cache by `Cache-Control`, emptied on a new key; ephemeral session | the guides: reuse only while allowed, no permanent storage; answers depend on the key |
| Answers kept only as the service's `Cache-Control` allows, with no keep time of our own; a service without `max-age` is asked again each time (every chapter on every fetch) | the services' terms allow reuse only as their headers say; a keep time of ours would break them. A service that needs one can say so in its headers |
| No waiting on 429; a 30 s cool-down after a failed request instead | plans aren't cancelled; a wait would stall every keystroke's plan, and a retry per keystroke would prolong the limit |
| `VerseSource.hasVerse` with a default | the reference builder lists an online typed-in translation's verses before any is fetched; no existing source changes |
| The key in the Keychain (app) and the given environment (CLI) | never in a file of the app's or the repo |
| `URLSessionTransport` refuses in a test process | the default suite can't reach the network, even by a test's mistake |
| The attribution slide made at export, not in the plan | the guides ask for the notice with the text; made at export, it changes neither the planner nor the review; a line on every slide needs a box the theme doesn't have |
| Book name: the abbreviation when it is a whole word, else the title | gives the forms each translation's own references use (`Psalm`, `От Иоанна`) |
| NLT not built | not on the platform; another provider can add it |

## Open questions

- **The licences (user):** each Bible's licence is accepted in the YouVersion Platform portal by the key's organization (the API shows none accepted yet for NIV and НРП). Whether it covers a desktop app, projection in a church service and a presentation file saved on disk, what the notice must contain and where (every slide, once), how much text may be shown at once, and whether footnotes must be reachable, are for the licence holder to settle with the publisher; the run's report lists the points to check.
- **A copyright line on every slide** (proposed row, OUT area): the notice, or the abbreviation, in a box of its own on each slide.
- **An offline copy** (proposed row, SRC area): keeping the chapters of a saved list for a service without network, if a licence allows it.
- **NLT:** not on YouVersion; another service would be a new provider.
