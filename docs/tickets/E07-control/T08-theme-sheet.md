---
status: todo
depends_on: [E07-T07, E06-T05]
---

# E07-T08: The theme sheet

Point the app at another theme and map its boxes, in a screen.

Covers: TH-3

## Acceptance

- [ ] The sheet is as the [design](../../designs/app.md#the-theme-sheet-th-3-th-4) says: the theme file, one or two languages, the preset pop-up, the layout and a pop-up per slot, a picture of the layout with the mapped boxes outlined and named, and a sample slide drawn through the mapping with the real measurer.
- [ ] It opens from the inspector's `Theme…` row, from `Edit Mapping…` in the problem bar, and from the app menu.
- [ ] A guessed mapping is marked as a guess until it is changed or saved. `Save`, `Save As…` and `Delete` work as the design says; a built-in preset can't be changed.
- [ ] Each state of the design shows as it says: a file that isn't a theme, a layout without text boxes, a slot missing or a box used twice (`Save` off), a preset whose theme file is gone.
- [ ] Closing the sheet replans the list with the chosen presets; choosing a preset is one undo step, choosing the theme file is not undone.
- [ ] The sheet's logic is the state model's and is tested there; nothing is written outside the app's own folder, and nothing in ProPresenter's folders is touched.
- [ ] The screenshots option writes the sheet with the built-in mapping, a guessed one, and a mapping with a slot missing.
- [ ] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes.
- [ ] `docs/system/` describes the sheet.

## Sub-tickets

- [ ] The sheet's model.
- [ ] The sheet, its pictures and states.
- [ ] The UI review; the `system/` doc and the scope's `where` column.

## Notes
