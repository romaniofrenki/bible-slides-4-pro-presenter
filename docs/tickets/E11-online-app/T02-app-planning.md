---
status: done
pr: 79
depends_on: [E10-T04, E10-T06]
---

# E11-T02: Online translations in the app's plans

The app's plans fetch an online translation's text before building, fall back like an unloadable translation when it fails, and try transient failures again.

Covers: — (extends SRC-11 to the app)

## Acceptance

- [x] The app makes one `OnlineLibrary` per `OnlineProviders.all`, with `KeychainKeyStore` and `URLSessionTransport`, and gives them to the catalog; tests give `MemoryKeyStore` and `FakeTransport`.
- [x] `Planner.plan` calls `Job.withText` after loading; on `TextFetchError` the translation is treated as one that couldn't be loaded for this plan (language 2 left out; language 1 replaced by the default, the typed-in translation following) and `withText` runs again, as the [design](../../designs/online-sources.md#the-tension-and-the-answer-index-now-text-per-job) says. Tests: language 1 online fails, language 2 online fails, the typed-in one changes with the fallback and language 2's verses are fetched again under the new mapping.
- [x] A load failing with an error `Explanation.isTransient` calls transient isn't remembered, and no failed fetch is: the next plan tries again (tested); other failed loads are remembered as today.
- [x] The reference builder lists verses through `hasVerse(at:)`, so an online typed-in translation offers its verses before any is fetched (tested).
- [x] Online entries never make the sheet's listing stale.
- [x] The failure's sentence shows in the existing failed-load notice.
- [x] `docs/system/planning.md` and `app.md` describe it.

## Sub-tickets

- [x] The libraries in `AppModel`; `withText` and the fallback loop in `Planner`.
- [x] Transient failures; the reference builder; the docs.

## Notes

- **The hook for E11-T04:** `AppModel.retryOnline()` (internal): the planner forgets every online translation's failed load (`Planner.forgetFailures(where:)`, with `TranslationCatalog.isOnline`), the online group is listed again, and the list is planned again when it uses an online translation. Saving or removing a key calls it. `onlineListing.problems` holds each service's sentence for the sheet's state line.
- **A stale plan can delay a newer one, not block it:** plans aren't cancelled, and `withText` waits for its fetches. A stale plan's chapter requests hold some of the library's 4 slots, and a newer plan asking the same chapter awaits the same request, so on a slow network the newer plan can wait behind them (at most the transport's 20 s timeout). No redesign; the newest plan still wins when it ends.
- **The online group is listed with every listing** (`listTranslations()` starts `listOnlineTranslations()` too): at launch, when the sheet opens, after an import or a removal. Repeats come from the library's cache or its 30 s cool-down, so it doesn't flood the service.
