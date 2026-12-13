# Translations from outside the app

ProPresenter's installed Bibles (SRC-4) and translations from files you supply (SRC-5), listed by one catalog and read into the same `TranslationData` as a bundled file ([translations](translations.md)), so the passage builder, the numbering and the planner don't change. Everything here is in the library target `BibleSources` (`Sources/BibleSources/`), which depends on `SlidesCore` and uses the system's `SQLite3` and `Compression`; `SlidesCore` imports neither, no third-party code is used and no external tool is run. `BibleSources` also holds the USFM reader (`USFMReader`, [translations](translations.md#building-a-data-file)), which `TranslationTools` uses to build the bundled files. The app's part (the Translations sheet) is still to come: [app design](../designs/app.md#the-translations-sheet-src-4-src-5).

## The ZIP reader (`ZipArchive`)

`ZipArchive(data:)` reads an archive in memory; `members` lists it, and `data(of: member)` gives one member's bytes. It trusts nothing in the file:

- **The members are the central directory's**, found from the end record (the last one whose comment ends exactly at the file's end). Each member's data starts after its own local header, whose name and extra-field lengths are read there, since they can differ from the central directory's. The sizes and the CRC-32 come from the central directory, so a member with a data descriptor (the installed files' `rvmetadata.xml`) reads.
- **A member's name is never a path.** It is a key to choose a member (`../a`, `/a` and `a/../../b` are kept as written); nothing in `ZipArchive` touches the file system.
- **Offsets and lengths are checked:** the central directory must lie before the end record, every entry inside it, every local header before it, every member's data inside the file.
- **Stored and deflated members only.** Deflate is raw deflate through `Compression` (`COMPRESSION_ZLIB`), in 64 KB steps that stop once the output passes the declared size; the result must be exactly the declared size, and its CRC-32 must match.
- **Caps** (`maxMembers`, `maxMemberSize`, `maxTotalSize`): at most 1,000 members, each at most 256 MB inflated, 512 MB in all, by the declared sizes, checked before anything is inflated; a file larger than 512 MB is refused before it is read (`ZipArchive.checkSize`, which `RVBibleReader` also asks before it copies a file).

A USFM archive you supply (below) is read the same way: its `*.usfm` members' bytes in memory, never written.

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
6. **Verses:** `ZVERSE_NUMBER` is the index. A number that isn't there is a gap (`null`), noted as missing; a number given twice in one chapter is a gap too, noted as given twice, since the reader can't tell which row is right. A verse numbered below 1 is left out and noted. A chapter above 200 or a verse above 300 is an error (`NumberCaps`, the same caps as the USFM reader's and the import's).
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
| `TextCleaner.importedUSFM` | `collapseWhitespace` | a USFM archive you supply: eBible's Synodal set is that file's, not every eBible file's |
| `TextCleaner.online` (in SlidesCore, since `OnlineSources` can't see `BibleSources`) | `collapseWhitespace` | every online translation's verses and titles, after its provider removed its own markup ([online sources](online-sources.md#the-library-onlinelibrary)) |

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

## A file you supply (`TranslationImport`)

Three kinds of file can be imported (SRC-5); `TranslationImport.read(_ file:)` tells them by what the path is:

| Path | Read as |
|---|---|
| a folder | eBible-style USFM: its `*.usfm` files, read in memory, through `USFMReader.books(from:)`. macOS's resource forks (`._*`) are left alone. Refused above 1,000 files, a file above 256 MB, or 512 MB in all |
| `*.zip` | the same files in an archive: `ZipArchive` gives each `*.usfm` member's bytes in memory (UTF-8), and `USFMReader.books(from:)` reads them as a folder's, the member's name serving only as the file's name in errors. macOS's resource forks (`__MACOSX/`, `._*`) are left alone; other members are ignored. The file is refused by its size before it is read (512 MB) |
| `*.json` | the app's own translation file ([format](translations.md#the-data-file)), taken as it is: its text is already ours. Refused by its size before it is read (512 MB) |

Anything else is `notATranslation`. Nothing is written while a file is read.

**The draft** (`TranslationImport.Draft`): `file` (the name of what was read), `data` (a `TranslationData` with the book names), `proposed` (`data.info`) and `counts` (books, chapters, verses: a non-null text after the title). A translation file proposes its own `info`, edition corrections included. USFM proposes the file's name as the name (a `.zip` without its extension), an ID made of it (lowercased, every run of other characters one `-`: `Made Up_usfm` → `made-up-usfm`), no abbreviation, no language and `eng`. Each USFM book is named by its `\toc2`, else its `\h`, else its code, and its text is cleaned with `TextCleaner.importedUSFM` only. The reader knows only eBible's Synodal and KJV markers, so another marker (`\q2`, `\x`), a verse bridge or a number above the caps is the reader's own error, with the file and the line.

**The checks, before a draft is given:** every book code is one of the 66, each once; no book has more than 200 chapters or a chapter more than 300 verses (`NumberCaps`); at least one verse has text; and, when the file's scheme is `rsc` or `eng`, its corrections are read by building a `VerseMapper` from its numbering to each scheme, so a file that would fail at planning is refused now. A correction with a number above 300 is refused before that, since a range such as `GEN 1:1-999999999` would otherwise be expanded verse by verse.

**Confirming** (`TranslationImport.confirm(_:as:usedIDs:) -> TranslationData`): the draft's books with the info you confirm, after its rules, in this order: the ID is lowercase ASCII letters, digits and `-`, not empty (so it never names another file or leaves the folder, and `propresenter:` can't be one); the name, abbreviation and language aren't blank; the numbering is `rsc` or `eng` (`Numbering.guessed(language:)` in SlidesCore gives `rsc` for `ru` and `uk`, `eng` otherwise, as for an installed Bible), its corrections readable as above; the ID is used by no other source (`usedIDs`). `TranslationImport.translationFile(at:)` reads a translation file with the checks and its own info's rules: the store reads its files with it, and the command-line tool a translation given by its path.

`TranslationImportError`, an `ExplainedError`, one case per cause:

| Case | Sentence |
|---|---|
| `unreadable(file:reason:)` | `can't read "a.json": ` and the system's reason |
| `notATranslation(file:)` | `"a.txt" isn't a translation file (.json), a folder of USFM files or a ZIP of them` |
| `notATranslationFile(file:reason:)`: the decoder's reason, in the file's keys | `"a.json" isn't a translation file: no "info"` (`"info.id" has the wrong type`, `it isn't JSON`) |
| `noUSFMFiles(file:)` | `"a.zip" holds no USFM files (*.usfm)` |
| `damaged(file:_:)`: the archive's error | its sentence ([above](#the-zip-reader-ziparchive)) |
| `notText(file:member:)` | `"a.zip" can't be imported: "GEN.usfm" isn't UTF-8 text` |
| `usfm(file:_:)`: the reader's `USFMError` | `"a.zip" can't be imported: "usfm/GEN.usfm", line 3: the marker \q2 isn't one the app reads here` |
| `unknownBook(file:code:)`, `bookTwice(file:code:)` | `"a.json" has a book the app doesn't know: XYZ`, `"a.json" gives the book GEN twice` |
| `numberOutOfRange(file:place:)` | `"a.json" has a chapter or verse number the app doesn't take: Песни 1:301` |
| `badCorrection(file:entry:)` | `"a.json" has a numbering correction the app can't read: GEN 1:x` |
| `noVerses(file:)` | `"a.json" holds no verses` |
| `idUsed(_:)`, `badID(_:)` | `the ID "russyn" is already used by another translation`; `the ID is empty`, `the ID "a b" can only have lowercase letters, digits and "-"` |
| `emptyName`, `emptyAbbreviation`, `emptyLanguage`, `unknownScheme(_:)` | `the name is empty`, …; `no numbering "lxx"; the numberings: rsc, eng` |

`TranslationImportTests` read made-up words in temporary folders: a translation file, a folder, a `.zip` of the same files in another order and under a folder (the same books as the folder's, nothing written), member names with `../` and a leading `/` (only keys), a hostile archive (a member that inflates past its declared size, 1,001 members) refused with `ZipArchive`'s error and nothing written, every check and rule, and every sentence. `TranslationCatalogImportTests` import through the catalog.

## The catalog (`TranslationCatalog`) and the store (`TranslationStore`)

`TranslationCatalog` is the one place to ask for translations. It is an actor, so the app can call it off the main actor and two calls never race on the store. Everything it needs is given to it, so tests give temporary folders and made-up files.

| Member | What it does |
|---|---|
| `init(proPresenterFolders: [URL], cacheFolder: URL, store: TranslationStore, online: [OnlineLibrary] = [])` | The Bible folders, the user's first; the cache for copies; the store; a library per online service ([online sources](online-sources.md)), none by default. Removes the copies' folders left in `<cacheFolder>/bibles/` by a crash: only entries named as a UUID that aren't symbolic links, and nothing when `bibles` is a link or lies inside ProPresenter's folders. Other entries are left alone; no link is followed. The bundled translations come from the core's bundle |
| `entries() async -> [Entry]` | Every source on the Mac, never waiting on the network (SRC-6): the bundled first, then ProPresenter's, then the imported, each group by name. It lists the `*.rvbible` files of the folders afresh (a name in two folders once, from the first) and checks each through `RVBibleReader.metadata`; a file is read again only when its modification date or size changed. A file that can't be listed is unavailable with the error's sentence, named by the Bible's name when the error carries one (`RVBibleError.bibleName`: the newer format), else by its file name. The imported files are read afresh, with the import's checks; one that can't be read is listed by its ID, unavailable with its sentence, and stays until you remove it. |
| `Entry` | `id`, `name`, `shortName`, `language`, `group` (`.bundled`, `.proPresenter`, `.imported`, `.online`), `scheme`, `schemeCanChange` (false for a bundled one), `state` (`.available` or `.unavailable(sentence)`), `notes` (empty until loaded; always empty for an imported or online one), `attribution` (the copyright notice; nil but for an online one) |
| `onlineEntries() async -> OnlineEntries` | The online group (below), each library's listing asked afresh: `entries`, by name across the services, and `problems`, why a library's listing failed, its `OnlineError` by service ID (`plain`: `.noKey`; the app words it and decides from its case); empty when every listing worked. The app shows it after the imported group |
| `onlineServices` | the services the catalog has a library for, in order; known at once, without a listing (the Translations sheet's key row) |
| `isOnline(_ id:) -> Bool` (nonisolated) | Whether the ID is an online translation of a service the catalog has a library for, by its form (`youversion:111`): known at once, with no listing and no request. The app groups a chosen ID no listing names by it, and never falls back from one as missing |
| `load(_ id:) async throws -> any VerseSource` | The bundled file, the installed Bible through `RVBibleReader.read`, or the imported file (its ID is its file's name), each a `TranslationData`; or an online translation's `OnlineTranslation` through its library. Numbered by the scheme in use. An installed Bible's load that fails marks the entry unavailable with the error's sentence until the file changes; a load keeps its notes. An online one's failure leaves the entry available |
| `setScheme(_:for:) throws` | Keeps another numbering (`TranslationCatalog.schemes`: `rsc`, `eng`): an installed or online source's in the store's choices, an imported one's by writing its file again; refused for a bundled one |
| `draft(for file: URL) async throws -> TranslationImport.Draft` | Reads a file you supply ([above](#a-file-you-supply-translationimport)) |
| `add(_ draft:, as info:) throws -> Entry` | Confirms the draft (no bundled or imported source may have the ID) and keeps it in the store |
| `remove(_ id:) throws` | Deletes an imported translation's file; `notImported` for any other source |

**The online group** is each library's translations. An entry's ID is `<service>:<translation>` (`youversion:111`), built and read only by `OnlineService.translationID(_:)` and `translation(in:)`; no bundled or imported ID can be one (they have no `:`); its `name` and `language` are the listing's, and its `attribution` too (nil for YouVersion, whose listing has no notice: the sheet shows a chosen translation's notice from the loaded one, `load` → `info.attribution`, so `onlineEntries()` makes no request per translation), its `shortName` the abbreviation; `schemeCanChange` is true and `state` always `.available`. Its `scheme` is the one chosen in the store's choices, else `OnlineService.numbering(for:)`'s: the service's configured numbering for the translation, else the language's guess (the rule the library loads by too). A library whose listing fails (no key, a refused key, offline, any `OnlineError`) gives no entries and its error in `problems` (a cancelled listing counts as `connectionFailed`); the other libraries are listed as ever, and `entries()` never asks a library.

`load` of an ID that a library's service reads as its own (`translation(in:)`) asks that library (`OnlineLibrary.load`) with the numbering chosen for it: none when nothing is chosen (the library falls back to the service's, then the guess); the service's own numbering, corrections and all, when the choice is its scheme; else the chosen scheme without corrections. An ID with no library is `unknownID`. Its failure (an `OnlineError`) is thrown as it is and marks nothing, since it may pass; the planner decides what to remember.

An installed Bible that can't be listed is an entry too, named by its file, `.unavailable` with its sentence. `TranslationCatalogError` (`unknownID`, `schemeFixed`, `unknownScheme`, `notImported`: `"Синодальный перевод" isn't an imported translation, so it can't be removed`) says itself in one sentence, as every error here does (`ExplainedError`).

**The store,** `TranslationStore(folder:home:)`, is the app's own translations folder (`~/Library/Application Support/Bible Slides/Translations/`). It writes exactly two kinds of file there, each whole and atomically:

- **`choices.json`** (`formatVersion` 1, `schemes` by ID): the numbering chosen for each installed Bible and online translation. A missing or unreadable file is read as no choices, a scheme that isn't `rsc` or `eng` is dropped, and a newer version's file is never changed (`TranslationStoreError.newerFormat`).
- **`imported/<id>.json`**: each imported translation, converted once into the app's own file (`TranslationData.encoded()`), so the original can move or go; its numbering lives in it, and `keep` writes it again when the numbering changes. `importedIDs()` lists the files whose names an ID can make; `imported(_:)` reads one with the import's checks (`TranslationImport.translationFile(at:)`); `removeImported(_:)` deletes one.

The store follows the [presets store](model.md#the-presets-store-presetstore-th-4) and reads its files afresh on each call. It refuses a folder inside ProPresenter's folders through `OutputLocation.check` before anything is created and again on every write and removal, the `imported` folder too. An ID other than lowercase letters, digits and `-` is refused before anything is touched (`badID`), so none leaves the folder or names `choices.json` (an ID `choices` is `imported/choices.json`). An `imported` folder that is a symbolic link is refused (checked with `lstat`, before and after it is made; `importedIsALink`) and listed as empty, as the copies folder is. `TranslationStoreError` also has `writeFailed`, `keepFailed(file:reason:)` and `removeFailed(file:reason:)`, each with the system's reason.

`TranslationCatalogTests` run over made-up user and shared folders: the order and groups, a name in both folders, unreadable and non-Bible files, loading and notes, a load that fails, the numbering kept across catalogs, leftover copies removed, and the folders' files, bytes and modification dates unchanged after listing and loading. `TranslationStoreTests` cover the choices' file, an unreadable and a newer one, the imported files (beside the choices, nothing else left in the folder, written again, removed, an unreadable one), the IDs that could leave the folder, an `imported` folder that is a link (its target untouched) and the refusals. `TranslationCatalogImportTests` add, list, load, renumber and remove made-up translations, a USFM archive among them, and refuse an ID already used. `TranslationCatalogOnlineTests` run libraries over `FakeTransport`s serving the made-up online Bible (`PlainJSONProvider`, `PlainJSONFixture`, `OnlineFixtureBible` in TestSupport) with a key in memory: the group's order and fields, two services' translations sorted together, `entries()` unchanged and sending no request, no key, offline, one of two listings failing, a problem gone once the listing works, a load's names, counts and numbering (the guess, the service's, the choice, the service's corrections kept only for its scheme), the choice kept across catalogs, a failed load that leaves the entry available, and an ID with no library.

## The command-line tool

`slides-cli make` takes a path wherever it takes a translation's ID: a `.rvbible` is read through `RVBibleReader.read` with a temporary folder as the cache, any other path as the app's own translation file through `TranslationImport.translationFile(at:)`: [cli](cli.md#a-translation-by-its-path).
