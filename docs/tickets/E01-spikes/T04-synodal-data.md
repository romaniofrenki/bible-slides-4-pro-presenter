---
status: todo
---

# E01-T04: S5, the public-domain Synodal data

Turn eBible.org's `russyn` into verse data, list the file-format artifacts the cleaner must convert, and check the result against ProPresenter's installed Synodal.

Covers: — (a spike; its result decides how the bundled data and the cleaner are built)

## Acceptance

- [ ] A spike under `spikes/` converts the checked `russyn` files from `local/quarantine/` into verses keyed by book (1–66), chapter and verse, written under `local/scratch/`. It uses only the standard library.
- [ ] The spike compares every verse of the 66 books with a copy of ProPresenter's installed `rst-ru.rvbible` (copied to `local/scratch/`), and reports: verses missing on either side, numbering differences, and the classes of text difference with counts.
- [ ] The research note lists each file-format artifact found in either source, and for each one whether the cleaner converts it (SRC-8: only artifacts that aren't part of the printed text).
- [ ] The gate: after cleaning, the test verses (`Иоанна 3:16-17`, `Притчи 9:1-6`, `Псалом 22`, `Псалом 50:1-4`, `Екклесиаст 3:1-8`, `Числа 7:12-14`, `Римлянам 14:24-26`) equal ProPresenter's text apart from the listed artifact conversions.
- [ ] The note recommends the source format (USFM or verse-per-line) and the shape of the bundled data, with its size.

## Sub-tickets

- [ ] The converter and the comparison.
- [ ] The research note.

## Notes
