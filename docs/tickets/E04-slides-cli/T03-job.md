---
status: todo
depends_on: [E04-T02]
---

# E04-T03: The job

Hold the list as the user works on it, and give both executables one call that goes from the list to the deck.

Covers: IN-7, OUT-3, OUT-5, OUT-6

## Acceptance

- [ ] A `Job` made from pasted text has one `ListEntry` per entry of the list, each with its own ID, in order. Each entry's text is the parser's standalone text for it, so an entry that took its book from the one before it on its line has that book name in front. Moving, removing or editing an entry keeps the other entries' IDs and what hangs on them.
- [ ] `job.build(with:)` gives a deck with one group per planned entry, in the list's order; two entries with the same reference give two groups, each with its own entry's ID, breaks and color (IN-7). A group's name is the passage's reference text in language 1 (OUT-5).
- [ ] A group takes its entry's color, or else the next color of the palette, which cycles (OUT-6). The palette's colors are ProPresenter's own group colors, as numbers.
- [ ] `build(with:)` takes a preset for one language and a preset for two, defaulting to the two built in for `Basic theme`; with one translation the job uses the first: the verse box and the reference box of `BibleVerses Regular` (OUT-3).
- [ ] `DeckGroup` gains its entry's ID with a default of none, so the writer, the validator and their tests are untouched. `passage.unitID(chapter:verse:)` gives the verse unit of a verse in the typed-in numbering, or nothing.
- [ ] An entry's own mode replaces the list's default for that entry only. Breaks set on one of two equal references change only that one's group.
- [ ] The result per entry ID says: planned (with its passage), not read (with the parser's outcome), or failed (with the passage's error). Entries that aren't planned are left out of the deck and never stop the others. A theme that lacks the preset's layout or boxes, or a font that isn't installed, fails the whole build with a typed error.
- [ ] An end-to-end test goes from a list's text to a deck over the fixture theme and the bundled Synodal, and on to bytes that the format module writes and validates.
- [ ] `docs/system/` describes the job, the list entries and the palette.

## Sub-tickets

- [ ] `Palette`.
- [ ] `ListEntry` and `Job`, made from pasted text.
- [ ] `job.build(with:)` and its results; the group's entry ID in the deck.
- [ ] The end-to-end test.
- [ ] The `system/` doc and the scope's `where` column.

## Notes
