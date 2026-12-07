---
status: in-progress
depends_on: [E06-T02]
---

# E06-T05: The Preview

Show every slide as ProPresenter will show it, with its group, its label and its issues.

Covers: PRV-1, PRV-2

## Acceptance

- [ ] The preview is as the [design](../../designs/app.md#4-preview-prv-1-prv-2-the-right-side-of-the-workspace) says: groups in list order, each with its color, name and slide count, and its slides as thumbnails at the slide's proportions with their labels.
- [ ] The core's TextKit measurer gains a public layout of a box's text: its lines, each with its range and rectangle, at full size; measuring uses that same layout, and the `Measurer` seam keeps its one method. `docs/system/planning.md` says so.
- [ ] A slide is drawn from the deck and the theme alone: every box in its frame (also a moved reference box), on black. The text's layout comes from the core, the same code and container the measurer uses, laid out once at full size and drawn scaled; the preview never lays text out itself. A test shows that the lines drawn for a box are the measurer's lines, break for break, at three thumbnail sizes. Verse numbers are drawn raised by drawing their glyphs higher, without laying the text out again.
- [ ] Overflow, a tight fit (a caution label, not an outline), a part of a split verse and a missing counterpart are each marked on the slide and name their box; the marks are counted in the group's header and on the entry's row.
- [ ] A group's color well offers the palette's colors and the system picker; a chosen color can be undone, stays with its entry through fixes and replans, and is the color written to the file.
- [ ] The thumbnails' size changes with the slider and ⌘+ / ⌘−; Space shows the selected slide large and ← → move on; clicking a slide selects its entry, and selecting an entry scrolls to its group.
- [ ] A deck of 300 slides scrolls without stutter (slides are drawn only when they come into view); a test times the drawing of one slide.
- [ ] The screenshots option writes the preview with one and with two languages, with each kind of mark, and with a slide shown large.
- [ ] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes.
- [ ] `docs/system/` describes the preview.

## Sub-tickets

- [ ] The layout of a box's text, from the core.
- [ ] Drawing one slide from the deck and the theme.
- [ ] Groups, thumbnails, labels, sizes, the large slide.
- [ ] Issue marks and their counts.
- [ ] The color per group.
- [ ] The UI review; the `system/` doc and the scope's `where` column.

## Notes
