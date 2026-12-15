---
status: done
pr: 93
depends_on: [E13-T01]
---

# E13-T04: The grid's label bars, group headers and no-slides strip; the status bar

The slide grid reads as ProPresenter's: rounded group headers tinted in the group's color, a label bar under each slide with its label and running number, a dashed amber strip for an entry with no slides, and a status bar under the grid ([design](../../designs/new-look.md#the-window)).

Covers: PRV-1, PRV-2 (their look).

## Acceptance

- [x] The model gives the grid's items in list order (a group, or an entry with no slides with its typed text and sentence), each slide's running number, and the status bar's parts (theme name, preset in use, counts), each with a view-free test.
- [x] The header, the label bar (the marks' icons in white before the number), the strip and the white selection ring are the design's; a click on the strip selects the entry in the list.
- [x] The status bar replaces the preview's footer: the parts and the size slider; the View menu's sizes still work.
- [x] The large slide and breaks by hand work as before.
- [x] `swift test` and `Scripts/check-app.sh` pass; the regions the walk names are in the app doc.

## Sub-tickets

- [x] The model's items, numbers and status parts, and their tests.
- [x] The header, the thumbnail's bar, the strip and the ring.
- [x] The status bar.

## Notes

- **The model.** `AppModel.gridItems` (`SlideGridItem`: `text`, `detail`, `group`, `trailingText`) is built from the Review list's own words (`reviewRows`: the typed text, the reading, the sentence) and the preview's groups, so the header and the row never disagree. The running number is the preview's existing `PreviewSlide.number`; `SlideGridTests` checks it goes on past a strip. `statusParts` names the preset for the list's number of languages (`translationIDs.count`), not the one a failed language 2 fell back to.
- **The label bar** is one view, `LabelBar` (label, trailing words, color, marks, pins, height), for E13-T05 to put under the large slide with `Slide 1 of 2` and 24 high. Its words are `.callout` (12 pt), the user's floor; the mockup's are 11. The pins sit with the marks, white, before the number.
- **The status bar** is there always, with the empty text too (the theme and preset are worth seeing then); the slider only while there are slides. `Show All Slides` moved into it. Where the parts don't fit (beside the inspector at 1000 × 700) whole parts are left out, the preset first, then the theme, rather than each cut in the middle: the model gives the lines to try (`statusLines`, tested), the view shows the first that fits.
- **The strip** is tinted `amberFill` while its entry is selected (the design doesn't say; it shows the click landed). Selecting an entry without slides in the list doesn't scroll the grid to its strip (the preview's scroll targets are groups and slides); not asked for.
- **The region** `preview.footer` is now `preview.status`; `preview.strip.<n>` is new, required in `80-new-look`.
- **A departure from the design, for the user to see:** the grid's edges are 20 pt and the gap between thumbnails across is 20 pt, not the design's 16 and 12. The reason is the join handle (PRV-3): it is 18 wide and centred in the gap before a slide (at x = −`thumbnailGap`/2), so it reaches 19 pt before the thumbnail. In a 12 pt gap it would cover the previous slide, and with a 16 pt edge it would be clipped at a wrapped row's start. Rows are 12 apart, as designed. The status bar is 20 in as well, in line with the grid and the problem bar.
- **Still differs from the mockup:** The thumbnails keep their own width (200 at first) rather than three to a row. The header's square is the color well, a borderless menu button with a 22 pt target.
- **Untested by a test:** the strip's click (a view action setting `selection`), the white ring while the grid has the keys (the walk's pictures show the gray one), and the slider in the status bar; checked by eye in the walk's pictures.
