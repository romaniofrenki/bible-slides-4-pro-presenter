# Online sources

Verse text from an online Bible service, behind one seam that a second service fits by adding only its adapter. Everything here is in the library target `OnlineSources` (`Sources/OnlineSources/`), which depends on `SlidesCore` only and on the system's `Foundation`, `Security` and `MachO`; no third-party code, nothing from a service's SDK. Nothing in the app depends on it yet; `TestSupport` (for `FakeTransport`) and `OnlineSourcesTests` do. Built so far: the parts the library is made of. The library itself, the YouVersion adapter, the catalog and the command line are still to come: [design](../designs/online-sources.md).

## The adapter interface (`OnlineProvider`)

A **provider** speaks one service's dialect and is the only code written per service. It is pure: no state, no network, no async; it never sends, retries, caches, reads the key, maps statuses to errors, or cleans text beyond removing its own markup.

- `service: OnlineService`: who the service is: `id` (the prefix of its translations' IDs and the name of its key), `name` (in every sentence), `host` (the only host the library may send to, over `https`), `needsKey`, `languages` (listed in this order) and `numberings` (by the service's translation ID, where the language's guess is wrong).
- `authorize(_:key:)`: the request with the key attached the service's way. Kept apart from the calls, so no call, and so no cache key, holds the key.
- `translations(language:page:) -> OnlineCall<OnlinePage>`: one page of the translations the key may use (`OnlineListing`: `id`, `name`, `abbreviation`, `language`, `attribution`), with the next page's token.
- `index(of:) -> OnlineCall<OnlineIndex>`: each book's name, chapter count and, when one request gives them, verse counts; books the app doesn't know are left out.
- `chapter(_:of:in:) -> OnlineCall<[Int: String]>`: one chapter's verses, verse 0 its title.

An `OnlineCall` is either `.request(URLRequest, decode:)`, unauthorized, with how to read a 2xx body, or `.answer(value)` for a service with no such endpoint: no request is sent. Its form is internal to the target; only the library reads it.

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

**`FakeTransport`** (`TestSupport`) answers from a table of path and query (`/v1/bibles?page=2`, the query as written, not percent-encoded) to a status, headers and body, or to a thrown error (`fail(_:with:)`); a later answer replaces an earlier one. It records every request it is sent, in order, answered or not, and throws `FakeTransport.Unanswered` for a request it has no answer for.

## The key (`KeyStore`)

`protocol KeyStore: Sendable { func key(for service: OnlineService) -> String? }`, read by the library on every call, so a new key works at once.

| Adapter | Where | Used by |
|---|---|---|
| `KeychainKeyStore` | a generic password in the login Keychain, service `Bible Slides`, account the service's ID; `setKey(_:for:)` updates the item (else adds it), so a failed save keeps the old key, or (nil or empty) deletes it | the app |
| `EnvironmentKeyStore(environment:)` | `<ID>_API_KEY`, else `<ID>_API` (upper case: `YOUVERSION_API_KEY`), from the environment it is given; an empty variable is none | the command line, the live tests |
| `MemoryKeyStore` | a dictionary by service ID, changeable with `setKey(_:for:)` while a library reads it | every other test |

The key is never logged, printed, put in a sentence or a URL, or written to a file of the app's. No test touches the Keychain: `KeychainKeyStore` is checked by hand at the app gate, and that is kept by convention only.

## The cache (`HTTPCache`)

A value the library holds, internal to the target: in memory only, gone when the app quits. `keep(_:from:for:)` keeps a body only when the answer succeeded (2xx: a 4xx or 5xx never is) and its `Cache-Control` has a `max-age` above 0 and neither `no-store` nor `no-cache`; directives are read whatever their case, spaces and quotes. It is kept for `max-age` seconds, keyed by the request's URL before the key is attached. `answer(for:)` gives the body while it is fresh. Expired answers are dropped whenever one is added; `removeAll()` empties it when the key changes, since the answers depend on the key. No revalidation (`ETag`). Its clock is given to its `init`, so tests move time by hand.

## Tests

`OnlineSourcesTests`, none of which reaches the network or the Keychain:

- `OnlineProviderTests`: a made-up provider written against the interface; an `answer` holds its value, a `request` its request and decoder; optional verse counts.
- `OnlineErrorTests`: every sentence; exactly the six transient cases are transient, through `Explanation.isTransient`, inside a `TextFetchError` too.
- `URLSessionTransportTests`: the real transport refuses in the test process; the switch decides (`1` only); the session keeps nothing and times out after 20 s; its delegate answers a redirect with none.
- `FakeTransportTests`: answers by path and query, a status with no body, the requests recorded in order, an unknown request, a thrown failure, a replaced answer.
- `KeyStoreTests`: the environment's two names, their order, empty and missing variables; the memory store.
- `HTTPCacheTests`: kept for `max-age` (a test clock), keyed by URL, each header that isn't kept, case, spaces and quotes, no non-2xx status, `removeAll`, expired answers dropped on insert, a newer answer replacing an older one.
