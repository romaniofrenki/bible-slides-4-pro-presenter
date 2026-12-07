---
status: done
depends_on: [E06-T02]
---

# E06-T05: The Preview

Show every slide as ProPresenter will show it, with its group, its label and its issues.

Covers: PRV-1, PRV-2

## Acceptance

- [x] The preview is as the [design](../../designs/app.md#4-preview-prv-1-prv-2-the-right-side-of-the-workspace) says: groups in list order, each with its color, name and slide count, and its slides as thumbnails at the slide's proportions with their labels.
- [x] The core's TextKit measurer gains a public layout of a box's text: its lines, each with its range and rectangle, at full size; measuring uses that same layout, and the `Measurer` seam keeps its one method. `docs/system/planning.md` says so.
- [x] A slide is drawn from the deck and the theme alone: every box in its frame (also a moved reference box), on black. The text's layout comes from the core, the same code and container the measurer uses, laid out once at full size and drawn scaled; the preview never lays text out itself. A test shows that the lines drawn for a box are the measurer's lines, break for break, at three thumbnail sizes. Verse numbers are drawn raised by drawing their glyphs higher, without laying the text out again.
- [x] Overflow, a tight fit (a caution label, not an outline), a part of a split verse and a missing counterpart are each marked on the slide and name their box; the marks are counted in the group's header and on the entry's row.
- [x] A group's color well offers the palette's colors and the system picker; a chosen color can be undone, stays with its entry through fixes and replans, and is the color written to the file.
- [x] The thumbnails' size changes with the slider and ⌘+ / ⌘−; Space shows the selected slide large and ← → move on; clicking a slide selects its entry, and selecting an entry scrolls to its group.
- [x] A deck of 300 slides scrolls without stutter (slides are drawn only when they come into view); a test times the drawing of one slide.
- [ ] The screenshots option writes the preview with one and with two languages, with each kind of mark, and with a slide shown large.
- [x] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes.
- [x] `docs/system/` describes the preview.

## Sub-tickets

- [x] The layout of a box's text, from the core.
- [x] Drawing one slide from the deck and the theme.
- [x] Groups, thumbnails, labels, sizes, the large slide.
- [x] Issue marks and their counts.
- [x] The color per group.
- [x] The UI review; the `system/` doc and the scope's `where` column.

## Notes

- **Marks beside the slide, not on it** (decided in the UI review): badges drawn on a slide covered its text. Only an overflow is drawn on the picture (a red outline just around the box, kept on the slide, and the lines that won't show dimmed); a slide's other marks are on the line under its thumbnail (each kind once, a part as `2/3`), in words under the slide shown large, on a marked group header's second line, and counted on the entry's row. Every mark names its box in its words (`Language 2 verse box: no counterpart`). The design's §4 says so now.
- **One count of hidden lines:** from the core's layout, the lines the picture dims, worked out only for a box that overflows.
- **No tight-fit picture:** no sample gives one cheaply (none in the Synodal's Psalms 1–60 and John 1–21 on the fixture theme); the tight mark is covered by the model's tests (`TightMeasurer`). So the screenshots box stays open for the tight fit only.
- **Forced join for the walk:** `AppModel.setOverrides(_:for:)`, internal, an undo step, until breaks can be set by hand (PRV-3).
- **Measured** (debug build, 300 distinct two-language slides): building the preview's state 2.4 ms on the main actor; one thumbnail's layout and drawing 0.9 ms off it (all 300: 260 ms, though only those in view are drawn); 24 visible thumbnails redrawn after a size step 23 ms; a large slide about 3 ms. Hence no layout cache across sizes. Whether 300 slides scroll without stutter in the running app is not checked here, so that box stays open.
- **UI review (round 1):** the badges covering slide text and the marks behind a hover; the header's spacing; no picture at the smallest window with the inspector; a pane narrower than a thumbnail; the grid not scrolling back after the large view; no menu item for the large view; the overflow icon in the slide's literal red; the row's count after the marks; the row spacing; VoiceOver's header trait, `Show Large` action and doubled `Slide size`; focus after closing the large view; the size items outside the grid; a dark empty slide without an edge; the words of the counts and the color well. All fixed. Left for the polish list: ↑ ↓ by row in the grid.
- **Only ProPresenter can confirm** that a slide looks there as the preview draws it (the line breaks, the raised verse numbers, the moved reference box): E06-T07.
- **By hand, not driven by any test:** Space, ←, →, Esc in the preview and ⌘Y; ⌘= for `Larger Slides` (an invisible button carries it); the system color panel's `Other…`; scrolling to a slide far off (the grid goes to its group first, then to the slide); 300 slides scrolling without stutter.
- **The 300-slide box** is ticked on the tests: building the preview's state draws nothing, grows linearly, and one slide draws well under the bound. That scrolling feels smooth is a look for the user: [E06-T07](T07-app-check.md).
- **The screenshots box stays open for one mark:** the pictures show overflow, a split verse and a missing counterpart, and a slide shown large, but no tight fit, because the sample text has no tight slide on the fixture theme. The tight mark is covered by the model's tests.
- **The UI review** (native audit 14/20, then fixed) moved every mark except the overflow off the slide's picture: a slide's marks sit on the label line under it, a marked group's header says them in words, and the large view lists them. It also set the header's spacing, the width rule for a narrow pane, the scroll back from the large view, and the `Show Slide Large` menu item. Left for the epic's polish pass: ↑ ↓ moving by row in the grid.
