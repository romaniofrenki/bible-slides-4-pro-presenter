---
status: todo
depends_on: [E06-T04]
---

# E06-T06: The Export sheet

Write the file, say what is in it, and hand it to ProPresenter.

Covers: — (the app's part of writing the file, refusing ProPresenter's folders and the version check, which the core already has)

## Acceptance

- [ ] `Export…` in the toolbar and ⌘E open the sheet. The sheet is as the [design](../../designs/app.md#5-export-a-sheet-over-the-workspace) says: the name, the folder, what will be written, what needs a look first (each a link back to its place, and a tick that must be set before entries are left out), the ProPresenter version the file is for and a warning when the installed one differs.
- [ ] A folder inside ProPresenter's folders is refused in the sheet, with the reason, and nothing is written; the refusal is the core's check.
- [ ] Saving writes the validated file; a file of that name is replaced only after asking. A failure to write, or a file the validator refused, is shown in the sheet with its reason, and no file is left behind.
- [ ] After saving: `Show in Finder`, and the saved file's icon can be dragged into another app as that file. `Done` (↩) closes the sheet.
- [ ] With nothing to export the sheet says so and `Save` is off.
- [ ] The sheet's logic (default name and folder, the summary, what needs a look, the refusal, the version line) is in the state model and tested there, writing only to temporary folders.
- [ ] The screenshots option writes the sheet before saving, refused, and after saving.
- [ ] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes.
- [ ] `docs/system/` describes exporting.

## Sub-tickets

- [ ] The sheet's model: name, folder, summary, refusal, version.
- [ ] Saving, replacing, failures.
- [ ] Show in Finder and drag out.
- [ ] The UI review; the `system/` doc and the scope's `where` column.

## Notes
