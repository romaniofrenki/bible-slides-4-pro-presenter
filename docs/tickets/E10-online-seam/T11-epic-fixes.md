---
status: in-progress
depends_on: [E10-T05]
---

# E10-T11: Fixes from the epic's end review

A real second service (one unpaged listing, an unfiltered list, no `max-age`) fits by its adapter alone, and the command-line tool is tested over any provider.

Covers: — (SRC-12)

## Acceptance

- [x] `ProviderContract` passes a provider whose listing is one request with no next page (one language); a dropped page is still caught.
- [x] The library keeps only the listings in the service's languages (after normalizing), so an unfiltered service's list doesn't reach the pickers; a contract or library test shows it.
- [x] The design's Decisions say answers are kept only as the service's `Cache-Control` allows, so a service without `max-age` is asked again each time, by its terms.
- [x] The command-line tool takes its providers from `CommandEnvironment` (default `OnlineProviders.all`); its online tests run over a test provider, not YouVersion's dialect.
- [x] `load` builds the app ID from the ID asked for; the system doc's Tests list names `FixedListProvider`; batch 1's open nits are fixed or noted.

## Sub-tickets

- [x] The fixes, their tests, the docs.

## Notes

From `local/run-yv/reviews/epic-E10.md` (should-fix 1–4, nits 7, 9, 10).

- Batch 1's open nits: a 4xx or 3xx other than 401, 403, 404 and 429 is no longer transient and starts no cool-down (only a 5xx does); a negative chapter or verse count in an index is `unreadable` at `load`; `OnlineProviderTests` lost the two tests that only checked their own stub.
- Not done, batch 1's nit 9, the rest: `MemoryKeyStore` stays in `OnlineSources` until E11-T04 (the Translations sheet, built in parallel in the app target) merges, since the app's previews or screenshots may use it; `HTTPCache.count` stays, internal, as the only way to see expired answers dropped on insert (a test reads it).
- The listing's filter keeps every listing in any of the service's languages, so for an unfiltered service the order is the service's own within the first language's answer; the existing ordering test holds.
