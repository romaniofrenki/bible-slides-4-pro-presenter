---
status: todo
depends_on: [E06-T03]
---

# E06-T05: The Preview

Show every slide as ProPresenter will show it, with its group, its label and its issues.

Covers: PRV-1, PRV-2

## Acceptance

- [ ] The preview is as the [design](../../designs/app.md#4-preview-prv-1-prv-2-the-right-side-of-the-workspace) says: groups in list order, each with its color, name and slide count, and its slides as thumbnails at the slide's proportions with their labels.
- [ ] A slide is drawn from the deck and the theme alone: every box in its frame (also a moved reference box), the text as the styler draws it, on black. A test compares the drawing's line breaks with the measurer's line count for the same box.
- [ ] Overflow, a tight fit, a part of a split verse and a missing counterpart are each marked on the slide and name their box; the marks are counted in the group's header and on the entry's row.
- [ ] A group's color well offers the palette's colors and the system picker; a chosen color stays with its entry through fixes and replans, and is the color written to the file.
- [ ] The thumbnails' size changes with the slider and ⌘+ / ⌘−; Space shows the selected slide large and ← → move on; clicking a slide selects its entry.
- [ ] A deck of 300 slides scrolls without stutter (slides are drawn only when they come into view); a test times the drawing of one slide.
- [ ] The screenshots option writes the preview with one and with two languages, with each kind of mark, and with a slide shown large.
- [ ] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes.
- [ ] `docs/system/` describes the preview.

## Sub-tickets

- [ ] Drawing one slide from the deck and the theme.
- [ ] Groups, thumbnails, labels, sizes, the large slide.
- [ ] Issue marks and their counts.
- [ ] The color per group.
- [ ] The UI review; the `system/` doc and the scope's `where` column.

## Notes
