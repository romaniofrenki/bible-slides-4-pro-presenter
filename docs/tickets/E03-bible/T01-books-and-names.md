---
status: todo
depends_on: [E02-T01]
---

# E03-T01: The books and the table of book names

Give `SlidesCore` the 66 books and the table that finds a book for any name or short form in Russian, Ukrainian or English.

Covers: IN-4

## Acceptance

- [ ] `Book` covers the 66 books with their number (1–66), their three-letter code, and whether the book has one chapter.
- [ ] The names table is a data file in the core's resources, built from the checked openbibleinfo data for the 66 books only (no deuterocanon), with its MIT notice next to it. How it was built, and from which commit, is in `docs/system/`.
- [ ] `BookNames.match` finds a book by full name and by short form in the three languages. Matching is exact after normalizing: case, `ё`/`е`, stress marks, dots, spaces, and the ordinal forms of numbered books (`1-е Коринфянам`, `1 Кор`, `1Кор`).
- [ ] The fixed table decides the usual short forms that could mean two books (`Ин` is John, `Иона` is Jonah, `Флп`, `Флм`, `Иак`, `Иуд`); a name that is still unclear gives its candidates; an unknown name gives none.
- [ ] Book names of a loaded translation can be added to a `BookNames`, and are then matched like the others.
- [ ] Tests cover each of the 66 books by at least one Russian and one English name, the numbered books, and the ambiguous forms listed in [bible sources](../../research/2026-12-07-bible-sources.md#reference-parsing-libraries-and-alias-data).

## Sub-tickets

- [ ] `Book`.
- [ ] The names data file, built from the checked source, with its notice.
- [ ] `BookNames`: normalizing, exact matching, the fixed table, adding a translation's names.
- [ ] The `system/` doc and the scope's `where` column.

## Notes
