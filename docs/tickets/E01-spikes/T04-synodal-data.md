---
status: done
pr: 7
---

# E01-T04: S5, the public-domain Synodal data

Turn eBible.org's `russyn` into verse data, list the file-format artifacts the cleaner must convert, and check the result against ProPresenter's installed Synodal.

Covers: — (a spike; its result decides how the bundled data and the cleaner are built)

## Acceptance

- [x] A spike under `spikes/` converts the checked `russyn` files from `local/quarantine/` into verses keyed by book (1–66), chapter and verse, written under `local/scratch/`. It uses only the standard library.
- [x] The spike compares every verse of the 66 books with a copy of ProPresenter's installed `rst-ru.rvbible` (copied to `local/scratch/`), and reports: verses missing on either side, numbering differences, and the classes of text difference with counts.
- [x] The research note lists each file-format artifact found in either source, and for each one whether the cleaner converts it (SRC-8: only artifacts that aren't part of the printed text).
- [ ] The gate: after cleaning, the test verses (`Иоанна 3:16-17`, `Притчи 9:1-6`, `Псалом 22`, `Псалом 50:1-4`, `Екклесиаст 3:1-8`, `Числа 7:12-14`, `Римлянам 14:24-26`) equal ProPresenter's text apart from the listed artifact conversions.
- [x] The note recommends the source format (USFM or verse-per-line) and the shape of the bundled data, with its size.

## Sub-tickets

- [x] The converter and the comparison.
- [x] The research note.

## Notes

- Findings: [the public-domain Synodal data](../../research/2026-12-07-synodal-data.md). Scripts: `spikes/bible-data/`.
- **Gate as written: not met.** 25 of the 32 test verses match; the 7 others differ by edition, not by file format ([research](../../research/2026-12-07-synodal-data.md#the-gate)).
- **Decision taken by the run:** the app bundles eBible's `russyn` as it is, cleaned only of its own file-format artifacts; tests use its text. The gate is read as: the converter and the cleaner are correct (every word of the source is kept; every difference from ProPresenter's copy is classified as an edition difference). Which edition the church wants is the user's choice: [E01-T06](T06-synodal-edition.md). ProPresenter's own text stays available through SRC-4.
- **Consequences for later tickets:** verse counts come from each translation's data; a translation needs its own table of short book names; the numbering table needs exceptions for this edition (Josh 24:34–36, Prov 4:28–29, Prov 13:14–26).
- Numbering differs in 6 chapters (Song 1, Isa 3, 2 Cor 11, Josh 24, Prov 4, Prov 13); Psalms and Rom 14:24–26 line up.
- Untested here: how ProPresenter shows the cleaned text (no import was run).
