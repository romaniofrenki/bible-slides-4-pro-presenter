---
status: in-progress
depends_on: [E10-T01]
---

# E10-T02: The online parts

The `OnlineSources` target and the parts the library is built from: the adapter interface's types, the errors, the transport and its guard, the key stores and the cache.

Covers: — (the shared part of SRC-11 and SRC-12)

## Acceptance

- [x] The target as the [design's layout](../../designs/online-sources.md#module-layout); `BibleSources` doesn't depend on it yet; no third-party code.
- [x] `OnlineProvider`, `OnlineService`, `OnlineCall` (`request` and `answer`), `OnlinePage`, `OnlineListing`, `OnlineIndex` as the [design](../../designs/online-sources.md#the-adapter-interface) says.
- [x] `OnlineError`'s sentences as the [design's table](../../designs/online-sources.md#errors-onlineerror); none holds the key, a URL or the system's description; exactly `noKey`, `badKey`, `offline`, `connectionFailed`, `rateLimited` and `serviceFailed` are `TransientError`s.
- [x] `URLSessionTransport` is ephemeral, has no `URLCache`, and refuses in a test process without `YOUVERSION_LIVE=1` (tested). `KeychainKeyStore`, `EnvironmentKeyStore(environment:)`, `MemoryKeyStore`; no test touches the Keychain.
- [x] `HTTPCache`: kept only with `max-age` and without `no-store`/`no-cache`, for that long (a test clock), never a 4xx or 5xx, emptied when the key changes, expired answers dropped.
- [x] TestSupport has `FakeTransport`.
- [x] `docs/system/` describes the parts (with E10-T03's library, one section or a new `online-sources.md`).

## Sub-tickets

- [x] The types and `OnlineError`.
- [x] The transport, the guard, the key stores.
- [x] `HTTPCache`; the docs.

## Notes

- **Per-value transience:** a Swift enum can't conform per case, so `TransientError` gained `var isTransient: Bool` (default true) and `Explanation.isTransient` asks it; `OnlineError` answers true for exactly the six. Existing conformers are unchanged; `isTransient` stays the one question.
- **The cases carry the service's name** (a `String`), as their sentences use it; `notAllowedHost` also carries the allowed host, which its sentence names. The CLI's `set YOUVERSION_API_KEY` wording for `noKey` is E11-T01's to give, from the service's ID it already holds.
- **`OnlineCall`'s form and `HTTPCache` are internal** to the target: only the library reads them (tests use `@testable`). `HTTPCache` is a value the library's actor holds, so it needs no lock; it keeps only 2xx answers.
- **The guard** finds a test process by `XCTestCase` or the `XCTest`/`Testing` framework being loaded; the environment and the answer can be given, so the switch is tested without sending.
- **`FakeTransport`** also has `fail(_:with:)`, so the library's tests can throw a `URLError` for a request.
- `KeychainKeyStore` is untested by design (checked by hand at the app gate).
- **Redirects:** the transport follows none (a followed redirect would carry the key header to an unchecked host); the 3xx comes back and the library maps it to `serviceFailed`.
- **Later (review nits, skipped):** `HTTPCache` ignores the `Age` header, so an answer already old in a CDN is kept a full `max-age`. Nothing stops a later test defaulting to `KeychainKeyStore()` and reading the real Keychain; refusing in a test process is an option.
