---
status: todo
depends_on: [E04-T02]
---

# E04-T03: The deck composer and the job

Put planned passages together into the deck, and give both executables one call that goes from the list to the deck.

Covers: IN-7, OUT-3, OUT-5, OUT-6

## Acceptance

- [ ] `DeckComposer` gives one group per passage, in the order given; two passages with the same reference give two groups (IN-7). A group's name is the passage's reference text in language 1 (OUT-5).
- [ ] A group takes the color given for it, or else the next color of the palette; the palette cycles (OUT-6). The palette's colors are ProPresenter's own group colors, as numbers.
- [ ] With one translation, the job uses the single-language preset: the verse box and the reference box of `BibleVerses Regular` (OUT-3).
- [ ] `Job` takes the list's entries, the verse sources, the theme, the preset and the plan input (with breaks and colors per entry), and gives the deck and a result per entry: read and planned, not read (with the parser's outcome), or failed (with the passage error). Entries that failed are left out of the deck and never stop the others.
- [ ] An end-to-end test goes from a list's text to a deck over the fixture theme and the bundled Synodal, and on to bytes that the format module writes and validates.
- [ ] `docs/system/` describes the composer, the palette and the job.

## Sub-tickets

- [ ] `Palette` and `DeckComposer`.
- [ ] `Job` and its results.
- [ ] The end-to-end test.
- [ ] The `system/` doc and the scope's `where` column.

## Notes
