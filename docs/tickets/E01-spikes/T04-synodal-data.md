---
status: in-review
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
- **The gate fails: 25 of 32 test verses are equal.** The 7 that differ (John 3:16, Prov 9:4–5, Ps 22:6, Ps 50:2, Num 7:13–14) differ in punctuation, capitalization, one word and added-word brackets. None is a file-format artifact: `russyn` and ProPresenter's RST are different editions of the Synodal.
- **Needs the user:** which Synodal edition the app bundles (eBible `russyn` as is, or one that matches ProPresenter's RST), and then a gate restated against that edition. The note sets out both options.
- Numbering differs in 6 chapters (Song 1, Isa 3, 2 Cor 11, Josh 24, Prov 4, Prov 13); Psalms and Rom 14:24–26 line up.
- Untested here: how ProPresenter shows the cleaned text (no import was run).
