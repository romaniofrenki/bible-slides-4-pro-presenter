---
status: in-progress
depends_on: [E10-T05]
---

# E10-T11: Fixes from the epic's end review

A real second service (one unpaged listing, an unfiltered list, no `max-age`) fits by its adapter alone, and the command-line tool is tested over any provider.

Covers: — (SRC-12)

## Acceptance

- [ ] `ProviderContract` passes a provider whose listing is one request with no next page (one language); a dropped page is still caught.
- [ ] The library keeps only the listings in the service's languages (after normalizing), so an unfiltered service's list doesn't reach the pickers; a contract or library test shows it.
- [ ] The design's Decisions say answers are kept only as the service's `Cache-Control` allows, so a service without `max-age` is asked again each time, by its terms.
- [ ] The command-line tool takes its providers from `CommandEnvironment` (default `OnlineProviders.all`); its online tests run over a test provider, not YouVersion's dialect.
- [ ] `load` builds the app ID from the ID asked for; the system doc's Tests list names `FixedListProvider`; batch 1's open nits are fixed or noted.

## Sub-tickets

- [ ] The fixes, their tests, the docs.

## Notes

From `local/run-yv/reviews/epic-E10.md` (should-fix 1–4, nits 7, 9, 10).
