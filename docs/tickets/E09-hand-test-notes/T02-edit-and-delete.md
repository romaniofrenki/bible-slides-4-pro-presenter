---
status: todo
depends_on: [E09-T01]
---

# E09-T02: Edit and delete within reach

Editing and deleting an entry are visible and reachable with the mouse and the menus, and ⌫ works after a click on a row. It extends IN-6 and IN-8, which E06-T03 and E07-T03 cover.

Covers: —

## Acceptance

- [ ] A double-click on a row edits it in place, as the [design](../../designs/hand-test-notes.md#editing-an-entry-in-6) says; a double-click on a candidate button only chooses it; one on another row while a row is edited reads that edit first.
- [ ] `Edit Reference` is in the row's context menu (the row clicked) and the `Entry` menu (the selected entry, ↩), on and off as the design says.
- [ ] `Delete` is in the row's context menu (the row clicked) and the `Entry` menu (the selected entry, ⌫), as the [design](../../designs/hand-test-notes.md#deleting-entries-in-8) says; the system's Edit ▸ Delete still works. Removing another row from its context menu keeps the selection; removing the selected one selects as `removeSelection` does. One undo step each, announced.
- [ ] Removing an entry that isn't selected and beginning an edit from a menu are model actions, tested in the model with their undo and their announcements.
- [ ] ⌫ after a click on a row removes it, wherever the focus was before (the add field, the preview, the inspector). ↩ and ⌫ in the add field and in a row's field type and never edit or remove an entry; ⌫ in the large slide is still `Break Automatically`. Checked by hand-built events, and said in the Notes.
- [ ] The screenshots option writes `41-review-context-menu` (a row's context menu open, with `Edit Reference` and `Delete`), or, if a menu can't be pictured, says so in the Notes and `16-review-editing` is reached by a double-click in the walk.
- [ ] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes. (No review of this ticket alone; the epic gate's UI pass covers it.)
- [ ] `docs/system/app.md` describes the double-click, the two items and the keys; DESIGN.md's menus list them.

## Sub-tickets

- [ ] The model's actions: remove an entry by ID, edit from a menu.
- [ ] The double-click, the context menu and the `Entry` menu; ⌫ after a click.
- [ ] The hand-built key check, the pictures, the UI review; the `system/` doc and DESIGN.md.

## Notes
