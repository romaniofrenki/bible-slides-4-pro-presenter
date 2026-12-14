---
status: todo
depends_on: [E13-T01]
---

# E13-T04: The grid's label bars, group headers and no-slides strip; the status bar

The slide grid reads as ProPresenter's: rounded group headers tinted in the group's color, a label bar under each slide with its label and running number, a dashed amber strip for an entry with no slides, and a status bar under the grid ([design](../../designs/new-look.md#the-window)).

Covers: PRV-1, PRV-2 (their look).

## Acceptance

- [ ] The model gives the grid's items in list order (a group, or an entry with no slides with its typed text and sentence), each slide's running number, and the status bar's parts (theme name, preset in use, counts), each with a view-free test.
- [ ] The header, the label bar (the marks' icons in white before the number), the strip and the white selection ring are the design's; a click on the strip selects the entry in the list.
- [ ] The status bar replaces the preview's footer: the parts and the size slider; the View menu's sizes still work.
- [ ] The large slide and breaks by hand work as before.
- [ ] `swift test` and `Scripts/check-app.sh` pass; the regions the walk names are in the app doc.

## Sub-tickets

- [ ] The model's items, numbers and status parts, and their tests.
- [ ] The header, the thumbnail's bar, the strip and the ring.
- [ ] The status bar.

## Notes
