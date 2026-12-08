# Translations from outside the app

ProPresenter's installed Bibles (SRC-4), listed by one catalog and read through copies into the same `TranslationData` as a bundled file ([translations](translations.md)), so the passage builder, the numbering and the planner don't change. Everything here is in the library target `BibleSources` (`Sources/BibleSources/`), which depends on `SlidesCore` and uses the system's `SQLite3` and `Compression`; `SlidesCore` imports neither, no third-party code is used and no external tool is run. A file you supply (SRC-5) is still to come: [references design](../designs/references-and-verses.md#a-file-you-supply-src-5).

## The ZIP reader (`ZipArchive`)

`ZipArchive(data:)` reads an archive in memory; `members` lists it, and `data(of: member)` gives one member's bytes. It trusts nothing in the file:

- **The members are the central directory's**, found from the end record (the last one whose comment ends exactly at the file's end). Each member's data starts after its own local header, whose name and extra-field lengths are read there, since they can differ from the central directory's. The sizes and the CRC-32 come from the central directory, so a member with a data descriptor (the installed files' `rvmetadata.xml`) reads.
- **A member's name is never a path.** It is a key to choose a member (`../a`, `/a` and `a/../../b` are kept as written); nothing in `ZipArchive` touches the file system.
- **Offsets and lengths are checked:** the central directory must lie before the end record, every entry inside it, every local header before it, every member's data inside the file.
- **Stored and deflated members only.** Deflate is raw deflate through `Compression` (`COMPRESSION_ZLIB`), in 64 KB steps that stop once the output passes the declared size; the result must be exactly the declared size, and its CRC-32 must match.
- **Caps** (`maxMembers`, `maxMemberSize`, `maxTotalSize`): at most 1,000 members, each at most 256 MB inflated, 512 MB in all, by the declared sizes, checked before anything is inflated; a file larger than 512 MB is refused before it is read (`ZipArchive.checkSize`, which `RVBibleReader` also asks before it copies a file).

`ZipArchive.Error`, each with `sentence(file:)`:

| Case | Sentence |
|---|---|
| `notAZip`: no end record (not a ZIP, cut short, or one part of an archive split over disks) | `"a.zip" isn't a ZIP file, or is cut short` |
| `encrypted(member:)`: flag bit 0 or 6, or method 99; found when the member is read | `"a.zip" can't be read: its member "m" is encrypted` |
| `zip64`, `tooManyMembers`, `tooLarge(member:)`, `tooLargeInAll`, `fileTooLarge`, `outsideTheFile`, `unsupportedMethod(member:method:)`, `wrongSize(member:)` (more, less, or damaged deflate data), `wrongChecksum(member:)` | `"a.zip" is damaged, or a kind of ZIP file the app doesn't read: ` and the cause (`it is a ZIP64 file`, `its member "m" fails its CRC-32 check`, …) |

`ZipArchiveTests` build hostile archives with the test-only `ZipWriter` (`TestSupport`): names with `../` and a leading `/`, a member that inflates past its declared size (and one short of it), 1,001 members, offsets past the end, a file cut short, ZIP64, an encrypted member, method 12, a wrong CRC-32.

## ProPresenter's installed Bibles (`RVBibleReader`)

ProPresenter keeps `.rvbible` files in `/Library/Application Support/RenewedVision/RVBibles/v2/` and `~/Library/Application Support/RenewedVision/RVBibles/v2/`. The app reads the older format: a ZIP with `rvmetadata.xml` (root `RVBibleMetdata`, with `name` and `abbreviation`) and one SQLite file with Core Data's tables `ZBIBLE`, `ZBOOK`, `ZCHAPTER`, `ZVERSE`. What the installed RST and KJ21 hold is in the [references design](../designs/references-and-verses.md#propresenters-installed-bibles-src-4).

| Function | What it does |
|---|---|
| `RVBibleReader.metadata(installed:cacheFolder:) throws(RVBibleError) -> RVBibleMetadata` | The `id`, `name`, `shortName`, `language` and guessed `scheme`, after checking the archive, the metadata and the database's tables. Reads no verses |
| `RVBibleReader.read(installed:cacheFolder:) throws(RVBibleError) -> RVBible` | `data`, a `TranslationData`, and `notes`: what was read as a gap or left out, and why |

**Through a copy (PL-2).** Each call refuses a cache folder inside ProPresenter's folders (`OutputLocation.check`, before anything is made) and refuses a file larger than 512 MB by its size alone, before it is copied. The copies folder `<cacheFolder>/bibles` is refused when it is a symbolic link (checked with `lstat`, without following it, before and after it is made) and, like each copy's folder, checked with `OutputLocation.check`. An original that, its links resolved, isn't a regular file (a folder named `x.rvbible`) is refused before anything is copied; the call copies the file a link points to, so the copy is a real one, into a new `<cacheFolder>/bibles/<UUID>/copy.rvbible`, reads the copy and removes that folder when it ends, also after an error. The original is opened only to be copied; reading a copy is internal, so no caller can open an original. The text is never written anywhere else.

**How a copy is read:**

1. **The archive** by `ZipArchive`. `rvmetadata.xml` is read in memory with `XMLParser` (external entities never resolved). The one member whose name ends in `.sqlite3` is written into the copy's folder as `bible.sqlite3`: its own name is never a path.
2. **The database** is opened through `SQLite3`, read-only and immutable (`file:…?immutable=1`, so SQLite writes no journal), with `PRAGMA trusted_schema = OFF` (`SQLiteFile`, internal). Before reading anything the reader checks in `sqlite_master` that the four tables are tables, not views, with the columns it reads; it reads nothing else. Every column is read by name, so either column order of the installed files reads.
3. **The info:** the name and abbreviation from `rvmetadata.xml`, else the `ZBIBLE` row, else the file's name without `.rvbible`. The language from `ZBIBLE_LANGUAGE`: `Russian` → `ru`, `Ukrainian` → `uk`, `English` → `en`, any other as written. The ID is `propresenter:` and the file's name (`propresenter:rst-ru`); `shortName` is the abbreviation. The numbering is guessed: `rsc` for `Russian` and `Ukrainian`, `eng` for any other, without corrections.
4. **Books** by `ZBOOK_INDEX` (Protestant order, `Book(number:)`), named by `ZBOOK_NAME` as written. A file with fewer books reads; an index outside 1–66 or given twice is an error.
5. **Chapters:** rows with the same number in one book are one chapter (the RST's Romans 14). A chapter numbered below 1 is left out with its verses and named in the notes; a chapter the book lacks below its last is empty (`[null]`) and noted as missing.
6. **Verses:** `ZVERSE_NUMBER` is the index. A number that isn't there is a gap (`null`), noted as missing; a number given twice in one chapter is a gap too, noted as given twice, since the reader can't tell which row is right. A verse numbered below 1 is left out and noted. A chapter above 200 or a verse above 300 is an error.
7. **Psalm titles:** a Psalm's verse 1 that starts with a closed `^^…^^` block followed by more text gives the block as verse 0 and the rest as verse 1. A whole-verse title stays verse 1; unpaired marks are removed by the cleaner.
8. **Text:** every verse and title is cleaned with the file's set (below).

**Notes** are sentences in the file's book names: `Книга 0 is left out: a chapter numbered 0`, `Книга 3 is missing`, `Книга 2:2 is missing`, `Книга 2:4 is given twice, so it is left out`.

**The newer format** (a ZIP with `metadata.xml` and a `USX` folder, no `.sqlite3`; ProPresenter 7.3 and later) isn't read: it gives its error.

### The cleaner sets

A set belongs to one source ([translations](translations.md#the-cleaner-src-8)). The rules are cases of the core's `TextCleaner.Rule`; the sets are in `BibleSources` (`CleanerSets.swift`):

| Set | Rules | For |
|---|---|---|
| `TextCleaner.proPresenter` | `removeTitleMarks`, `collapseWhitespace` | every installed Bible (the KJ21 ends each verse with a line break) |
| `TextCleaner.proPresenterRST` | `removeTitleMarks`, `doubleHyphenIsDash`, `asciiQuotesAreCurly`, `collapseWhitespace` | a file whose abbreviation is exactly `RST` and whose `ZBIBLE_LANGUAGE` is exactly `Russian` (`TextCleaner.forInstalledBible(abbreviation:language:)`) |

`doubleHyphenIsDash` turns `--` into a spaced dash, except where it joins a particle to its word, where it is a hyphen: the whole word right after it is `нибудь`, `либо`, `то`, `ка` or `таки` with a letter right before it, or the whole word right before it is `кое` with a letter right after it. So `кто--то` and `кое--что` get a hyphen, `--тот` and `--кафедра` a dash. `asciiQuotesAreCurly` turns `` ` `` into `“` and `'` into `”`. The added-word brackets `[…]` stay.

### What a file that can't be read gives

`RVBibleError`, an `ExplainedError`, one case per cause. `metadata` gives the first five kinds, so a Bible that fails there can be listed as unavailable with its sentence; `read` can also give the last three.

| Case | Sentence |
|---|---|
| `notABibleFile(file:)`: not a ZIP, cut short, or a ZIP with neither a database nor the newer layout | `"name.rvbible" isn't a ProPresenter Bible file` |
| `newerFormat(name:)` | `"New Russian Translation" is in ProPresenter's newer Bible format, which the app doesn't read yet` |
| `encryptedOrDamaged(name:)`: an encrypted member, or a database SQLite can't open | `"New Russian Translation" can't be read: its file is encrypted or damaged` |
| `damaged(file:_:)`: the archive's error | `"name.rvbible" is damaged, or a kind of ZIP file the app doesn't read: ` and its cause |
| `unknownDatabase(name:reason:)`: more than one `.sqlite3` member; a table or column missing, or a view | `"Russian Synodal Translation" has a database the app doesn't know: no column ZVERSE_CONTENT` |
| `unknownBookOrder(name:)` | `"Russian Synodal Translation" orders its books in a way the app doesn't know` |
| `numberOutOfRange(name:place:)`, the book by the file's name | `"Russian Synodal Translation" has a chapter or verse number the app doesn't take: Псалтирь 1:9999` |
| `noVerses(name:)` | `"Russian Synodal Translation" holds no verses` |
| `copyFailed(file:reason:)`: the original couldn't be copied | `can't copy "name.rvbible": ` and the system's reason |
| `notAFile(file:)`: the original, its links resolved, isn't a regular file | `can't copy "x.rvbible": it isn't a file` |
| `refused(_:)`: the cache folder, the copies folder or a copy's folder lies inside ProPresenter's folders | the refusal's own sentence |
| `copiesFolderIsALink(_:)`: `<cacheFolder>/bibles` is a symbolic link | `refused: the folder for copies "…/bibles" is a symbolic link, and a Bible is only copied into a real folder` |

### Tests

The tests never read ProPresenter's folders. `RVBibleFixture` (`TestSupport`) builds tiny `.rvbible` files of made-up words in the real schema, in either column order, with the system's SQLite and `ZipWriter`, in temporary folders. `RVBibleReaderTests` and `RVBibleErrorTests` cover every rule and every row above, and check that the originals' bytes and modification dates don't change and that nothing is left in the cache or written outside the copy's folder, whatever the member's name. `CopiesFolderTests` cover a `bibles` folder that is a link (its target untouched by the cleanup and by a read), the cleanup's other entries and UUID-named links, a sparse file one byte over the cap, a folder named `x.rvbible` (nothing copied) and a link to a Bible (read; its target unchanged).

`InstalledRSTTests` reads a copy of the installed RST named by `PROPRESENTER_RVBIBLE`, counts only, and is skipped with its reason without it: 66 books, 1,189 chapters, 31,166 verses, 59 Psalm titles as verse 0, no `^^` and no `--` left, no notes.

## The catalog (`TranslationCatalog`) and the store (`TranslationStore`)

`TranslationCatalog` is the one place to ask for translations. It is an actor, so the app can call it off the main actor and two calls never race on the store. Everything it needs is given to it, so tests give temporary folders and made-up files.

| Member | What it does |
|---|---|
| `init(proPresenterFolders: [URL], cacheFolder: URL, store: TranslationStore)` | The Bible folders, the user's first; the cache for copies; the store. Removes the copies' folders left in `<cacheFolder>/bibles/` by a crash: only entries named as a UUID that aren't symbolic links, and nothing when `bibles` is a link or lies inside ProPresenter's folders. Other entries are left alone; no link is followed. The bundled translations come from the core's bundle |
| `entries() async -> [Entry]` | The bundled first, then ProPresenter's, each group by name. It lists the `*.rvbible` files of the folders afresh (a name in two folders once, from the first) and checks each through `RVBibleReader.metadata`; a file is read again only when its modification date or size changed |
| `Entry` | `id`, `name`, `shortName`, `language`, `group` (`.bundled`, `.proPresenter`; `.imported` is reserved for SRC-5), `scheme`, `schemeCanChange` (false for a bundled one), `state` (`.available` or `.unavailable(sentence)`), `notes` (empty until loaded) |
| `load(_ id:) async throws -> TranslationData` | The bundled file, or the installed Bible through `RVBibleReader.read`, numbered by the scheme in use. A load that fails marks the entry unavailable with the error's sentence until the file changes; a load keeps its notes |
| `setScheme(_:for:) throws` | Keeps another numbering (`TranslationCatalog.schemes`: `rsc`, `eng`) for an installed source; refused for a bundled one |

An installed Bible that can't be listed is an entry too, named by its file, `.unavailable` with its sentence. `TranslationCatalogError` (`unknownID`, `schemeFixed`, `unknownScheme`) says itself in one sentence, as every error here does (`ExplainedError`).

**The numbering choice** is kept by `TranslationStore(folder:home:)` in `choices.json` (`formatVersion` 1, `schemes` by ID), in the app's own translations folder, where imported translations will sit beside it in `imported/` (SRC-5). The store follows the [presets store](model.md#the-presets-store-presetstore-th-4): it refuses a folder inside ProPresenter's folders through `OutputLocation.check` before anything is created and again on every write, reads the file afresh on each call, writes it whole and atomically, reads a missing or unreadable file as no choices, drops a scheme that isn't `rsc` or `eng`, and never changes a newer version's file (`TranslationStoreError.newerFormat`).

`TranslationCatalogTests` run over made-up user and shared folders: the order and groups, a name in both folders, unreadable and non-Bible files, loading and notes, a load that fails, the numbering kept across catalogs, leftover copies removed, and the folders' files, bytes and modification dates unchanged after listing and loading. `TranslationStoreTests` cover the file, an unreadable and a newer one, and the refusals.

## The command-line tool

`slides-cli make` takes a path to a `.rvbible` wherever it takes a translation's ID, and reads it through `RVBibleReader.read` with a temporary folder as the cache: [cli](cli.md#a-translation-by-its-path).
