---
status: done
pr: 95
depends_on: [E13-T04]
---

# E13-T05: The right column: the selected slide large over the Inspector

The inspector column shows the selected slide large at its top, with its label bar, `Slide 1 of 2`, the layout's size and the fit in words, and the Inspector's settings under it in compact rows with rounded pop-ups ([design](../../designs/new-look.md#the-window)).

Covers: PRV-1 (the preview at the center).

## Acceptance

- [x] The model gives the preview's words (the layout's size, `Slide 1 of 2`, the group's name, the fit in words and whether it warns, the empty text), each with a view-free test.
- [x] The column is open at launch, 360 to 420 wide (376 at first), and `Inspector` (⌥⌘I) shows and hides it; on Paste only the Inspector part shows.
- [x] The Inspector keeps every setting it has now (theme, translations, slides, the selected entry's), in compact rows with the label in a 112 pt column.
- [x] At 1000 × 700 with the column open, the grid still shows a thumbnail and the Inspector's longest row fits.
- [x] `swift test` and `Scripts/check-app.sh` pass; the app doc's window and preview sections say what changed.

## Sub-tickets

- [x] The model's words and their tests.
- [x] The column's Preview part.
- [x] The Inspector's rows; the default open state and the walk's pictures.

## Notes

- **The model:** `AppModel.columnPreview` (`ColumnPreview`) and `columnPreviewEmptyText` (`ColumnPreviewTests`). The fit in words is the slide's first issue (an overflow before no counterpart, the words `Next Issue` and the large slide use), else its tight fit; only an issue warns (amber), as only issues are counted in the toolbar. A part of a cut verse is not a fit problem, so it isn't said there (the label bar shows its mark). With no slide selected the empty text is the preview's own while there are no slides, `Нечто 1:1 gives no slides.` for a selected entry without slides, else `No slide is selected.`.
- **The Inspector's order** is the selected entry's group first, then the translations, the slides and the theme (the mockup's order puts the theme last). With the preview on top, the entry's group came below the fold at 1280 × 800 when it was last; first, it sits right under the slide it belongs to.
- **`Inspector` is a fixed heading** (`PaneHeading`, as `Review` and `Preview`) over the scrolling rows, not the mockup's heading inside them: a scroll view at the column's top (on Paste) got an extra top inset of about the toolbar's height.
- **The list's mode picker** is labelled `Verses per slide` in the Inspector too (the mockup's word; `Splitting` was there only to give the longest choice room in the old form). The entry's own picker stays `Splitting`. `ListSettingsControls.modeLabel` is gone; `inRows` lays the controls out in `InspectorRow`s.
- **The walk** closes the column at its start (it is open at launch) and opens it only for the pictures about it, so the others keep their state at full width. New picture `10b-preview-marks-inspector` (the overflow's fit in amber); `04`, `09-…-inspector-smallest`, `38` and `80` now name the column's preview regions, `15-…-inspector-smallest` its empty text.
- **The walk waits for the column on a signal.** Once, on a busy Mac, `09-…-inspector-smallest` was taken with the column still sliding in (`inspector` 235.5 wide at x 764.5 instead of 367.5 at 632.5): three equal drawings had passed as settled, and the fit words past the window's edge lost their region. Before counting drawings, `shoot` now waits until the column's whole frame ends at the window's trailing edge while `inspectorIsOpen` (and until it is gone while closed), and a picture that never settles stops the walk instead of a warning on standard error.
- **One walk stop that isn't T05's:** once, in a full `swift test` run, the walk stopped inside `shootTranslationThatCantLoad` before `59` (the pictures go up to `77`; `59`, `59b` and everything after them are missing; the column is closed there). The test said the app didn't quit within 240 s, yet it failed after 61 s, which points to a clock jump or the Mac sleeping. The cause is unknown; another worktree's walk was running at the same time.
- **Two tests changed their set-up, not their check:** `theInspectorsMenuItemSaysWhatItWillDo` and `goingToItOpensTheInspectorAndClosesTheSheet` assumed the column closed at launch; each closes it first.
- **Still differs from the mockup:** the mockup's Inspector shows five pop-ups; this one keeps every setting (checkboxes for the three switches, `Translations…`, `Theme…` with the presets in use, the entry's group). The meta line shows the group's name (`Иоанна 3:16-17`), as the design says; the mockup's `От Иоанна 3:16` is the slide's own reading.
- **Untested here:** the column's width when the user drags it, and the system's own show/hide animation, only by hand.
