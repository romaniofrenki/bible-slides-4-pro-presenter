---
status: todo
depends_on: [E08-T01]
---

# E08-T02: A translation from a file you supply

Import a translation from the app's own JSON or an eBible-style USFM archive, keep it in the app's own folder, and remove it again.

Covers: SRC-5

## Acceptance

- [ ] `USFMReader` lives in `BibleSources` and keeps its tests; it also gives each book's `\toc2` and `\h`. `build-translation` still rebuilds both bundled files byte for byte (the checks that read the vetted folders still pass where the folders are).
- [ ] A translation file and a USFM archive (a `.zip` or a folder) are read into a draft as the [design](../../designs/references-and-verses.md#a-file-you-supply-src-5) says: the counts, the proposed info, the book names, whitespace-only cleaning for USFM. Tests use made-up words in temporary folders.
- [ ] Each file that can't be imported gives its typed error and sentence: neither JSON nor USFM, a JSON that isn't a translation file, no `*.usfm` files, the USFM reader's own error with its file and line, an ID already used, the store's refusal.
- [ ] The confirmed ID, name, abbreviation, language and numbering follow the design's rules; a draft that breaks one can't be added, and the sheet says which.
- [ ] The store keeps each imported translation as `<id>.json` in the folder it is given, as the design says: it refuses a folder inside ProPresenter's folders before anything is created and on every write (a test checks it), writes atomically, writes an imported file again when its numbering changes, deletes it on removal, and lists a file it can't read as unavailable with its sentence. Tests use temporary folders; no test writes the app's own folder.
- [ ] The pickers show the `Imported` group; an imported translation can be chosen for either language and as the list's numbering, and its book names can be typed.
- [ ] The Translations sheet has `Import…`, the import step and `Remove…` as the [design](../../designs/app.md#the-translations-sheet-src-4-src-5) says; `Remove…` is off for a translation the list uses.
- [ ] The command-line tool's `--translation`, `--translation2` and `--typed-in` take a path to a translation file.
- [ ] The screenshots option writes the import step with a draft, a draft whose ID is used, a file that was refused, and the list with an imported translation.
- [ ] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes.
- [ ] `docs/system/` describes importing, the store and the move of the USFM reader.

## Sub-tickets

- [ ] Moving the USFM reader and keeping the book names.
- [ ] Reading a file into a draft, and its errors.
- [ ] The store, adding and removing; the command-line tool's path.
- [ ] `Import…`, the import step and `Remove…` on the sheet; the `Imported` group in the pickers.
- [ ] The UI review; the `system/` docs, DESIGN.md and the scope's `where` column.

## Notes
