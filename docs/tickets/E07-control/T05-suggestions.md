---
status: done
depends_on: [E07-T04, E06-T03]
---

# E07-T05: Other spellings: suggestions, and several references on a line

Offer the book that was probably meant, and read a line that holds several references.

Covers: IN-5

## Acceptance

- [x] `BookNames.suggestions(for:)` gives up to three books as the [design](../../system/bible.md#booknames) says: a prefix, one edit (two for names of eight letters and more, none under four), the other keyboard layout; in that order, then by the smaller difference in length, then canon order; never for a name the table knows; never by changing a leading number; over both readings of a name with a list marker.
- [x] The order is pinned by tests for `Иоа`, `Иоана`, `Матфеи`, `Jonh`, `By`, `4 Кор`, `1. Иоа`, `Мл` and a name with no near match; one search over the standard table stays under a stated time.
- [x] A comma ends an entry when the text after it, up to the next `,`, `;` or line end, holds a letter: `Ин 3:16, Рим 8:28`, `Ин 3:16, 1 Кор 13:4` and `Ин 3:16,18, Рим 8:28` are two entries each, `Ин 3:16, 18` is one, and a comma at the end of a line (`Ин 3:16, Рим 8:28,`) adds none. Such an entry is counted and numbered like any other and takes its book from the entry before it when it has none.
- [x] A bullet at the start of an entry and quotes or brackets around a whole entry are dropped; `1-е Коринфянам` and the list markers read as before.
- [x] The review row of an unknown book shows the suggestions as numbered candidates under its sentence, and choosing one rewrites the entry and reads it again, as the [design](../../system/app.md#the-review-list) says; nothing is read as a suggested book without that. The command-line tool's report adds `did you mean …?`.
- [x] The existing cases of the parser's and the names table's tests pass unchanged.
- [x] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes. No review of this ticket alone; the epic gate's UI pass covers it.
- [x] `docs/system/` describes suggestions and the comma rule.

## Sub-tickets

- [x] Suggestions in the names table.
- [x] The comma rule, bullets and quotes in the parser.
- [x] The review row and the report.
- [x] The UI review (the epic gate's); the `system/` doc and the scope's `where` column.

## Notes

- The picture is `39-review-suggestions` in the screenshot walk.
