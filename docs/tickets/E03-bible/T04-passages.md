---
status: in-review
depends_on: [E03-T02, E03-T03]
---

# E03-T04: Passages

Turn a reference and a verse source into a passage: its verse units, and the reference text of any run of them.

Covers: SRC-7

## Acceptance

- [x] `PassageBuilder.passage(for:typedIn:from:)` with one translation gives a `Passage` with one `VerseUnit` per verse of the reference, in order, each with its location and text. A unit's ID is its verse's location.
- [x] A chapter or verse the translation doesn't have gives a typed error that names it in the translation's own book name; a range that ends past the chapter's last verse is such an error, never cut short. A book the translation lacks gives its own error.
- [x] A span whose start has no verse begins at the chapter's title where it has one (verse 0), else at verse 1; an end without a verse is the chapter's last verse. A span that names its verses never includes verse 0.
- [x] `referenceText(for:in:)` gives exactly the strings in the design's [table](../../system/bible.md#the-reference-text) for one verse, a run, a run with a verse skipped, a run across a chapter end, a whole chapter, a run that starts with a title, a title alone, and a run the translation has no verse for.
- [x] The book name in every reference text is the translation's own (SRC-7).
- [x] An end-to-end test parses a sample list and builds each passage from the bundled Synodal.

## Sub-tickets

- [x] `Passage`, `VerseUnit` and the builder for one translation, with its errors.
- [x] The reference text.
- [x] The `system/` doc and the scope's `where` column.

## Notes

- The reference text is `referenceText(forUnits:translation:)` (and `referenceText(translation:)` for the whole passage), the name the plan fixed, not `referenceText(for:in:)`.
- `typedIn` and every source must have equal numbering in this ticket; a source with another numbering is refused with `numberingDiffers` in one place in the builder, which SRC-10 (E05-T02) replaces.
- A list across chapters reads `Матфея 5:3,5-6:2,4`: a run names its chapter only when it starts in another chapter than the one named last. A run crosses into the next chapter's verse 1 unless a unit between them lacks a verse in that translation; the passage holds no verse counts, so a reference written as `5:1-47` then `6:1` would read `5:1-6:1` (the parser never makes one).
- Not in the plan, decided here: a verse a reference names twice gives one unit (unique IDs); a span across a chapter end reads through the next chapter's title; a unit no source has a verse for takes its ID from `typedIn`; a backwards span gives no units.
- The end-to-end sample list uses `Чис 7:12-14`: `Числ` is not in the book-name table (`Чис`, `Чисел`, `Числа` are). Adding it is a data change for the name table, not done here.
- Nothing here needs ProPresenter; everything is covered by tests.
