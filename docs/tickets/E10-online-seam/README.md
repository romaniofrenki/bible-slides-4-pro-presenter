# E10: Online sources: the seam and YouVersion

The shared library that runs any online Bible service, the YouVersion provider on it, the proof that a second service needs only its adapter, and online translations in the catalog.

- **Phase:** [6](../../designs/README.md#phase-6-online-sources).
- **Designs:** [online sources](../../designs/online-sources.md); [0007](../../decisions/0007-online-verse-sources.md) (proposed).
- **Depends on:** E09.

| Ticket | Goal | Covers | Status |
|---|---|---|---|
| [E10-T01](T01-fetching-sources.md) | Fetching verse sources in the core: a job fetches the text it reads before it is built | — | done |
| [E10-T02](T02-online-parts.md) | The `OnlineSources` target and its parts: the interface's types, errors, transport and guard, key stores, cache | — | done |
| [E10-T03](T03-online-library.md) | The library that runs any provider, and the provider contract | — | done |
| [E10-T04](T04-youversion.md) | The YouVersion provider, its contract test and its live tests | — | done |
| [E10-T05](T05-swap-test.md) | The swap test: a test-only second provider passes the same contract, touching only its own files | SRC-12 | done |
| [E10-T06](T06-catalog.md) | Online translations in the catalog: the online group, load, numbering | — | done |
| [E10-T07](T07-copyright-slide.md) | The copyright slide's group, planned in the core | — | done |
| [E10-T08](T08-batch-fixes.md) | Fixes from the first batch review: language tags, the cache key, a key in a query item | — | done |
| [E10-T09](T09-notice-details.md) | The copyright notice from a translation's details, when the listing leaves it out | — | done |
| [E10-T10](T10-contract-answer-listing.md) | The contract takes a listing given as an answer (found by the swap test) | — | done |
| [E10-T11](T11-epic-fixes.md) | Fixes from the epic's end review: an unpaged listing, language filter, the CLI's providers | — | in-progress |

The order is T01; then T02 and T07 side by side; then T03; then T04 and T06 side by side; then T05. T02 builds on T01's `FetchingVerseSource`, T07 on T01's `attribution`. T03 is the library over T02's parts. T04 (YouVersion) and T06 (the catalog, over any library) both need only T03. T05 waits for T04 so the contract it proves is the one YouVersion passes. T01, T03, T04 and T06 touch the core's sources, the adapter interface, the transport or the catalog: each is reviewed alone.

## Exit gate

- **Tests:** `swift test` green on `main`; every skip explained (the live tests skip without `YOUVERSION_LIVE=1`).
- **Swap:** E10-T05's provider passes the contract, and its PR's `git diff --stat` shows only its own files.
- **No network in tests:** the default suite makes no real request (the guard's test, and the suite green with the network off).
- **Live, library level:** with `YOUVERSION_LIVE=1`, the live tests pass for NIV and НРП.
- **Leak:** the run's leak check (a local script that looks for the key in a branch's diff) clean on every merged branch.
- **Earlier gates:** format and fit pass once more on `main`.
