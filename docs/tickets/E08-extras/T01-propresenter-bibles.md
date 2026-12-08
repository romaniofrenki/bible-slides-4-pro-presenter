---
status: todo
depends_on: [E07-T08]
---

# E08-T01: ProPresenter's installed Bibles

Read the Bibles installed in ProPresenter, in the older ZIP + SQLite format, through copies, and offer them like the bundled translations.

Covers: SRC-4

## Acceptance

- [ ] A library target `BibleSources` holds the ZIP reader, the `.rvbible` reader, its cleaner sets and the catalog, as the [design](../../designs/references-and-verses.md#more-sources-src-4-src-5) says. `SlidesCore` imports neither `SQLite3` nor `Compression`; no third-party code is added and no external tool is run.
- [ ] The ZIP reader reads stored and deflated members by the central directory, a member with a data descriptor included, and checks each CRC-32. ZIP64, an encrypted member, another compression method, a member over 256 MB and a file cut short are typed errors, each with its sentence.
- [ ] A `.rvbible` copy becomes a `TranslationData` as the design says: books by `ZBOOK_INDEX`, names as written, chapters with the same number joined, chapter 0 skipped, gaps, a verse number given twice read as a gap and named in the notes, a Psalm's `^^` title split into verse 0, the text cleaned with the file's set, and the columns read by name in either order. The database is opened read-only and immutable.
- [ ] Tests build tiny `.rvbible` files in a temporary folder: a ZIP holding a SQLite database of made-up words in the real schema, with every case above. No installed Bible's text is in the repo or in a test.
- [ ] Every cause in the design's table of files that can't be read gives its typed error and sentence: not a ZIP, the newer USX layout, an encrypted member or database, an unknown database, an unknown book order, no verses.
- [ ] The two cleaner sets do what the design says, each rule tested on made-up words; the RST's set is chosen only for a file whose abbreviation is `RST` and whose language is `Russian`.
- [ ] The catalog lists the `.rvbible` files of both of ProPresenter's folders (a name in both once, from the user's) through copies in the cache folder, removed when each read ends. A test over made-up folders checks that their files, bytes and modification dates are unchanged and that nothing is written outside the copy's folder.
- [ ] The numbering is guessed from `ZBIBLE_LANGUAGE`, can be changed, and is kept in the store's `choices.json` (temporary folders in tests; the store refuses a folder inside ProPresenter's folders). A changed numbering reloads a loaded translation and replans.
- [ ] In the app, the pickers show `Bundled` and `ProPresenter` groups with the available sources. An installed Bible can be chosen for either language and as the list's numbering, and its book names can be typed (IN-9).
- [ ] The Translations sheet is as the [design](../../designs/app.md#the-translations-sheet-src-4-src-5) says for the bundled and the installed groups: each source's state, notes, numbering, the folders it looked in, the listing still running. It opens from the inspector's `Translations…` row and from the app menu. (`Import…` and `Remove…` come with E08-T02.)
- [ ] The command-line tool's `--translation`, `--translation2` and `--typed-in` take a path to a `.rvbible`, read through a copy in a temporary folder; a file that can't be read ends the run with its sentence and exit 2.
- [ ] With `PROPRESENTER_RVBIBLE` naming a copy of the installed RST, a test checks counts only: 66 books, 1,189 chapters, 31,166 verses, 59 Psalm titles as verse 0, no `^^` and no `--` left outside the hyphen words. It is skipped, with its reason, without the variable.
- [ ] The screenshots option writes the sheet with a readable made-up Bible, one in the newer format, one with notes, and the empty ProPresenter group.
- [ ] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes.
- [ ] `docs/system/` describes the reader, the catalog, the sheet and the tool's paths; DESIGN.md has the sheet's components.

## Sub-tickets

- [ ] The ZIP reader.
- [ ] The `.rvbible` reader, its errors and its cleaner sets.
- [ ] The catalog: listing through copies, the numbering choice, loading; the command-line tool's paths.
- [ ] The pickers' groups and the Translations sheet.
- [ ] The UI review; the `system/` docs, DESIGN.md and the scope's `where` column.

## Notes
