---
status: in-review
depends_on: [E02-T01]
---

# E03-T01: The books and the table of book names

Give `SlidesCore` the 66 books and the table that finds a book for any name or short form in Russian, Ukrainian or English.

Covers: IN-4

## Acceptance

- [x] `Book` covers the 66 books with their number (1–66), their three-letter code, and whether the book has one chapter.
- [x] The names table is a data file in the core's resources, built from the checked openbibleinfo data for the 66 books only (no deuterocanon), with its MIT notice next to it. How it was built, and from which commit, is in `docs/system/`.
- [x] `BookNames.match` finds a book by full name and by short form in the three languages. Matching is exact after normalizing: case, `ё`/`е`, stress marks, dots, spaces, and the ordinal forms of numbered books (`1-е Коринфянам`, `1 Кор`, `1Кор`).
- [x] The fixed table decides the usual short forms that could mean two books (`Ин` is John, `Иона` is Jonah, `Флп`, `Флм`, `Иак`, `Иуд`); a name that is still unclear gives its candidates; an unknown name gives none.
- [x] Book names of a loaded translation can be added to a `BookNames`, and are then matched like the others.
- [x] Tests cover each of the 66 books by at least one Russian and one English name, the numbered books, and the ambiguous forms listed in [bible sources](../../research/2026-12-07-bible-sources.md#reference-parsing-libraries-and-alias-data).

## Sub-tickets

- [x] `Book`.
- [x] The names data file, built from the checked source, with its notice.
- [x] `BookNames`: normalizing, exact matching, the fixed table, adding a translation's names.
- [x] The `system/` doc and the scope's `where` column.

## Notes

- **Fixed table (`preferred`):** the planned `Ин`, `Иона`, `Ион`, `Ис`, `Иак`, `Иуд`, `Флп`, `Флм`, plus `1 Цар` → 1 Samuel and `2 Цар` → 2 Samuel. The data lists `1 Цар`/`2 Цар` for 1–2 Samuel (Russian) and for 1–2 Kings (Ukrainian `Царів`); Russian church usage decides. In the source, none of the planned short forms is actually listed for two books; they are in the table so the meaning stays fixed when a translation's names are added.
- **English short forms left ambiguous:** `Jud`, `Jd`, `Ju`, `Ph`, `Jo`, `Ma`, `Ez`, `Ha`, `Hb`, `Ze` (the source lists each for several books on purpose).
- **Source corrections:** two Ukrainian names filed under the wrong book were dropped (`Послання до Филипійців` under Philemon, `Послання до Тита` under 2 John). Russian forms the source lacks were added: `Иис Нав`, `Иис. Нав.`, `Притч`, `Еккл`, `Песнь песней`, `Деяния апостолов`, `Деяния святых апостолов`, `Откровение Иоанна`, `Апокалипсис`, `Ион`. Details: [bible](../../system/bible.md#the-data-file).
- **Normalizing beyond the design's list:** apostrophes (`’`, `ʼ` → `'`) for Ukrainian names; Ukrainian ordinal endings (`1-ше`, `2-ге`, `3-тє`, `1-а`) and Roman `IV`.
- **`Book` encodes as its code** (`"JHN"`), so data files stay readable.
- **Not tested here:** that each book has a Russian, a Ukrainian and an English name is checked by the build script, not by a Swift test (the merged file no longer says which language a name is in). The English names include openbibleinfo's deliberate misspellings (`Geneeses`); they are exact matches like any other name.
