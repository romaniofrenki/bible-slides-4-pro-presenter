---
status: done
depends_on: [E06-T04]
---

# E06-T06: The Export sheet

Write the file, say what is in it, and hand it to ProPresenter.

Covers: — (the app's part of writing the file, refusing ProPresenter's folders and the version check, which the core already has)

## Acceptance

- [x] `Export…` in the toolbar and ⌘E open the sheet. The sheet is as the [design](../../designs/app.md#5-export-a-sheet-over-the-workspace) says: the name, the folder, what will be written, what needs a look first (each a link back to its place, and a tick that must be set before entries are left out), the ProPresenter version the file is for and a warning when the installed one differs.
- [x] A folder inside ProPresenter's folders is refused in the sheet, with the reason, and nothing is written; the refusal is the core's check.
- [x] Saving writes the validated file; a file of that name is replaced only after asking. A failure to write, or a file the validator refused, is shown in the sheet with its reason, and no file is left behind.
- [x] After saving: `Show in Finder`, and the saved file's icon can be dragged into another app as that file. `Done` (↩) closes the sheet.
- [x] With nothing to export the sheet says so and `Save` is off.
- [x] The sheet's logic (default name and folder, the summary, what needs a look, the refusal, the version line) is in the state model and tested there, writing only to temporary folders.
- [x] The screenshots option writes the sheet before saving, refused, and after saving.
- [x] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes.
- [x] `docs/system/` describes exporting.

## Sub-tickets

- [x] The sheet's model: name, folder, summary, refusal, version.
- [x] Saving, replacing, failures.
- [x] Show in Finder and drag out.
- [x] The UI review; the `system/` doc and the scope's `where` column.

## Notes

- **For the user's check (E06-T07):** dragging the saved file from the sheet into ProPresenter's library or a playlist; `Choose…`'s open panel (choosing a folder, making a new one); ⎋ closing the sheet; VoiceOver reading a refusal or a failure when it appears. No test here drives them: the tests reach Finder only through a recorder and open no panel.
- **The screenshots' refused state** only checks a path (`/Library/Application Support/RenewedVision/Exports`): nothing is written or created there. The walk's saved file goes into its temporary folder.
- **A slide's item** in "Before you save" selects that slide in the preview, and its entry (`preview.select`), since the Preview ticket (E06-T05) is in.
- **The refusal's sentence** is the core's, reworded for the tool and the app alike: `refused: "<file>" would be inside <folder>, and nothing is ever written into ProPresenter's folders`.
- **Nothing to export** shows the problem bar's sentence when nothing can be planned (a theme that can't be read), else `Nothing to export: no entry of the list gives slides`.
- **Decisions:** the folder is remembered when a file is saved there; the sheet's name goes into the file only, so saving is no undo step; `Save` waits for a plan still running ([app](../../system/app.md#exporting-the-export-sheet)).
- **After the code review and the UI review:** `Choose…`'s panel makes no folder (PL-2); `Export…` and `New List` are off while the sheet is open, and the tick goes when the entries left out change (IN-6); a leading `. ` can't make a hidden file; the line by `Save` names the one thing that holds it; refusals, failures and the saved file are announced; the item list scrolls past about five items.
- **The overflow item** is pictured in `12b-export-items`: no slide of the sample list overflows by itself, so the walk joins the psalm's verses by force with `setOverrides`, as the preview's `10-preview-marks` does. Its logic is tested with a made-up measurer.
- **Undo and Redo** stay the system's items and aren't turned off while the sheet is open (whether they reach the list behind it wasn't checked by hand); if they do, the tick goes, so a changed list is never saved unconfirmed.
- **A folder the save made** for a file that then failed to write stays (empty); only the file is never left behind.
- **The UI review** (native audit 16/20, then fixed) capped the item list in a scroll area, added the line that names what holds `Save`, the announcements for VoiceOver, the folder icon for a folder that doesn't exist yet, and the pictures of the items, a failure and the replace question. The code review closed one gap: the folder panel could make a folder before the PL-2 check, so its New Folder is off. Left for the epic's polish pass: the path control still cuts long folder names, and an overflow item's reason starts with the theme's box name.
