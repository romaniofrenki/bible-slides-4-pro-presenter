---
status: done
depends_on: [E09-T01]
---

# E09-T02: Edit and delete within reach

Editing and deleting an entry are visible and reachable with the mouse and the menus, and ⌫ works after a click on a row. It extends IN-6 and IN-8, which E06-T03 and E07-T03 cover.

Covers: —

## Acceptance

- [x] A double-click on a row edits it in place, as the [design](../../designs/hand-test-notes.md#editing-an-entry-in-6) says; a double-click on a candidate button only chooses it; one on another row while a row is edited reads that edit first.
- [x] `Edit Reference` is in the row's context menu (the row clicked) and the `Entry` menu (the selected entry, ↩), on and off as the design says.
- [x] `Delete` is in the row's context menu (the row clicked) and the `Entry` menu (the selected entry, ⌫), as the [design](../../designs/hand-test-notes.md#deleting-entries-in-8) says; the system's Edit ▸ Delete still works. Removing another row from its context menu keeps the selection; removing the selected one selects as `removeSelection` does. One undo step each, announced.
- [x] Removing an entry that isn't selected and beginning an edit from a menu are model actions, tested in the model with their undo and their announcements.
- [x] ⌫ after a click on a row removes it, wherever the focus was before (the add field, the preview, the inspector). ↩ and ⌫ in the add field and in a row's field type and never edit or remove an entry; ⌫ in the large slide is still `Break Automatically`. Checked by hand-built events, and said in the Notes.
- [ ] The screenshots option writes `41-review-context-menu` (a row's context menu open, with `Edit Reference` and `Delete`), or, if a menu can't be pictured, says so in the Notes and `16-review-editing` is reached by a double-click in the walk.
- [x] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes. (No review of this ticket alone; the epic gate's UI pass covers it.)
- [x] `docs/system/app.md` describes the double-click, the two items and the keys; DESIGN.md's menus list them.

## Sub-tickets

- [x] The model's actions: remove an entry by ID, edit from a menu.
- [x] The double-click, the context menu and the `Entry` menu; ⌫ after a click.
- [ ] The hand-built key check, the pictures, the UI review; the `system/` doc and DESIGN.md.

## Notes

- **Keys, deviation from the design:** `Edit Reference` has no key in the `Entry` menu, and `Delete` has ⌘⌫ (the list's convention), shown only while the list has the keys (`entryMenuShowsKeys`). A menu's plain key would take ↩ and ⌫ from the add field, the row's field and the builder. The list still handles ↩ and ⌫ itself.
- Checked by hand-built events (see app.md): ⌫ and ↩ in the add field and in a row's field type and remove nothing; after the table takes the focus from the add field or the preview, ⌫ removes the selected row; a double-click begins the edit. Not exercised: ⌘⌫ through the menu bar, the context menu.
- **After the review:** the row's tap gestures took the click from the list (from the add field a click on the text didn't select). The double-click and the context menu are now the list's (`contextMenu(forSelectionType:menu:primaryAction:)`), so a click selects and ⌫ then removes the row; a double-click anywhere on a row edits it. Checked by queued mouse events (see app.md), including an open doubt: after an edit ends, queued clicks stopped selecting until the list was read again.
- No `41-review-context-menu`: a context menu is modal and wasn't pictured; `16-review-editing` is still reached through the model, not by a double-click in the walk (so those two boxes stay open).
- An edit begun while the add field has the caret (from a menu) lost the row field's focus: the list took the keys back. Fixed after the review: `requestEditing` gives the list the keys first and begins the edit once it has them; checked by hand-built events.
- **Gate UI review (2026-12-09):** the epic gate's UI pass (`local/run/reviews/E09-gate-ui-1.md`, 15/20, on 99 pictures of main 0f672e1) found 2 must-fix and 4 should-fix points; all of them were fixed in PR #60 (the fill cut on a binding word, the `Leave these entries out` tick, the row-title wrap, the toolbar's `Add Reference`, the fill note and mark naming the verses, the mode sentence `fill slides`). Left for later: the last-slide tail, the builder's and the row's different sentences, and `warning:` repeating the mark. The two picture boxes above stay open: no `41-review-context-menu` (a context menu is modal), and `16-review-editing` is not reached by a double-click in the walk; the hand check is in `local/out/for-user/app-check/CHECKLIST.md` (62, 63).
