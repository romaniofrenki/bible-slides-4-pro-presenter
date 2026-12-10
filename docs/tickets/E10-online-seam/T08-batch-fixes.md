---
status: in-progress
depends_on: [E10-T03]
---

# E10-T08: Fixes from the epic's first batch review

The library takes any service's language tags, keeps answers apart by the whole request, and lets a provider put its key in a query item, as the interface allows.

Covers: — (SRC-12: a real second service fits without a change outside its adapter)

## Acceptance

- [ ] A listing's language is normalized once in the library to the two-letter code the core uses (`ru-RU`, `RU`, `rus` → `ru`; `en-US`, `eng` → `en`; unknown kept lowercased), before the numbering guess; tested; the system doc says so.
- [ ] The cache and the shared in-flight requests key on the unauthorized request's method, URL and body, not the URL alone; tested with two calls differing only in body.
- [ ] `ProviderContract` allows a key in a query item: it checks that no call's unauthorized request holds the key, not the sent ones; a test-only provider with a query-item key passes it; the interface's doc comment and the system doc agree.

## Sub-tickets

- [ ] The three fixes and their tests; the docs.

## Notes

From `local/run-yv/reviews/batch-E10-1.md` (should-fix 2–4).
