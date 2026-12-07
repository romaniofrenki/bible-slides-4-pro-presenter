# E01: Spikes

Answer the open yes/no questions of phase 0, so the product code starts from facts.

- **Phase:** [0](../../designs/README.md#phase-0-spikes-about-24-days). S1 already passed ([import and fit tests](../../research/2026-12-07-import-and-fit-tests.md)).
- **Designs:** none are built here. The findings go to `docs/research/` and correct the designs' open questions.

| Ticket | Goal | Covers | Status |
|---|---|---|---|
| [E01-T01](T01-fit-oracle.md) | S2: the fit model against every split point in the user's reference presentations | — | todo |
| [E01-T02](T02-schema-round-trip.md) | S3: the package skeleton, the generated schema, and a byte-for-byte round-trip | — | in-review |
| [E01-T03](T03-rtf-attributed-string.md) | S4: RTF written by `NSAttributedString` measures like ProPresenter's | — | todo |
| [E01-T04](T04-synodal-data.md) | S5: the public-domain Synodal data, cleaned, matches the test verses | — | todo |

Checks only the user can do (the Mac mini repeat of S2, the look of S4's RTF) become `needs-user` tickets in this epic when the spike that needs them finishes.

## Exit gate

- **S2:** 0 mismatches over all oracle points on the MacBook (90 pt and 75 pt, RU and EN), or the roadmap's fallback is chosen and written down.
- **S3:** byte-identical round-trip of `Test.pro`, the theme and the reference presentations; or identical `protoc --decode` text with the byte differences explained.
- **S4:** the measured height of our RTF equals that of ProPresenter's RTF for the same slide.
- **S5:** the cleaned Synodal text matches the test verses.
- `swift test` is green on `main`.
