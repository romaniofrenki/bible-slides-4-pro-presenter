---
status: done
depends_on: [E04-T02]
pr: 22
---

# E04-T03: The job

Hold the list as the user works on it, and give both executables one call that goes from the list to the deck.

Covers: IN-7, OUT-3, OUT-5, OUT-6

## Acceptance

- [x] A `Job` made from pasted text has one `ListEntry` per entry of the list, each with its own ID, in order. Each entry's text is the parser's standalone text for it, so an entry that took its book from the one before it on its line has that book name in front. Moving, removing or editing an entry keeps the other entries' IDs and what hangs on them.
- [x] `job.build(with:)` gives a deck with one group per planned entry, in the list's order; two entries with the same reference give two groups, each with its own entry's ID, breaks and color (IN-7). A group's name is the passage's reference text in language 1 (OUT-5).
- [x] A group takes its entry's color, or else the next color of the palette, which cycles (OUT-6). The palette is the app's own: eight distinct colors (changed from ProPresenter's group colors in review: its settings are never copied into the repo).
- [x] `build(with:)` takes a preset for one language and a preset for two, defaulting to the two built in for `Basic theme`; with one translation the job uses the first: the verse box and the reference box of `BibleVerses Regular` (OUT-3).
- [x] `DeckGroup` gains its entry's ID with a default of none, so the writer, the validator and their tests are untouched. `passage.unitID(chapter:verse:)` gives the verse unit of a verse in the typed-in numbering, or nothing.
- [x] An entry's own mode replaces the list's default for that entry only. Breaks set on one of two equal references change only that one's group.
- [x] The result per entry ID says: planned (with its passage), not read (with the parser's outcome), or failed (with the passage's error). Entries that aren't planned are left out of the deck and never stop the others. A theme that lacks the preset's layout or boxes, or a font that isn't installed, fails the whole build with a typed error.
- [x] An end-to-end test goes from a list's text to a deck over the fixture theme and the bundled Synodal, and on to bytes that the format module writes and validates.
- [x] `docs/system/` describes the job, the list entries and the palette.

## Sub-tickets

- [x] `Palette`.
- [x] `ListEntry` and `Job`, made from pasted text.
- [x] `job.build(with:)` and its results; the group's entry ID in the deck.
- [x] The end-to-end test.
- [x] The `system/` doc and the scope's `where` column.

## Notes

- **Palette:** the app's own eight distinct colors (`Palette.standard`), not ProPresenter's group colors: its settings are never copied into the repo, and its list runs through shades of one hue, so neighbouring groups looked alike.
- **For later: a palette color follows the group's position**, not the entry, so deleting or moving an entry recolours the groups after it. Fine for the command line; the app will store the color in `entry.color` when an entry is first planned (`ListEntry.color` exists, so no interface change is needed). An entry's own color never changes.
- **For later: `passage.unitID(chapter:verse:)` reads translation 0** today, which equals the typed-in translation until numberings are mapped. The numbering ticket (E05-T02) makes it read the typed-in verse.
- **No source** fails the build with `Job.BuildError.noTranslation`.
- **An entry's text that holds more than one entry** (`Ин 3:16; 4:1`) is reported as not read, with the first entry's outcome, even when that is a reference; the app decides whether to split it.
- **The font check runs only when an entry is planned:** a list where no entry plans never measures, so a missing font goes unnoticed until one does.
- **Untested here:** importing the end-to-end file into ProPresenter (the user runs import tests). `List to file` pins no slide counts, since they depend on the Mac's fonts.
