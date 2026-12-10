---
status: in-progress
depends_on: [E10-T01]
---

# E10-T02: The online parts

The `OnlineSources` target and the parts the library is built from: the adapter interface's types, the errors, the transport and its guard, the key stores and the cache.

Covers: — (the shared part of SRC-11 and SRC-12)

## Acceptance

- [ ] The target as the [design's layout](../../designs/online-sources.md#module-layout); `BibleSources` doesn't depend on it yet; no third-party code.
- [ ] `OnlineProvider`, `OnlineService`, `OnlineCall` (`request` and `answer`), `OnlinePage`, `OnlineListing`, `OnlineIndex` as the [design](../../designs/online-sources.md#the-adapter-interface) says.
- [ ] `OnlineError`'s sentences as the [design's table](../../designs/online-sources.md#errors-onlineerror); none holds the key, a URL or the system's description; exactly `noKey`, `badKey`, `offline`, `connectionFailed`, `rateLimited` and `serviceFailed` are `TransientError`s.
- [ ] `URLSessionTransport` is ephemeral, has no `URLCache`, and refuses in a test process without `YOUVERSION_LIVE=1` (tested). `KeychainKeyStore`, `EnvironmentKeyStore(environment:)`, `MemoryKeyStore`; no test touches the Keychain.
- [ ] `HTTPCache`: kept only with `max-age` and without `no-store`/`no-cache`, for that long (a test clock), never a 4xx or 5xx, emptied when the key changes, expired answers dropped.
- [ ] TestSupport has `FakeTransport`.
- [ ] `docs/system/` describes the parts (with E10-T03's library, one section or a new `online-sources.md`).

## Sub-tickets

- [ ] The types and `OnlineError`.
- [ ] The transport, the guard, the key stores.
- [ ] `HTTPCache`; the docs.

## Notes
