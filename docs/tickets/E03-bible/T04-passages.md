---
status: todo
depends_on: [E03-T02, E03-T03]
---

# E03-T04: Passages

Turn a reference and a verse source into a passage: its verse units, and the reference text of any run of them.

Covers: SRC-7

## Acceptance

- [ ] `PassageBuilder.passage(for:typedIn:from:)` with one translation gives a `Passage` with one `VerseUnit` per verse of the reference, in order, each with its location and text. A unit's ID is its verse's location.
- [ ] A chapter or verse the translation doesn't have gives a typed error that names it in the translation's own book name; a range that ends past the chapter's last verse is such an error, never cut short. A book the translation lacks gives its own error.
- [ ] A span whose start has no verse begins at the chapter's title where it has one (verse 0), else at verse 1; an end without a verse is the chapter's last verse. A span that names its verses never includes verse 0.
- [ ] `referenceText(for:in:)` gives exactly the strings in the design's [table](../../designs/references-and-verses.md#model-and-interfaces) for one verse, a run, a run with a verse skipped, a run across a chapter end, a whole chapter, a run that starts with a title, a title alone, and a run the translation has no verse for.
- [ ] The book name in every reference text is the translation's own (SRC-7).
- [ ] An end-to-end test parses a sample list and builds each passage from the bundled Synodal.

## Sub-tickets

- [ ] `Passage`, `VerseUnit` and the builder for one translation, with its errors.
- [ ] The reference text.
- [ ] The `system/` doc and the scope's `where` column.

## Notes
