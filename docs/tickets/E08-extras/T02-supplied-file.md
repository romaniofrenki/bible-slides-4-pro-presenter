---
status: todo
depends_on: [E08-T01]
---

# E08-T02: A translation from a file you supply

Import a translation from the app's own JSON or an eBible-style USFM archive, keep it in the app's own folder, and remove it again, through the catalog.

Covers: SRC-5

## Acceptance

- [ ] `USFMReader` lives in `BibleSources` and keeps its tests; it also gives each book's `\toc2` and `\h`, and reads a list of files' texts in memory with the same canon ordering as `books(inFolder:)`. `build-translation` still rebuilds both bundled files byte for byte (the checks that read the vetted folders still pass where the folders are).
- [ ] A translation file, a folder of USFM files and a `.zip` of them are read into a draft as the [design](../../designs/references-and-verses.md#a-file-you-supply-src-5) says: the counts, the proposed info, the book names, whitespace-only cleaning for USFM. A ZIP's members are read in memory and never unpacked. Tests use made-up words in temporary folders.
- [ ] A hostile made-up USFM archive (member names with `../` and a leading `/`, a member that inflates past its declared size, too many members) is refused with `ZipArchive`'s error, and nothing is written anywhere.
- [ ] A draft is checked as the design says before it is kept: book codes, the caps on chapter and verse numbers, at least one verse, and the edition corrections through a `VerseMapper` to each scheme. Each file that can't be imported gives its typed error and sentence, the USFM reader's own error with its file and line included.
- [ ] The confirmed ID, name, abbreviation, language and numbering follow the design's rules (`ru` and `uk` guess `rsc`); a draft that breaks one can't be added, and the error says which.
- [ ] The store keeps each imported translation as `imported/<id>.json` in the folder it is given, as the design says: it refuses a folder inside ProPresenter's folders before anything is created and on every write (a test checks it), writes atomically, writes an imported file again when its numbering changes, deletes it on removal, and lists a file it can't read as unavailable with its sentence. No ID can name `choices.json`. Tests use temporary folders; no test writes the app's own folder.
- [ ] The catalog lists the imported group, and `draft(for:)`, `add(_:as:)` and `remove(_:)` work as the design says.
- [ ] The command-line tool's `--translation`, `--translation2` and `--typed-in` take a path to a translation file, read with the import's checks.
- [ ] `docs/system/` describes importing, the store and the move of the USFM reader.

## Sub-tickets

- [ ] Moving the USFM reader, reading in memory, and keeping the book names.
- [ ] Reading a file into a draft, its checks and its errors.
- [ ] The store's imported files, adding and removing; the command-line tool's path.
- [ ] The `system/` docs and the scope's `where` column.

## Notes
