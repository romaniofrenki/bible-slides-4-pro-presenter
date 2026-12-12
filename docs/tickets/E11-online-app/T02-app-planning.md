---
status: in-progress
depends_on: [E10-T04, E10-T06]
---

# E11-T02: Online translations in the app's plans

The app's plans fetch an online translation's text before building, fall back like an unloadable translation when it fails, and try transient failures again.

Covers: — (extends SRC-11 to the app)

## Acceptance

- [ ] The app makes one `OnlineLibrary` per `OnlineProviders.all`, with `KeychainKeyStore` and `URLSessionTransport`, and gives them to the catalog; tests give `MemoryKeyStore` and `FakeTransport`.
- [ ] `Planner.plan` calls `Job.withText` after loading; on `TextFetchError` the translation is treated as one that couldn't be loaded for this plan (language 2 left out; language 1 replaced by the default, the typed-in translation following) and `withText` runs again, as the [design](../../designs/online-sources.md#the-tension-and-the-answer-index-now-text-per-job) says. Tests: language 1 online fails, language 2 online fails, the typed-in one changes with the fallback and language 2's verses are fetched again under the new mapping.
- [ ] A load failing with an error `Explanation.isTransient` calls transient isn't remembered, and no failed fetch is: the next plan tries again (tested); other failed loads are remembered as today. - [ ] The reference builder lists verses through `hasVerse(at:)`, so an online typed-in translation offers its verses before any is fetched (tested).
- [ ] Online entries never make the sheet's listing stale.
- [ ] The failure's sentence shows in the existing failed-load notice.
- [ ] `docs/system/planning.md` and `app.md` describe it.

## Sub-tickets

- [ ] The libraries in `AppModel`; `withText` and the fallback loop in `Planner`.
- [ ] Transient failures; the reference builder; the docs.

## Notes
