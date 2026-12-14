---
status: todo
depends_on: [E13-T04]
---

# E13-T05: The right column: the selected slide large over the Inspector

The inspector column shows the selected slide large at its top, with its label bar, `Slide 1 of 2`, the layout's size and the fit in words, and the Inspector's settings under it in compact rows with rounded pop-ups ([design](../../designs/new-look.md#the-window)).

Covers: PRV-1 (the preview at the center).

## Acceptance

- [ ] The model gives the preview's words (the layout's size, `Slide 1 of 2`, the group's name, the fit in words and whether it warns, the empty text), each with a view-free test.
- [ ] The column is open at launch, 360 to 420 wide (376 at first), and `Inspector` (⌥⌘I) shows and hides it; on Paste only the Inspector part shows.
- [ ] The Inspector keeps every setting it has now (theme, translations, slides, the selected entry's), in compact rows with the label in a 112 pt column.
- [ ] At 1000 × 700 with the column open, the grid still shows a thumbnail and the Inspector's longest row fits.
- [ ] `swift test` and `Scripts/check-app.sh` pass; the app doc's window and preview sections say what changed.

## Sub-tickets

- [ ] The model's words and their tests.
- [ ] The column's Preview part.
- [ ] The Inspector's rows; the default open state and the walk's pictures.

## Notes
