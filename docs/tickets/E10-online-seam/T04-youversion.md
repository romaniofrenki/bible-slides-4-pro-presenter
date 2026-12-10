---
status: in-progress
depends_on: [E10-T03]
---

# E10-T04: The YouVersion provider

YouVersion's adapter, its configuration, its made-up fixture in the service's real shapes, the contract, and the opt-in live tests.

Covers: — (SRC-11's first provider)

## Acceptance

- [ ] `Providers/YouVersion.swift` is the whole adapter, as the [design](../../designs/online-sources.md#youversion-providersyouversionswift) says: service, header, the three calls, the book-name rule, the HTML reading. No Bible ID or YouVersion name appears in another file of `OnlineSources` but `OnlineProviders.swift`.
- [ ] Its fixture serves `OnlineFixtureBible` in YouVersion's JSON and HTML shapes (made-up words only; the shapes as the [research](../../research/2026-12-10-youversion-api.md) records them), and `ProviderContract` passes in one line.
- [ ] Decoding tests: a Psalm's title in `d` as verse 0; a missing verse (`[21]`, no words) left out; notes, headings and labels giving nothing; `wj`, `nd`, `add`, `qs` giving their words; poetry lines joined with a space; a listing page with a next token; an abbreviation with `.` or `~` giving the title.
- [ ] Live tests, only with `YOUVERSION_LIVE=1` and the key file in `YOUVERSION_ENV_FILE` (else skipped naming E10-T04): John 3:16, Psalm 3 and a range across a chapter's end in NIV (111) and НРП (143); shape only (verse 0 in NIV's Psalm 3, НРП's numbering `rsc` with the Romans correction, non-empty text), and every one of the 66 book names parsed back to its book by `BookNames`; nothing printed or saved.
- [ ] `OnlineProviders.swift` is made here: `OnlineProviders.all` is `[YouVersion()]`.
- [ ] The system doc describes the provider; no copyright holder's name or Bible text in the diff.

## Sub-tickets

- [ ] The adapter and its decoding tests.
- [ ] The fixture, the contract, the live tests; the docs.

## Notes
