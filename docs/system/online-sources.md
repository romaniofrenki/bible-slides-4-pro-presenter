# Online sources

Verse text from an online Bible service, behind one seam that a second service fits by adding only its adapter. Everything here is in the library target `OnlineSources` (`Sources/OnlineSources/`), which depends on `SlidesCore` only and on the system's `Foundation`, `Security` and `MachO`; no third-party code, nothing from a service's SDK. `BibleSources` depends on it: the catalog lists and loads online translations through the libraries it is given ([sources](sources.md#the-catalog-translationcatalog-and-the-store-translationstore)); `TestSupport` (for `FakeTransport`, `OnlineFixtureBible`, `ProviderContract` and the plain JSON provider) and the tests do too. Built so far: the adapter interface, its parts, the library that runs any provider, the verse source it loads, the catalog's online group, the YouVersion adapter and the command line's online IDs ([command line](cli.md#an-online-translation)). The app's libraries are still to come: [design](../designs/online-sources.md).

## The adapter interface (`OnlineProvider`)

A **provider** speaks one service's dialect and is the only code written per service. It is pure: no state, no network, no async; it never sends, retries, caches, reads the key, maps statuses to errors, or cleans text beyond removing its own markup.

- `service: OnlineService`: who the service is: `id` (the prefix of its translations' IDs and the name of its key), `name` (in every sentence), `host` (the only host the library may send to, over `https`), `needsKey`, `languages` (listed in this order) and `numberings` (by the service's translation ID, where the language's guess is wrong). `translationID(_:)` builds a translation's app ID (`youversion:111`) and `translation(in:)` reads the service's own ID back (nil for another service's ID); nothing else builds or parses that form. `numbering(for: OnlineListing) -> Numbering` gives a listed translation's numbering when none is chosen: `numberings`' entry, else the language's guess; the library and the catalog both use it.
- `authorize(_:key:)`: the request with the key attached the service's way: a header or a query item. Kept apart from the calls, so no call's request, and so no cache key, holds the key; the contract checks that none does (URL, headers, body).
- `translations(language:page:) -> OnlineCall<OnlinePage>`: one page of the translations the key may use (`OnlineListing`: `id`, `name`, `abbreviation`, `language`, `attribution`), with the next page's token.
- `translation(_:) -> OnlineCall<OnlineListing>?`: one translation's details, for a service whose listing leaves something out (YouVersion's has no notice). Optional: a protocol extension gives `nil`, so a provider whose listing holds everything writes nothing. When given, `load` reads the translation from it instead of the listing.
- `index(of:) -> OnlineCall<OnlineIndex>`: each book's name, chapter count and, when one request gives them, verse counts; books the app doesn't know are left out.
- `chapter(_:of:in:) -> OnlineCall<[Int: String]>`: one chapter's verses, verse 0 its title.

An `OnlineCall` is either `.request(URLRequest, decode:)`, unauthorized, with how to read a 2xx body, or `.answer(value)` for a service with no such endpoint: no request is sent. Its form is internal to the target; only the library reads it.

**`OnlineProviders.all`** (`OnlineProviders.swift`) lists the app's providers, one line each: `[YouVersion()]`. A service's configuration and its translations' IDs are only in its adapter; its name only there and in this list, but for the live tests' switch `YOUVERSION_LIVE` in the transport's guard and examples in doc comments.

## YouVersion (`Providers/YouVersion.swift`)

The whole adapter and its configuration, from the [research](../research/2026-12-10-youversion-api.md)'s shapes.

- **`service`**: `youversion`, `YouVersion`, `api.youversion.com`, needs a key, languages `["ru", "en"]`; numberings: `143` (НРП) is `rsc` with the correction `ROM 16:25-27` → `ROM 14:24-26` (Romans' doxology); NIV (`111`) is left to the guess, `eng`.
- **`authorize`**: the header `X-YVP-App-Key`.
- **`translations`**: `GET /v1/bibles?language_ranges[]=<lang>&page_size=99[&page_token=…]` (`data`, `next_page_token`, fields read snake case): the ID (a number, written as a string), the name (`localized_title`, else `title`), the abbreviation (`localized_abbreviation`, else `abbreviation`), the language (`language_tag`, as given: `en` for NIV, `ru` for НРП, live; the adapter doesn't normalize it) and the notice (`copyright`, else `promotional_content`, else nil), though the live listing sends both as null for the key's Bibles.
- **`translation`**: `GET /v1/bibles/<id>`, one Bible in the listing's shape, read the same way, with its notice: the first of `copyright` and `promotional_content` that isn't blank, without whitespace at its ends, its line breaks kept (plain text, live; the attribution slide turns them into spaces). The same rule reads the listing's notice.
- **`index`**: `GET /v1/bibles/<id>/index`: per book with a USFM code the app knows, its name (the `abbreviation` when it has no `.` and no `~`, else the `title`: `Psalm` in NIV, `Псалтирь` in НРП), its numbered chapters (an `INTRO` isn't one) and each one's largest verse number as its verse count; when a numbered chapter lists no verse, the book's verse counts are nil and the library counts them from the text.
- **`chapter`**: `GET /v1/bibles/<id>/passages/<BOOK>.<c>?format=html&include_headings=false&include_notes=false`; the answer's `content` is wrapped in one root element and read with Foundation's `XMLParser`: each `yv-v` marker (`v="16"`) starts a verse; words before the first marker inside a `d` block (a Psalm's title) are verse 0, any others before it nothing; `yv-vlbl` (labels, `[21]` for a missing verse), `yv-n` (notes, with everything inside) `yv-h` (headings) and the editorial blocks (`iex`, `qa`, `sp`, `ms`, `ms1`, `ms2`, `mr`, `r`, `sr`, `cl`, `cd`) give nothing; every other element (`wj`, `nd`, `add`, `it`, `qs`, `tl`) gives its words; a `div`'s start and end are a space, so poetry lines join with one; a verse with only whitespace is left out. A title holding a marker (НРП's) is that verse. HTML that isn't well formed is `unreadable` (`its "content" isn't well-formed HTML`).

## The library (`OnlineLibrary`)

An actor, one per provider: `init(provider:keys:transport:now:sleep:)`; `now` (the clock) and `sleep` (the wait before a 5xx is tried again) default to the system's, and tests give their own.

| Member | Does |
|---|---|
| `service` | the provider's |
| `translations() async throws -> [OnlineListing]` | every page of the listing, for each of the service's languages in order, each translation once (by ID, the first kept). Paging stops when the provider gives no next page or a token it gave before. Each listing's `language` is normalized here, once, to the two-letter lowercase code the core matches on: the primary subtag, a three-letter ISO 639-2 code mapped by Foundation's `Locale.LanguageCode` (`ru-RU`, `RU`, `rus` are `ru`; `en-US`, `eng` are `en`); a tag with no two-letter code is kept, lowercased. So the numbering guess and the splitter see the same code for every service |
| `load(_ translation: String, numbering: Numbering?) async throws -> OnlineTranslation` | the translation's details: when the provider gives a `translation` call, from it (its language normalized as the listing's; a 403 or 404 is `notAvailable` with the ID) and no listing is read; else its listing (from `translations()`; not listed is `notAvailable` with the ID). Then its index, and its numbering: the one given, else (`service.numbering(for:)`) the service's `numberings[translation]`, else `Numbering.guessed(language:)` (SlidesCore: `rsc` for `ru` and `uk`, `eng` otherwise, the import's rule too) |
| `chapter(_:of:in:named:)` (internal) | one chapter, for `OnlineTranslation`; `named` is the translation's name, for `notAvailable` |

Every call goes the same way:

1. **The key**, read from the key store on every call (none, or empty, is `noKey`; not read when the service needs none). A key other than the last one read empties the cache and ends the cool-down. A call that is an `answer` is then used as it is.
2. **The cache**: a fresh answer kept for the request's method, URL and body (before the key is attached; not its headers) is used, with no request.
3. **The cool-down**: for 30 s after a request failed with `badKey` (a 403 on the listing too), `offline`, `connectionFailed`, `rateLimited` or `serviceFailed`, every call that would send a request fails with that error at once, and so does a request that was waiting for its turn when the cool-down started (an answer still in the cache is still used). A failure under a key that has since been replaced starts none.
4. **The request**: `authorize`d, then refused with `notAllowedHost` unless it goes over `https` to the service's host (the `host` shown is `http://…` for a request that isn't `https`); at most 4 open at once per library (the others wait their turn); a request with the same method, URL and body already being sent with the same key is awaited, not sent again, whoever asks for it; with a new key it is sent again.
5. **The status**: 2xx is kept in the cache when its `Cache-Control` allows and the key it was sent with is still the one in use, and decoded; 401 `badKey`; 403 `notAvailable` with the translation's name (for the listing, which has none, `badKey`; for the details, the ID); 404 an empty chapter, else `notFound` (`translation 7`, `translations in en`); 429 `rateLimited` at once; 5xx is tried once more after 1 s (the request's turn is given up while it waits), then `serviceFailed(status)`; anything else `serviceFailed(status)`. A transport failure is `offline` for `URLError` `.notConnectedToInternet`, `.networkConnectionLost`, `.cannotFindHost`, `.cannotConnectToHost`, `.timedOut`, `.dnsLookupFailed` and `.dataNotAllowed`, the transport's own `OnlineError` (`networkInTests`) as it is, a cancellation as it is, and anything else `connectionFailed`; none carries the system's description.
6. **Decoding** through the call's `decode`; a failure is `unreadable` with a reason, never the bytes: a provider's own `OnlineError.unreadable` reason, `no "key"` for a missing JSON key, `unexpected "path"` for a value of the wrong type, `not JSON`, else `an unexpected answer`.
7. **Cleaning**, for a chapter: each verse and title through `TextCleaner.online` (SlidesCore: whitespace collapsed to one space, none at the ends, nothing else); a verse left with no words is left out.

## The online translation (`OnlineTranslation`)

The `FetchingVerseSource` `load` gives. Its `translation`: the ID `<service>:<translation>` (`youversion:111`, `service.translationID`), the details' (or listing's) name, abbreviation (as `shortName`), language and notice (as `attribution`), and the numbering above. `bookName` and `verseCounts` answer from the index; a book whose verse counts the index lacks answers `OnlineTranslation.unknownVerseCount` (300) for each chapter. `hasVerse` is true for verse 1 up to the chapter's count; `text(at:)` is nil.

`withText(of:)` fetches every chapter the locations touch that the index has (others are ignored), in parallel within the library's limit, and returns a `TranslationData` with the index's books (in canon order) and names, and each chapter's verses from verse 0, nil where there's none:

| Chapter | Verse count |
|---|---|
| fetched, the index has counts | the index's (a verse past it is left out) |
| fetched, the index has none | its last verse |
| not fetched, the index has counts | the index's, every verse nil |
| not fetched, the index has none | 0 |

The first chapter that fails fails the fetch with its `OnlineError`.

## Errors (`OnlineError`)

An `ExplainedError` with the service's name in each sentence: `noKey`, `badKey`, `offline`, `connectionFailed`, `rateLimited`, `notAvailable(translation:)`, `notFound(what:)`, `serviceFailed(status:)`, `unreadable(reason:)`, `notAllowedHost(host:allowed:)` and `networkInTests`. No case holds the key, a URL or the system's description of a failure (a URL could hold a key in a query).

It is a `TransientError` ([planning](planning.md)) that says per value whether it may pass: `isTransient` is true for exactly `noKey`, `badKey`, `offline`, `connectionFailed`, `rateLimited` and `serviceFailed`, so `Explanation.isTransient` answers for it with no knowledge of networks.

| Case | Sentence (`YouVersion` is the service's name) |
|---|---|
| `noKey` | `no API key for YouVersion: add it in the Translations sheet` |
| `badKey` | `YouVersion doesn't accept this API key` |
| `offline` | `can't reach YouVersion: check the internet connection` |
| `connectionFailed` | `the connection to YouVersion failed: try again` |
| `rateLimited` | `YouVersion is asking the app to slow down: try again in a minute` |
| `notAvailable(translation:)` | `"New International Version" isn't available to this YouVersion API key` (the ID when there's no name) |
| `notFound(what:)` | `YouVersion has no translation 999` |
| `serviceFailed(status:)` | `YouVersion couldn't answer (error 503)` |
| `unreadable(reason:)` | `YouVersion's answer couldn't be read: no "data"` |
| `notAllowedHost(host:allowed:)` | `the app only talks to api.youversion.com, not example.com` (a provider's slip; never seen by a user) |
| `networkInTests` | `a test tried to reach the network: use FakeTransport` |

The command line's own `noKey` wording (`set YOUVERSION_API_KEY`) is the command line's to give: the case carries the service's name only.

## The transport and the guard

`protocol Transport: Sendable { func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) }`. A failed connection is thrown as the system's `URLError`; the library turns it into an `OnlineError`.

**`URLSessionTransport`** uses an ephemeral `URLSession` with `urlCache` nil (and a policy that ignores any local cache), no cookie storage or cookies, no credential storage and a 20 s request timeout, so the system writes nothing a service sends to disk. It follows no redirect (a `URLSessionTaskDelegate` answers each with none), so a 3xx comes back as the answer, which the library maps to `serviceFailed`; a followed one would carry the key's header to a host the library never checked. **The guard:** inside a test process (XCTest's `XCTestCase` class, or the `XCTest` or `Testing` framework, loaded) it throws `networkInTests` before sending unless the environment has `YOUVERSION_LIVE=1`, the live tests' switch. Only `init()` is public and it reads the process's own environment and test-process state; an internal `init(environment:inTestProcess:)` lets the target's tests give both, so nothing outside the target can lift the guard.

**`FakeTransport`** (`TestSupport`) answers from a table of path and query (`/v1/bibles?page=2`, the query as written, not percent-encoded) to a status, headers and body, or to a thrown error (`fail(_:with:)`); a later answer replaces an earlier one; `answerAlso(withQuery:)` copies every entry to its path and query with one more query item (for a provider whose key goes in a query item). `hold(_:)` keeps every request for a path open until `release(_:)`, which answers them from the table as it is then; `untilOpen(_:)` returns once that many requests are open; so a test decides when requests are answered, with no clock. It records every request it is sent, in order, answered or not, counts the most open at one time (`mostAtOnce`), and throws `FakeTransport.Unanswered` for a request it has no answer for. Its count is a `Tally` (`TestSupport`): a count shared across tasks, its highest, and `until(_:)`, a wait until it reaches a number.

## The key (`KeyStore`)

`protocol KeyStore: Sendable { func key(for service: OnlineService) -> String? }`, read by the library on every call, so a new key works at once.

| Adapter | Where | Used by |
|---|---|---|
| `KeychainKeyStore` | a generic password in the login Keychain, service `Bible Slides`, account the service's ID; `setKey(_:for:)` updates the item (else adds it), so a failed save keeps the old key, or (nil or empty) deletes it | the app |
| `EnvironmentKeyStore(environment:)` | `<ID>_API_KEY`, else `<ID>_API` (upper case: `YOUVERSION_API_KEY`), from the environment it is given; an empty variable is none | the command line, the live tests |
| `MemoryKeyStore` | a dictionary by service ID, changeable with `setKey(_:for:)` while a library reads it | every other test |

The key is never logged, printed, put in a sentence or a URL, or written to a file of the app's. No test touches the Keychain: `KeychainKeyStore` is checked by hand at the app gate, and that is kept by convention only.

## The cache (`HTTPCache`)

A value the library holds, internal to the target: in memory only, gone when the app quits. `keep(_:from:for:)` keeps a body only when the answer succeeded (2xx: a 4xx or 5xx never is) and its `Cache-Control` has a `max-age` above 0 and neither `no-store` nor `no-cache`; directives are read whatever their case, spaces and quotes. It is kept for `max-age` seconds, keyed by the request's method, URL and body (`RequestID`) before the key is attached, so two calls that differ only in their body don't share an answer; headers are not part of the key, so a provider tells such calls apart by URL, method or body. `answer(for:)` gives the body while it is fresh. Expired answers are dropped whenever one is added; `removeAll()` empties it when the key changes, since the answers depend on the key. No revalidation (`ETag`). Its clock is given to its `init`, so tests move time by hand.

## The fixture Bible and the provider contract (`TestSupport`)

**`OnlineFixtureBible`** is a made-up Bible in code, invented words only: `Orvane` (GEN, chapters of 5 and 3 verses), `Primo Saluvan` (1SA, abbreviation `1 Sal.`, one chapter of 4 verses lacking verse 3) and `Tehvel` (PSA: chapter 1 with a title and 4 verses, chapter 2 of 30). Each book has the name the app shows, a title and the abbreviation a service writes. It is translation `7` (`Made-up Version`, `MUV`, `en`, a notice) in a listing of three translations over two pages. Each provider's test fixture serves it in its service's shape through a `FakeTransport`.

**`ProviderContract.failures(of:serving:withVerseCounts:) async -> [String]`** checks a provider through a library over a `FakeTransport` that `serving` fills with the made-up Bible, one new library per case: the listing gives the three translations (a provider with a details call may leave their notices out) and, when sent as requests, was read over two pages (a listing the provider answers itself sends none); `load` gives the info (ID, name, abbreviation, language, notice, numbering; from the details when the provider gives them, so they must answer the same translation as listed and keep its notice), each book's name, and the fixture's verse counts or 300s (only the fixture's when `withVerseCounts` says the index it serves has them), and no other book; `withText` gives every verse and title, nil for the missing verse, and the fixture's counts; for the provider's own chapter request (found by fetching one), a 404 is an empty chapter and 401, 403, 429, 500, 302, no network, a failed connection and an unreadable body are their errors; for its index request, a 404 is `notFound` and an unreadable body `unreadable`; for its details request, a 403 or 404 is `notAvailable` and an unreadable body `unreadable` (a call the provider answers itself has no status to check; the details' request and the index's are told apart by what a 404 on each gives, `notAvailable` or `notFound`, not by their order); no request went anywhere but `https://` and the service's host; the key is in no call's unauthorized request (URL, headers or body; the contract records each request given to `authorize`), so a provider may attach it in a header or a query item. `ProviderContract.key` is public so a test can plant it. Each failure is a sentence that names the case (`Plain: PSA 1:0 is nil, not "…"`); for a failed connection it names the last request, which the fixture may not serve. A provider's test: `#expect(await ProviderContract.failures(of: MyProvider(), serving: MyFixture.serve) == [])`. It returns sentences rather than recording issues, so `TestSupport` needn't import a test framework.

**`PlainJSONProvider`** and **`PlainJSONFixture`** are the test-only second service and the made-up Bible served in its dialect ([Tests](#tests)); they live in `TestSupport` so the catalog's tests run a library over them too. **`YouVersionFixture`** (the made-up Bible in YouVersion's shapes, below) lives there too, so the command line's tests serve it.

## Tests

`OnlineSourcesTests`, none of which reaches the network or the Keychain:

- `OnlineProviderTests`: a made-up provider written against the interface; an `answer` holds its value, a `request` its request and decoder; no details call unless a provider gives one; optional verse counts.
- `OnlineErrorTests`: every sentence; exactly the six transient cases are transient, through `Explanation.isTransient`, inside a `TextFetchError` too.
- `URLSessionTransportTests`: the real transport refuses in the test process; the switch decides (`1` only); the session keeps nothing and times out after 20 s; its delegate answers a redirect with none.
- `FakeTransportTests`: answers by path and query, a status with no body, the requests recorded in order, an unknown request, a thrown failure, a replaced answer, a held request answered on release and the most open at once.
- `KeyStoreTests`: the environment's two names, their order, empty and missing variables; the memory store.
- `OnlineLibraryTests`: a test per rule above (the language codes, and a POST provider whose requests differ only in body: not served from the cache, not shared in flight), over the test-only `PlainJSONProvider` (its own dialect: the key in `Authorization: Bearer`, a listing in `{ "items", "cursor" }`, an index with chapter counts only unless its fixture adds verse counts, a chapter as `{ "verses": [ { "number", "text" } ] }`) and `PlainJSONFixture`, which serves the made-up Bible in that dialect, with a test clock, a sleep that doesn't wait and a key store that counts its reads; the details call over `Detailed` (`TestDoubles.swift`: the plain provider with details at `/api/v2/translations/<id>` and a listing without notices): `load` sends the details and the index only, the notice comes from the details, their language is normalized, a 403 or 404 is `notAvailable`, they are cached and start the cool-down; the concurrency rules are checked by holding requests open and releasing them, never by timing.
- `OnlineTranslationTests`: names and counts from the index, 300 where it has none, `hasVerse`, no text before a fetch, every verse after it, only the touched chapters fetched once each and in parallel, the padding table above, a failed chapter.
- `ProviderContractTests`: the plain provider keeps the contract, with and without verse counts, and so does one that answers its index itself, with or without a details call; a provider whose key goes in a query item passes it; a provider with a slip (the key in a call's URL, header or body, the first page only, no titles, another host) gets a sentence naming it, and so does one that drops the verse counts its index was served; `Detailed` keeps it though its listing has no notices, and details that lose the notice, name another translation or read any bytes are named.
- `YouVersionTests`: the configuration, the header, each call's URL; a listing page with a next token and its fallbacks, the last page; a Bible's details with its notice trimmed, `promotional_content` when `copyright` is null or blank, none when both are; the name rule (a `.` or `~` gives the title), numbered chapters only, a chapter without verses giving nil counts, an unknown book left out; a Psalm's title in `d` as verse 0, a title holding a marker, stray words before the first marker, a missing verse (`[21]`), notes, headings and labels, `wj`/`nd`/`add`/`qs`/`tl`, poetry lines, HTML that isn't well formed; and the contract in one line over `YouVersionFixture`, which serves the made-up Bible in YouVersion's shapes (no Russian Bibles, the English over two pages without notices, the made-up Bible's details with its notice, an index with every verse and an `INTRO`, chapters as passage HTML with a `d` title, `q1`/`q2` lines, labels, `nd` words and the missing verse as its marker and label).
- `YouVersionLiveTests`: off unless `YOUVERSION_LIVE=1` and a key in the file at `YOUVERSION_ENV_FILE` (default: the main checkout's `.env`, a line `YOUVERSION_API_KEY=` or `YOUVERSION_API=`, read into an `EnvironmentKeyStore`), skipped otherwise naming E10-T04. One library for all, so its cache keeps a run to ten requests and the listing's pages (a page or two for each of the two languages; two details, two indexes, six chapters; `load` reads no listing). The listing has `111` and `143` (IDs only, as the catalog depends on it and nothing else reads it live). In NIV (`111`) and НРП (`143`), checked for shape only, with Booleans so a failure never shows text: John 3:16 has words; NIV's Psalm 3 has verse 0, НРП's has none and its title as verse 1; John 3 has 36 verses and 3:35–4:2 all have words; the languages are `en` and `ru` and the numberings `eng` and `rsc` with the correction; all 66 books' names parse back to their books through `BookNames.standard.adding(_:)`; each has a notice, and it is plain text (no tag or entity, no whitespace at its ends). Nothing fetched is printed or saved.
- `HTTPCacheTests`: kept for `max-age` (a test clock), keyed by method, URL and body, each header that isn't kept, case, spaces and quotes, no non-2xx status, `removeAll`, expired answers dropped on insert, a newer answer replacing an older one.
