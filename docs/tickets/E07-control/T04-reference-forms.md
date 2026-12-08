---
status: todo
depends_on: [E06-T04]
---

# E07-T04: The other reference forms

Read whole chapters, chapter ranges, ranges across chapters and verse lists.

Covers: IN-3

## Acceptance

- [x] The parser reads the numbers as [bible](../../system/bible.md#referenceparser) now describes: items separated by commas; a number before any `:` is a chapter; after one, a bare number is a verse of the chapter the item before it ended in; a one-chapter book reads every bare number as a verse.
- [x] These read as the design says: `Пс 22`, `Пс 22-23`, `Пс 22,23`, `Пс 22,23:1`, `Ин 3:16-4:2`, `Ин 3:16,18,20-22`, `Мф 5:3,5:5-6:2,6:4`, `3:16-18,4:1-5:2,7`, `Иуд 3`, `Иуд 1`, `Иуд 3-5`, `Иуд 3,5`, `Иуд 1:3`, `2 Ин 5`. These stay `malformedNumbers`: `3-4:2`, `3:16-`, `3:16,`, `3:18-16`, `9-8`, `9:1-8:5`, a zero.
- [x] The outcome `unsupportedForm` is gone from the core, the command-line tool and the app, with its sentence.
- [x] The reference text of the typed-in translation reads back as the same numbered verses, for every row of the reference text's table in `docs/system/bible.md`, with the two stated exceptions for Psalm titles; a test walks the table.
- [x] The passage builder gives the verses of each new form in order, a verse named twice once, and its errors (`noSuchChapter`, `noSuchVerse`, `backwardsSpan`) for what only the translation can tell.
- [x] The partial reading and the builder follow, as [app](../../system/app.md#the-reference-builder) now describes: a whole chapter is complete once typed, and the verse grid takes a range into the next chapter.
- [x] The existing cases of the parser's tests pass unchanged, except those that expected `unsupportedForm`.
- [x] `docs/system/` describes the forms.

## Sub-tickets

- [x] The grammar in the parser, and the round trip.
- [x] The passage builder with the new spans.
- [x] The partial reading and the builder.
- [x] The `system/` doc and the scope's `where` column.

## Notes

- **Built.** The parser reads every item as one span of the `Reference` (`ReferenceFormsTests`, the round trip in `ReferenceRoundTripTests`), the passage builder takes them (`PassageFormsTests`), and `unsupportedForm` is gone with its sentence. The partial reading gives the items before the last one and the last one as far as it was read (`itemsBefore`, `lastItem`: where it is, the chapter before it, its points, what it waits for); the builder shows the last item's chapter, with every verse of the text in it lit. A number alone (`1`) gets its numbered books from `BookNames.books(withNamePrefix:)` (Genesis's Ukrainian `1 книга Мойсеева` excluded: only books numbered in canon); the builder no longer filters names itself.
- **The click rule.** A chapter or verse click (and a drag) rewrites only the last item; the items before it stay as typed. A click that can't keep the typed items does nothing. A book click keeps the numbers as typed when the book has every chapter and verse they name; else one item within one chapter keeps what it can with a notice, as before, and anything else is no click. A chapter click moves the last item with its verses, and on a range waiting for its end, a range across or a run of chapters it is the end's chapter, never at or before the start (except a waiting range back to its own chapter). A verse click after a single verse or a waiting range makes the range, across into the chapter shown when that is another; on any complete range it is one verse again, as built. In a one-chapter book a chapter click writes `1:`, since a bare `1` is verse 1.
- **Differences from the design.** The line for a whole chapter is the passage's own text (`Псалом 22:1-6`), not `Псалом 22`: it is what the Review row will show. A range across chapters is made by a typed `-`, then a chapter click, then a verse click: a chapter click on a single verse still moves it, as built.
- **Pictures:** `36-builder-whole-chapter` and `37-builder-across-chapters`.
- **Left to check by hand:** a real click and drag in the panel over these forms (the model is tested; the views draw `chapters` and `verses` unchanged).
