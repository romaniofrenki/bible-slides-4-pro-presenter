---
status: todo
depends_on: [E06-T04]
---

# E07-T04: The other reference forms

Read whole chapters, chapter ranges, ranges across chapters and verse lists.

Covers: IN-3

## Acceptance

- [ ] The parser reads the numbers as the [design](../../designs/references-and-verses.md#parsing-in-3-in-5) says: items separated by commas; a number before any `:` is a chapter; after one, a bare number is a verse of the chapter the item before it ended in; a one-chapter book reads every bare number as a verse.
- [ ] These read as the design says: `Пс 22`, `Пс 22-23`, `Пс 22,23`, `Пс 22,23:1`, `Ин 3:16-4:2`, `Ин 3:16,18,20-22`, `Мф 5:3,5:5-6:2,6:4`, `3:16-18,4:1-5:2,7`, `Иуд 3`, `Иуд 1`, `Иуд 3-5`, `Иуд 3,5`, `Иуд 1:3`, `2 Ин 5`. These stay `malformedNumbers`: `3-4:2`, `3:16-`, `3:16,`, `3:18-16`, `9-8`, `9:1-8:5`, a zero.
- [ ] The outcome `unsupportedForm` is gone from the core, the command-line tool and the app, with its sentence.
- [ ] The reference text of the typed-in translation reads back as the same numbered verses, for every row of the reference text's table in `docs/system/bible.md`, with the two stated exceptions for Psalm titles; a test walks the table.
- [ ] The passage builder gives the verses of each new form in order, a verse named twice once, and its errors (`noSuchChapter`, `noSuchVerse`, `backwardsSpan`) for what only the translation can tell.
- [ ] The partial reading and the builder follow, as the [design](../../designs/app.md#the-builder-with-in-3) says: a whole chapter is complete once typed, and the verse grid takes a range into the next chapter.
- [ ] The existing cases of the parser's tests pass unchanged, except those that expected `unsupportedForm`.
- [ ] `docs/system/` describes the forms.

## Sub-tickets

- [ ] The grammar in the parser, and the round trip.
- [ ] The passage builder with the new spans.
- [ ] The partial reading and the builder.
- [ ] The `system/` doc and the scope's `where` column.

## Notes
