---
status: done
depends_on: [E07-T08]
---

# E08-T01: ProPresenter's installed Bibles

Read the Bibles installed in ProPresenter, in the older ZIP + SQLite format, through copies: the reader, the catalog that lists them, and the command-line tool's paths.

Covers: SRC-4

## Acceptance

- [x] A library target `BibleSources` holds the ZIP reader, the `.rvbible` reader, its cleaner sets and the catalog, as the [design](../../designs/references-and-verses.md#more-sources-src-4-src-5) says. `SlidesCore` imports neither `SQLite3` nor `Compression`; no third-party code is added and no external tool is run.
- [x] The ZIP reader works in memory as the design's [archive rules](../../designs/references-and-verses.md#reading-an-archive-safely) say: members by the central directory, data after each member's own local header, stored and deflated members, inflating that stops at the declared size, CRC-32 checked, and the caps on members and sizes. ZIP64, an encrypted member, another compression method and a file cut short are typed errors, each with its sentence.
- [x] Tests read hostile made-up archives in a temporary folder: member names with `../` and a leading `/`, a member that inflates past its declared size, too many members, an offset past the end. Each gives its error, and nothing is written outside the copy's folder; a member's name never reaches the file system.
- [x] `RVBibleReader`'s two public functions take the original, copy it into `<cache>/bibles/<UUID>/`, read the copy and remove it; reading a copy is internal. The SQLite member is written as `bible.sqlite3` and opened read-only, immutable, with `trusted_schema` off; the tables it reads must be tables, not views.
- [x] A copy becomes a `TranslationData` as the design says: books by `ZBOOK_INDEX`, names as written, chapters with the same number joined, chapter 0 skipped, gaps, a verse number given twice read as a gap and named in the notes, numbers above the caps refused, a Psalm's `^^` title split into verse 0, the text cleaned with the file's set, and the columns read by name in either order. Tests build tiny `.rvbible` files of made-up words in the real schema in a temporary folder, with every case above. No installed Bible's text is in the repo or in a test.
- [x] Every cause in the design's table of files that can't be read gives its typed error and sentence.
- [x] The two cleaner sets do what the design says, as new cases of `TextCleaner.Rule`, each tested on made-up words. A test pins the `--` exceptions as whole words only (`кто--то` gets a hyphen; `--тот` and `--кафедра` get a dash). The RST's set is chosen only for a file whose abbreviation is `RST` and whose language is `Russian`.
- [x] The numbering is guessed from `ZBIBLE_LANGUAGE` (`Russian` and `Ukrainian` → `rsc`, any other → `eng`) and can be changed. The choice is kept in the store's `choices.json`, beside its `imported` folder, which refuses a folder inside ProPresenter's folders (temporary folders in tests).
- [x] `TranslationCatalog` has the design's interface: it lists the `.rvbible` files of the folders it is given (a name in both once, from the user's), checks each through a copy, loads one, marks it unavailable when a load fails, and keeps the notes of a loaded one. A test over made-up folders checks that their files, bytes and modification dates are unchanged. Leftover copies in `<cache>/bibles/` are removed when the catalog starts.
- [x] The command-line tool's `--translation`, `--translation2` and `--typed-in` take a path to a `.rvbible` by the design's path-or-ID rule, read through a copy in a temporary folder; a file that can't be read ends the run with its sentence and exit 2.
- [x] With `PROPRESENTER_RVBIBLE` naming a copy of the installed RST, a test checks counts only: 66 books, 1,189 chapters, 31,166 verses, 59 Psalm titles as verse 0, no `^^` and no `--` left outside the hyphen words. It is skipped, with its reason, without the variable.
- [x] `docs/system/` describes the reader, the archive rules, the catalog and the tool's paths.

## Sub-tickets

- [x] The ZIP reader and its hostile-archive tests.
- [x] The `.rvbible` reader, its errors and its cleaner sets.
- [x] The catalog's installed group, the numbering choice and the store's `choices.json`.
- [x] The command-line tool's paths; the `system/` docs and the scope's `where` column.

## Notes

- **The reader is synchronous.** `RVBibleReader.metadata` and `.read` are `throws(RVBibleError)`, not `async`: their work is blocking file and SQLite I/O, `slides-cli make` is synchronous, and an `async` reader would have needed a semaphore bridge in the tool. `TranslationCatalog` stays an actor with `async` members, so the app still calls it off the main actor.
- **More in the notes than the design lists:** besides a verse given twice and chapter 0, the notes name a missing verse inside a chapter, a missing chapter before a book's last, and a verse numbered below 1 (left out). A `NULL` verse text reads as empty text.
- **`numberOutOfRange` names the book by the file's own name** (`Песни 1:9999`), the name the slides show; the design's example uses an English one.
- **The ZIP sentences add their cause** after the design's sentence (`… a kind of ZIP file the app doesn't read: it is a ZIP64 file`).
- **The catalog** reads each file again only when its modification date or size changed, and reads the bundled files once for their info. A failed load stays unavailable until the file changes. `setScheme` checks the scheme (`rsc`, `eng`) before the ID.
- **A `.json` path** on the command line is refused with its sentence until importing (E08-T02) reads the app's translation file.
- **Pinned test changed:** `ArgumentsTests.usageNamesTheTranslationOptions` now pins `[--translation <id|path>] [--translation2 <id|path>] [--typed-in <id|path>]`.
- **Run once on the MacBook:** the counts test over a copy of the installed RST passed (66 books, 1,189 chapters, 31,166 verses, 59 titles, no `^^`, no `--`, no notes).
- **Untested here:** the installed KJ21 (no test reads it); the newer format, whose detection (`metadata.xml` and a member in a folder starting with `USX`, no `.sqlite3`) has only seen a made-up archive; the New Russian Translation's file, which hasn't been seen.
