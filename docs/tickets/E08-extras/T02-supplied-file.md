---
status: done
depends_on: [E08-T01]
---

# E08-T02: A translation from a file you supply

Import a translation from the app's own JSON or an eBible-style USFM archive, keep it in the app's own folder, and remove it again, through the catalog.

Covers: SRC-5

## Acceptance

- [x] `USFMReader` lives in `BibleSources` and keeps its tests; it also gives each book's `\toc2` and `\h`, and reads a list of files' texts in memory with the same canon ordering as `books(inFolder:)`. `build-translation` still rebuilds both bundled files byte for byte (the checks that read the vetted folders still pass where the folders are).
- [x] A translation file, a folder of USFM files and a `.zip` of them are read into a draft as the [design](../../designs/references-and-verses.md#a-file-you-supply-src-5) says: the counts, the proposed info, the book names, whitespace-only cleaning for USFM. A ZIP's members are read in memory and never unpacked. Tests use made-up words in temporary folders.
- [x] A hostile made-up USFM archive (member names with `../` and a leading `/`, a member that inflates past its declared size, too many members) is refused with `ZipArchive`'s error, and nothing is written anywhere.
- [x] A draft is checked as the design says before it is kept: book codes, the caps on chapter and verse numbers, at least one verse, and the edition corrections through a `VerseMapper` to each scheme. Each file that can't be imported gives its typed error and sentence, the USFM reader's own error with its file and line included.
- [x] The confirmed ID, name, abbreviation, language and numbering follow the design's rules (`ru` and `uk` guess `rsc`); a draft that breaks one can't be added, and the error says which.
- [x] The store keeps each imported translation as `imported/<id>.json` in the folder it is given, as the design says: it refuses a folder inside ProPresenter's folders before anything is created and on every write (a test checks it), writes atomically, writes an imported file again when its numbering changes, deletes it on removal, and lists a file it can't read as unavailable with its sentence. No ID can name `choices.json`. Tests use temporary folders; no test writes the app's own folder.
- [x] The catalog lists the imported group, and `draft(for:)`, `add(_:as:)` and `remove(_:)` work as the design says.
- [x] The command-line tool's `--translation`, `--translation2` and `--typed-in` take a path to a translation file, read with the import's checks.
- [x] `docs/system/` describes importing, the store and the move of the USFM reader.

## Sub-tickets

- [x] Moving the USFM reader, reading in memory, and keeping the book names.
- [x] Reading a file into a draft, its checks and its errors.
- [x] The store's imported files, adding and removing; the command-line tool's path.
- [x] The `system/` docs and the scope's `where` column.

## Notes

- `USFMBook` gained `shortName` (`\toc2`), `header` (`\h`) and `name`; the two moved tests that compare a whole book whose header has those lines now expect them.
- The USFM reader refuses a chapter above 200 or a verse above 300 (`USFMError.numberOutOfRange`, with file and line): without it a hostile `\v 999999999` would make it build a huge chapter before the import's caps are checked. The caps are shared with `RVBibleReader` (`NumberCaps`); the bundled files still rebuild byte for byte.
- A correction with a number above 300 is refused before a `VerseMapper` is built, for the same reason (`GEN 1:1-999999999`).
- Member names with `../` or a leading `/` are not refused on their own: as the design says, a name is only a key, so such an archive reads and writes nothing; the hostile archive is refused by its other members (one inflating past its declared size, 1,001 members), with `ZipArchive`'s error.
- A ZIP's macOS resource forks (`__MACOSX/`, `._*`) are left alone: a ZIP made by the Finder holds one per file, and they aren't text.
- A USFM draft proposes an ID made of the file's name (`Made Up_usfm` → `made-up-usfm`); the design names none.
- `slides-cli`'s test that pinned the old refusal of a `.json` path is replaced by tests that read one.
- The catalog reads every imported file afresh (with the import's checks) on each listing; a cache by date and size, as for installed Bibles, can come if listing gets slow.
- Untested here: the app's part, which is E08's Translations sheet.
