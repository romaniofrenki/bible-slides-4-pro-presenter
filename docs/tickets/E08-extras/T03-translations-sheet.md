---
status: todo
depends_on: [E08-T02]
---

# E08-T03: The Translations sheet

The screen for SRC-4 and SRC-5: the pickers' three groups and the Translations sheet, over the catalog.

Covers: — (the screen for the two new sources; their rows belong to E08-T01 and E08-T02)

## Acceptance

- [ ] The app takes the catalog as its dependency in place of `translations` and `loadTranslation`; the model's tests give one over temporary folders with made-up Bibles and files.
- [ ] The pickers show `Bundled`, `ProPresenter` and `Imported` groups with the available sources, as the [design](../../designs/references-and-verses.md#the-catalog-the-app-and-the-command-line-tool) says: the bundled group from the start, the others when the listing ends; a remembered choice from those groups shows its ID until then and falls back if it isn't found. Any source can be chosen for either language and as the list's numbering, and its book names can be typed (IN-9).
- [ ] The sheet is as the [design](../../designs/app.md#the-translations-sheet-src-4-src-5) says: the three sections with each source's name, abbreviation, language, numbering and state; the folders it looked in; notes once a source has been loaded; `Import…` with its import step; `Remove…`, asking first and off for a translation the list uses; `Done`.
- [ ] It opens from the inspector's `Translations…` row and from the app menu.
- [ ] Each state of the design shows as it says: no Bible installed, a Bible that can't be read, one that failed when loaded, a loaded one with notes, nothing imported, an import refused, an ID already used (`Add` off), the app's folder refused, the listing still running.
- [ ] A numbering chosen on the sheet replans when the list uses that translation; importing, removing and choosing a numbering aren't undone. The sheet's logic is the state model's and is tested there; nothing is written outside the app's own folder and the cache, and nothing in ProPresenter's folders is touched.
- [ ] The screenshots option writes the sheet with a readable made-up Bible, one in the newer format, one with notes, the empty ProPresenter group, the import step with a draft, a draft whose ID is used, a refused file, and the list with an imported translation.
- [ ] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes.
- [ ] `docs/system/` describes the sheet and the pickers' groups; DESIGN.md has the sheet's components.

## Sub-tickets

- [ ] The catalog in the model; the pickers' groups and the remembered choices.
- [ ] The sheet's model and its states.
- [ ] The sheet, the import step and `Remove…`.
- [ ] The UI review; the `system/` docs and DESIGN.md.

## Notes
