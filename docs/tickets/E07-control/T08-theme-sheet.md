---
status: done
depends_on: [E07-T07, E06-T05]
---

# E07-T08: The theme sheet

Point the app at another theme and map its boxes, in a screen.

Covers: TH-3

## Acceptance

- [x] The sheet is as the design said ([app](../../system/app.md#the-theme-sheet-th-3)): the theme file, one or two languages, the preset pop-up, the layout and a pop-up per slot, a picture of the layout with the mapped boxes outlined and named, and a sample slide drawn through the mapping with the real measurer.
- [x] It opens from the inspector's `Theme…` row, from `Edit Mapping…` in the problem bar, and from the app menu.
- [x] A guessed mapping is marked as a guess until it is changed or saved. `Save`, `Save As…` and `Delete` work as the design says; a built-in preset can't be changed.
- [x] Each state of the design shows as it says: a file that isn't a theme, a layout without text boxes, a slot missing or a box used twice (`Save` off), a preset whose theme file is gone.
- [x] Closing the sheet replans the list with the chosen presets; choosing a preset is one undo step, choosing the theme file is not undone.
- [x] The sheet's logic is the state model's and is tested there; nothing is written outside the app's own folder, and nothing in ProPresenter's folders is touched.
- [x] The screenshots option writes the sheet with the built-in mapping, a guessed one, and a mapping with a slot missing.
- [x] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes.
- [x] `docs/system/` describes the sheet.

## Sub-tickets

- [x] The sheet's model.
- [x] The sheet, its pictures and states.
- [x] The UI review; the `system/` doc and the scope's `where` column.

## Notes

- **Built-in preset offered where it fits.** The store offers the built-in presets for `Basic theme`'s file only; the sheet also offers one on another theme when it checks clean there, since the list uses it on any theme until another is chosen.
- **Closing applies, and asks first about changes not saved.** `Done` and ⎋ close the sheet: the saved or built-in presets chosen become the list's in one undo step, and the list is planned once. With a changed preset or a mapping not saved yet, the sheet first asks `Save the mapping before closing?` (`Save…`, `Don't Save`, `Cancel`). On a mapping not saved yet the one button is `Save…`, which asks for a name. `Done` is off while a chosen file is read.
- **A chosen theme file is read once.** The sheet reads it through the model's reader and hands the read to the model (remembered, not undone); a file that isn't a theme leaves the sheet and the list on the old one.
- **The sample slide** is `Ин 3:16` from the bundled Synodal (and the KJV for language 2), planned with the list's settings by the model's planner and drawn by the preview's renderer.
- **One sheet at a time.** `Theme…` and `Edit Mapping…` are off while the Export sheet is open; `Export…`, `New List`, `Open List…` and `Read the List` are off while the theme sheet is open.
- **Not built:** renaming a saved preset. The store can (`PresetStore.rename`), the sheet has no control for it yet; a preset is renamed by saving it under the new name and deleting the old one.
- **Reviews.** The code review's nine findings and the UI review's findings were fixed in one round: one read of a chosen file; the sample planned when the theme arrives, with a sentence when it can't be; the guess mark kept until a save succeeds; the store read when the sheet opens, not on every look; the built-in chosen on a fallen-back case set by its ID; `Done` off while a file is read; `Read the List` off while the sheet is open; the region for each slot row; the inspector naming both presets in use and a fall-back; the question before closing with changes not saved; slot names on plates in the primary color; pictures of more states (a file that isn't a theme, the densest state at 1000 × 700 in light and dark, the name, the delete question, a theme file that is gone, names of 40 characters); no hold line without a theme or on a mapping not changed; announcements for a save and a new guess; the sample slide and each box in words for VoiceOver; pop-ups of one width with truncating titles and a 12 pt gap before the mapping; one `Save…` on a mapping not saved yet; `New Mapping` and `Unsaved Mapping`; the caption `Boxes` and the VoiceOver name `Layout picture`; slot titles worded as the marks name boxes (`Language 2 reference`); the delete message promising nothing it can't keep; the shortcut in `Edit Mapping…`'s help. Left for later: an unmapped box has no name in the picture.
- **The format module's "not a theme" reasons** now end the sentence lowercase and without a full stop (`… can't be used: it can't be read as a ProPresenter theme`), as DESIGN.md asks of a problem sentence; the tests pinning them changed with them.
- **Untested here** (no test drives them): the open panel of `Choose…` (it can't make a folder), the name sheet and the two dialogs as views (they are pictured), the menus' on and off states while a sheet is open, ⎋, whether VoiceOver reads a pop-up item's spoken form, and VoiceOver's reading of the pictures.
- **Hand checks for the user:**
  1. Open the inspector (⌥⌘I): the `Theme` row shows `Basic theme` and the presets in use for one language and for two; `Theme…` opens the sheet. Check the layout picture and the sample slide match ProPresenter's layout.
  2. In the sheet, `Choose…` a file that isn't a theme (any text file): the sheet stays on `Basic theme` and says why; then choose another theme from `~/Documents/ProPresenter/Themes/`: the sheet guesses its boxes (`Guessed from the theme. Check the boxes.`).
  3. Change a box, `Save As…` a name (`RU only`), `Done`: the list's slides use the new boxes; ⌘Z takes the choice back. Export and import the file in ProPresenter.
  4. Change a box and press `Done` without saving: the sheet asks `Save the mapping before closing?`; `Cancel` keeps it open, `Don't Save` closes and the list is as before.
  5. Reopen the sheet, `Delete` the preset: it asks first, and the list falls back to the built-in preset at once.
  6. With a theme the built-in preset doesn't fit, the problem bar offers `Edit Mapping…`.
  7. The app menu's `Theme…` (⇧⌘T) opens the sheet; while it is open, `Export…`, `New List`, `Open List…` and `Read the List` are off. With VoiceOver, the slot pop-ups read each box in words, and the sample slide reads its text's reference.
- **With the Review list:** while the theme sheet is open the Review list stays as it is (adding, removing, `Next Issue` and the list's keys are off), as behind the Export sheet; opening the sheet reads an edit in progress first. Left for the epic's polish pass: an unmapped box has no name in the layout picture, and a preset can't be renamed.
