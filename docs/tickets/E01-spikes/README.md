# E01: Spikes

Answer the open yes/no questions of phase 0, so the product code starts from facts.

- **Phase:** [0](../../designs/README.md#phase-0-spikes-about-24-days). S1 already passed ([import and fit tests](../../research/2026-12-07-import-and-fit-tests.md)).
- **Designs:** none are built here. The findings go to `docs/research/` and correct the designs' open questions.

| Ticket | Goal | Covers | Status |
|---|---|---|---|
| [E01-T01](T01-fit-oracle.md) | S2: the fit model against every split point in the user's reference presentations | — | done |
| [E01-T02](T02-schema-round-trip.md) | S3: the package skeleton, the generated schema, and a byte-for-byte round-trip | — | done |
| [E01-T03](T03-rtf-attributed-string.md) | S4: RTF written by `NSAttributedString` measures like ProPresenter's | — | done |
| [E01-T04](T04-synodal-data.md) | S5: the public-domain Synodal data, cleaned, matches the test verses | — | done |
| [E01-T05](T05-mac-mini-fit-check.md) | S2 on the Mac mini: the fit check against the same split points | — | needs-user |
| [E01-T06](T06-synodal-edition.md) | Which edition of the Synodal the app bundles | — | needs-user |

The look of S4's RTF on screen is checked with the phase 1 import (E04-T05).

## Exit gate

- **S2:** 0 mismatches over all oracle points on the MacBook (90 pt and 75 pt, RU and EN), or the roadmap's fallback is chosen and written down.
- **S3:** byte-identical round-trip of `Test.pro`, the theme and the reference presentations; or identical `protoc --decode` text with the byte differences explained.
- **S4:** the measured height of our RTF equals that of ProPresenter's RTF for the same slide.
- **S5:** the cleaned Synodal text matches the test verses.
- `swift test` is green on `main`.

## Gate result

Closed on 2026-12-07. The epic is done; two of its gates closed on a decision instead of a pass.

| Gate | Result |
|---|---|
| S2 | **Fallback.** 19 split points, all at 90 pt (11 RU, 8 EN), on the MacBook. ProPresenter never splits a verse in the two-language layout, so 75 pt points can't exist. Verse numbers at 0.58 × with a 2 pt width margin match all 19; a `tight` flag marks slides that fit only just ([round 2](../../research/2026-12-07-fit-oracle-round-2.md)). The Mac mini repeat is [E01-T05](T05-mac-mini-fit-check.md) |
| S3 | **Pass.** All five files re-encode byte for byte ([round-trip](../../research/2026-12-07-swift-protobuf-round-trip.md)) |
| S4 | **Pass.** One recipe reproduces ProPresenter's RTF byte for byte on all 254 boxes it wrote, with the same height and lines ([RTF](../../research/2026-12-07-rtf-through-nsattributedstring.md)) |
| S5 | **Not met as written; closed on a decision.** eBible's Synodal and ProPresenter's are two editions: 25 of the 32 test verses match, and the others differ by edition, not by file format. The converter keeps every word of the source. The app bundles eBible's edition as it is; the choice of edition is [E01-T06](T06-synodal-edition.md) ([Synodal data](../../research/2026-12-07-synodal-data.md)) |
| Tests | **Pass.** `swift test`: 5 passed on `main` |
