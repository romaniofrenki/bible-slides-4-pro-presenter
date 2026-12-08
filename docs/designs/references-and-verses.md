# References and verses

This design turns the pasted list into passages of verse text in one or two translations. The facts behind it are in [bible sources](../research/2026-12-07-bible-sources.md) and [Synodal data](../research/2026-12-07-synodal-data.md).

Covers: IN-3, IN-4, IN-5, IN-9, SRC-1, SRC-3, SRC-4, SRC-5, SRC-6, SRC-8, SRC-9, SRC-10.

## Design

### Model and interfaces

Everything here lives in `SlidesCore/Bible` and is plain values ([modules](app.md#modules)), except the readers of ProPresenter's Bibles and of your own files, which live in `BibleSources` ([below](#more-sources-src-4-src-5)). Three steps turn the pasted list into text: the parser reads each line, the review step shows how it was read, and the passage builder fetches the verses.

**The model:**

- **`Book`** and **`VerseLocation`** are built: [bible](../system/bible.md#books). A one-chapter book reads `Иуд 3` as verse 3.
- **`Reference`** and **`ParsedEntry`** are built: [bible](../system/bible.md#references). A start or end of a span without a verse means the start or the end of the chapter, which only a translation can fill in (whole chapters, IN-3). The start of a chapter is its title where it has one, so `Пс 22` shows the title and `Пс 22:1-6` doesn't.
- **`TranslationInfo`** and its `Numbering` are built: [translations](../system/translations.md#verse-sources).
- **`Passage`** and **`VerseUnit`** are built: [bible](../system/bible.md#passages), lined up through the numbering mapping ([numbering](../system/numbering.md)).

**The interfaces:**

| Interface | What it does |
|---|---|
| `BookNames.match(_ text:)` | Built: [bible](../system/bible.md#booknames). A loaded translation's book names are added to it, so they can always be typed (IN-9). Later it also suggests near matches (IN-5) |
| `ReferenceParser.parse(_ list:)` | Built for IN-1 and IN-2: [bible](../system/bible.md#referenceparser). IN-3 adds the other number forms |
| `VerseSource` (protocol) | Built, with the bundled translations and an in-memory source for tests: [translations](../system/translations.md#verse-sources). ProPresenter's installed Bibles (SRC-4) and a file you supply (SRC-5) are read into the same `TranslationData`, so it keeps its one adapter ([below](#more-sources-src-4-src-5)) |
| `PassageBuilder.passage(for: Reference, typedIn: VerseSource, from: [VerseSource])` | Built, with sources in other numberings lined up through `VerseMapper`: [bible](../system/bible.md#passagebuilder), [numbering](../system/numbering.md) |
| `TextCleaner` | Built, with the rule sets for eBible's Synodal and KJV: [translations](../system/translations.md#the-cleaner-src-8). The sets for ProPresenter's Bibles are [below](#the-cleaner-sets) |
| `passage.referenceText(forUnits:translation:)` | Built: [bible](../system/bible.md#the-reference-text) |

**Rules that hold everywhere:**

- Verse counts and the existence of a verse always come from a translation's own data, never from a numbering table. The two Synodal editions we compared differ from each other and from the published table in six chapters ([Synodal data](../research/2026-12-07-synodal-data.md#missing-verses-and-numbering)).
- A list is always typed in the numbering of one translation (default: language 1's). So every check, and the builder's lists of chapters and verses (IN-10), read that translation's data.

### Parsing (IN-3, IN-5)

The parser is built for IN-1 and IN-2: [bible](../system/bible.md#referenceparser). It splits the list, evens out the dashes, splits the name from the numbers, looks up the book and takes a missing book from the entry before it. What is left:

1. **The other number forms (IN-3).** The numbers are a list of items separated by commas; each item is a chapter, a verse or a range, read in the order written:
   - **Before any `:`** a number is a chapter: `3` is the whole chapter, `3-4` the chapters 3 to 4, `3,5` the chapters 3 and 5.
   - **With a `:`** an item is `CH:V`, `CH:V-V` or `CH:V-CH:V`; after it, a bare number is a verse of the chapter the item before it ended in (`3:16,18,20-22`; `5:3,5:5-6:2,6:4`).
   - **A one-chapter book** has no chapter to name, so every bare number before a `:` is a verse: `Иуд 3` is verse 3, `Иуд 1` verse 1, `Иуд 3-5` the verses 3 to 5, `Иуд 3,5` the verses 3 and 5; `Иуд 1:3` reads too.
   - Spaces are allowed around `:`, `-` and `,`; both kinds of dash are already read. A range whose start names no verse and whose end does (`3-4:2`), a zero and a number left unfinished (`3:16-`, `3:16,`) stay `malformedNumbers`, as today. So does a range that runs backwards within what the parser can see (`3:18-16`, `9-8`, `9:1-8:5`); `backwardsSpan` stays the passage builder's, for what only a translation can tell.
   - Each item becomes one span of the `Reference`, so the model doesn't change. The outcome `unsupportedForm` goes away, with its sentence and the places that show it. A span that names a whole chapter starts at the chapter's title where it has one, as built.
   - **Reading back what the app writes.** The reference text of the translation the list is typed in (`Матфея 5:3,5:5-6:2,6:4`) reads back as the same numbered verses, for every form of [the reference text](../system/bible.md#the-reference-text); a test walks that table. Psalm titles are the exception, because verse 0 is never written as a number: a title reads back only inside a run across chapters (`Псалом 22:6-23:1`); a run that starts or ends at a title reads back without it, and a title alone (`Псалом 22`) reads back as its whole Psalm.
   - The builder's partial reading follows: a whole chapter is complete once its chapter is typed, and the verse grid takes a range into the next chapter ([app](app.md#the-builder-with-in-3)).
2. **Several references on one line (IN-5).** A comma ends an entry when the text after it, up to the next `,`, `;` or line end, holds a letter (`Ин 3:16, Рим 8:28`; `Ин 3:16, 1 Кор 13:4`); otherwise the comma stays inside the numbers (`Ин 3:16, 18`). An entry cut off this way is an entry like any other: it is counted, it takes its book from the entry before it when it has none, and the command-line tool numbers it. A bullet at the very start of an entry (`•`, `*`, or a dash followed by a space) and quotes or brackets around a whole entry are dropped the way list markers are; a dash inside a name (`1-е Коринфянам`) is untouched.
3. **Other spellings (IN-5).** `BookNames.suggestions(for:)` gives up to three books for a name the table doesn't know, best first, and none for a name it knows:
   - a book with a name that begins with the typed text (`Иоа`), or that the typed text begins with;
   - a book with a name one edit away (a letter wrong, missing, extra, or two swapped), two edits for names of eight letters and more, and none when the typed name is shorter than four letters, where one edit reaches dozens of short forms. Edits are counted on the normalized forms and never touch a leading number (`4 Кор` suggests nothing);
   - the same text typed on the other keyboard layout (`By` for `Ин`), matched exactly. Names with a letter that sits on a punctuation key of the other layout (`б`, `ж`, `х`, `э`, `ю`) can't be found this way.

   **Order:** the three sources in that order; within one, the smaller difference in length first, then canon order; a book is listed once. A name with a list marker (`1. Иоа`) is searched in both readings. The search runs only for a name the table doesn't know, once per entry, over the table's normalized keys with the edit distance cut off at its limit.

   It only suggests. The outcome stays `bookNotFound`; the review step shows the suggestions as the numbered candidates it already has for an ambiguous name ([app](app.md#suggestions-in-the-list-in-5)), and the command-line tool's report adds `did you mean …?`. Nothing is ever read as a suggested book without the operator choosing it.

Whether the chapters and verses exist is not the parser's question. The passage builder checks that against the translation, so an entry can be read correctly and still fail there.

### Verse text (SRC-1 to SRC-8)

The bundled Synodal and KJV are built: their data files, the cleaner and the tool that builds them, the KJV's book names and its numbering corrections ([translations](../system/translations.md)). Both translations' corrections are applied by the numbering mapping ([numbering](../system/numbering.md)). Still to come:

- **Text as written (SRC-8)** holds for every later source: words, brackets, Psalm titles and quotes stay as the translation has them, and each source brings a cleaner set that converts only its own file-format artifacts.
- **More sources:** ProPresenter's installed Bibles (SRC-4) and a file you supply (SRC-5), [below](#more-sources-src-4-src-5).

### More sources (SRC-4, SRC-5)

Two more places a translation can come from. Both end in a `TranslationData`, the shape of a bundled file, so the passage builder, the numbering and the planner don't change. Where they show in the app is the [Translations sheet](app.md#the-translations-sheet-src-4-src-5).

#### Model and interfaces

A new library target, `BibleSources`, holds the readers, so `SlidesCore` never imports SQLite or a decompressor. It depends on `SlidesCore`; the app, the command-line tool and `TranslationTools` depend on it.

| Interface | What it does |
|---|---|
| `ZipArchive(data:)` | Our own ZIP reader: the central directory, then each member stored or deflated (Apple's `Compression`, raw deflate), its CRC-32 checked. No third-party code, no `unzip` |
| `RVBibleReader.metadata(of copy: URL)` | A `.rvbible` copy's name, abbreviation and language, and whether it can be read, without reading its verses: for the listing |
| `RVBibleReader.read(_ copy: URL) throws -> RVBible` | The copy's `TranslationData` and its `notes` (what was read as a gap, and why). Errors are `RVBibleError`, each with a sentence |
| `USFMReader` | Built ([translations](../system/translations.md#building-a-data-file)); moves from `TranslationTools` to `BibleSources`, unchanged but for the book names below. `TranslationTools` keeps the recipe and the builder |
| `TranslationImport.read(_ file: URL) throws -> TranslationImport.Draft` | A file you supply, read into a draft: its data, its counts and a proposed `TranslationInfo` for you to confirm |
| `TranslationStore(folder:home:)` | The imported translations and the numbering chosen for each installed Bible, in the app's own folder |
| `TranslationCatalog` | The one place the app and the command-line tool ask: every source in three groups (bundled, ProPresenter, imported) with its state, `load(_ id:)`, the numbering choice, importing and removing |

#### ProPresenter's installed Bibles (SRC-4)

**Where they are.** ProPresenter keeps `.rvbible` files in two folders: `/Library/Application Support/RenewedVision/RVBibles/v2/`, for every user, and `~/Library/Application Support/RenewedVision/RVBibles/v2/`, for this user. On the MacBook the shared folder holds `rst-ru.rvbible` and the user's holds the same file (the same bytes) and `kjv21-en.rvbible`. The catalog lists the `*.rvbible` files of both folders; a file name in both is listed once, from the user's folder.

**Read through a copy (PL-2).** Listing or loading an installed Bible copies its file into `<cacheFolder>/bibles/<UUID>/`, reads the copy and removes the folder when the read ends, as the [theme copy](../system/app.md#the-theme-copy-pl-2) does. The original is opened only to be copied. Its text is never written anywhere else: not into the app's own folder, not into the repo, not into a test. ProPresenter's Bibles are licensed per computer, and the KJ21 can't be passed on.

**The older format, which the app reads.** What copies of both installed files show (2026-12-08; RST counts as in [bible sources](../research/2026-12-07-bible-sources.md#the-rvbible-format)):

- **The archive:** a ZIP with two members, both deflated, neither encrypted: one SQLite file (`Russian Synodal Translation.sqlite3`, 8,540,160 bytes; `21st Century King James Version.sqlite3`, 5,910,528 bytes) and `rvmetadata.xml`. The metadata member has a data descriptor, so its sizes are read from the central directory, not its local header.
- **`rvmetadata.xml`:** the root element `RVBibleMetdata` (spelled so) with `name`, `abbreviation`, `version`, `revision`, `licenseType`, `license`. It has no language.
- **The database:** UTF-8, a rollback journal (not WAL), Core Data's tables: `ZBIBLE` (one row: `ZBIBLE_NAME`, `ZBIBLE_ABBREVIATION`, `ZBIBLE_LANGUAGE`, publisher, copyright, checksum, registration name and number), `ZBOOK` (`ZBOOK_INDEX`, `ZBOOK_NAME`, `ZBOOK_TESTIMENT`, `ZTOBIBLE`), `ZCHAPTER` (`ZCHAPTER_NUMBER`, `ZTOBOOK`), `ZVERSE` (`ZVERSE_NUMBER`, `ZTOCHAPTER`, `ZVERSE_CONTENT`), and Core Data's `Z_PRIMARYKEY` and `Z_METADATA`. The two files have the same columns in different orders, so every column is read by name.

| | RST | KJ21 |
|---|---|---|
| `ZBIBLE_LANGUAGE` | `Russian` | `English` |
| `abbreviation` | `RST` | `KJ21` |
| Books, chapter rows, verse rows | 66, 1,190, 31,166 | 66, 1,190, 31,079 |
| Chapter rows with the same number | Romans 14 twice (verses 1–23 and 24–26) | none |
| Chapter 0 | none | one, in Micah, with one verse 0 that is a bare line break |
| Verses missing inside a chapter | none | 24, one each (Micah 3:10 among them) |
| A verse number twice in a chapter | none | Genesis 2:13 and 1 Kings 4:31; one of the two Genesis rows holds 1:30's text, which Genesis 1 lacks |
| Psalm titles | inside verse 1, between `^^` marks (below) | none in the data |

**How a copy is read** (`RVBibleReader`):

1. The `.sqlite3` member is written into the copy's folder and opened through the system's `SQLite3` module, read-only and immutable (`file:…?immutable=1`), so SQLite writes no journal. The reader checks the tables and columns above that it reads before it reads anything.
2. **Books:** `ZBOOK_INDEX` is the book's number in Protestant order (`Book(number:)`). Both files number 1 to 66 this way, the RST too, although the Synodal prints its books in another order. A file with fewer books (a New Testament) is read; an index outside 1–66 or given twice is an error.
3. **Book names:** `ZBOOK_NAME` as written is the translation's `bookName` (`От Иоанна`, `1. Царств`, `Псалтирь`; `Psalms`, `Song of Songs`). The slides show it (SRC-7), and the names are added to `BookNames` like any loaded translation's, so they can be typed (IN-9).
4. **Chapters:** rows with the same number in one book are one chapter (the RST's Romans 14). Chapter 0 and its verses are skipped and named in the notes.
5. **Verses:** `ZVERSE_NUMBER` is the index; a number that isn't there is a gap (`null`), as in a bundled file. A number given twice in one chapter is read as a gap too, and the notes name it: the reader can't tell which row is right, and a wrong verse on a slide is worse than a missing one that the builder reports.
6. **Psalm titles (verse 0).** No file has a verse-0 row for a title. The RST marks a Psalm's title with `^^…^^` inside its verse 1: in 59 Psalms the title is followed by the verse's text, in 57 the whole verse is the title (a title the Synodal numbers as a verse, Psalm 3:1), and in Psalms 50, 51, 53 and 59 the marks don't pair (one opens in verse 1, one closes in verse 3). **Rule:** a Psalm's verse 1 that starts with a closed `^^…^^` block followed by more text gives the block as verse 0 and the rest as verse 1. That is the bundled Synodal's shape: `Пс 22` shows the title and `Пс 22:1-6` doesn't, and the title lines up with the KJV's verse 0. A whole-verse title stays verse 1, and unpaired marks are removed by the cleaner. Only the title's place changes, never its words (SRC-8).
7. **Text:** every verse and title is cleaned with the file's rule set ([below](#the-cleaner-sets)).

**The translation's info.** The name and abbreviation come from `rvmetadata.xml`, else from the `ZBIBLE` row, else from the file's name. The language comes from `ZBIBLE_LANGUAGE`: `Russian` → `ru`, `Ukrainian` → `uk`, `English` → `en`, anything else as written. The ID is `propresenter:` and the file's name without `.rvbible` (`propresenter:rst-ru`), so it is the same on every launch and on the Mac mini. `shortName` is the abbreviation (`RST`, `KJ21`).

**Its numbering.** The scheme is guessed from the language, `rsc` for `Russian` and `eng` for any other, and you can change it on the Translations sheet; the choice is kept in the store. An installed Bible has no edition corrections. So its verse counts, the verses that exist and every verse's text still come from its own data; only the pairing with another translation follows the scheme's table. Where the edition numbers a chapter differently from its scheme, a verse of the other language can pair with the neighbouring verse or with none (then it is flagged `noCounterpart`, SRC-9); the verses of the translation the list is typed in are never affected. The RST agrees with `rsc` in the six chapters where the bundled Synodal doesn't ([Synodal data](../research/2026-12-07-synodal-data.md#missing-verses-and-numbering)), so it needs none of the corrections the bundled one has. Corrections for another Bible are data that can be added once its chapters have been compared, as they were for the two bundled ones.

**The newer format is not built.** ProPresenter 7.3 and later can install Bibles as a ZIP of USX files ([bible sources](../research/2026-12-07-bible-sources.md#the-rvbible-format)); where it keeps them on a Mac is unverified. A `.rvbible` in that layout is listed as unavailable with its sentence.

##### The cleaner sets

A rule set belongs to one source ([decisions](#decisions)). The RST's rules would damage another text: its rule that turns `'` into `”` would change the 5,468 `'` of the KJ21, which are apostrophes and inner quotes. So:

- **`TextCleaner.proPresenter`**, for every installed Bible: removes the `^^` marks and collapses whitespace (the KJ21 ends each of its 31,079 verses with a line break; the RST has one double space).
- **`TextCleaner.proPresenterRST`**, for a file whose abbreviation is `RST` and whose language is `Russian`: the rules above, plus the RST's ASCII stand-ins as the [Synodal data](../research/2026-12-07-synodal-data.md#file-format-artifacts-and-the-cleaner-rule-for-each) lists them: `--` becomes ` — `, except before `нибудь`, `либо`, `то`, `ка`, `таки` and after `кое`, where it is a hyphen; `` ` `` and `'` become `“` and `”`. The added-word brackets `[…]` stay.
- Any other Bible gets the first set until a copy of it has been compared; its own set is added then.

##### What a file that can't be read gives

`RVBibleError`, one case per cause, each with its sentence. The catalog lists that Bible as unavailable with the sentence, and the rest of the app goes on. Copying a file that can't be read is a system error with the file's name.

| Cause | Sentence |
|---|---|
| not a ZIP, or cut short | `"name.rvbible" isn't a ProPresenter Bible file` |
| the newer layout: `metadata.xml` and a `USX` folder, no `.sqlite3` | `"New Russian Translation" is in ProPresenter's newer Bible format, which the app doesn't read yet` |
| an encrypted member, or a database SQLite can't open | `"New Russian Translation" can't be read: its file is encrypted or damaged` |
| ZIP64, a compression other than stored or deflate, or a member over 256 MB | `"name.rvbible" uses a kind of ZIP file the app doesn't read` |
| a table or column the reader needs is missing | `"Russian Synodal Translation" has a database the app doesn't know: no column ZVERSE_CONTENT` |
| a book index outside 1–66, or one given twice | `"Russian Synodal Translation" orders its books in a way the app doesn't know` |
| no verse at all | `"Russian Synodal Translation" holds no verses` |

#### A file you supply (SRC-5)

**Two formats.**

- **The app's own translation file:** the JSON that `build-translation` writes ([translations](../system/translations.md#the-data-file)), with its own `info`. Its text is taken as it is: it is already ours.
- **An eBible-style USFM archive:** a `.zip`, or a folder, of `*.usfm` files, read by `USFMReader.books(inFolder:)`; a ZIP is unpacked by `ZipArchive` into a folder in the cache first. Each book's name is its `\toc2` (USFM's short name), else its `\h`, else its USFM code, so the reader keeps those two header lines instead of dropping them. The text is cleaned with whitespace only: eBible's Synodal set is that file's, not every eBible file's. The reader knows only the markers of eBible's Synodal and KJV, so a file with another marker (`\q2`, `\s2`, `\x`) or a verse bridge is refused with the reader's own error, naming the file and the line; the table grows when such a file has been seen and checked.

**Importing.** `Import…` reads the file into a draft and shows what it holds (`66 books, 1,189 chapters, 31,102 verses`). You confirm or change, before it is added:

- the **ID**: lowercase letters, digits and `-`, used by no other source (`propresenter:` belongs to installed Bibles);
- the **name** and the **abbreviation** (`shortName`), neither empty;
- the **language** (`ru`, `uk`, `en`, …);
- the **numbering**: `rsc` or `eng`, guessed from the language as for an installed Bible.

A translation file proposes its own `info`, edition corrections included; a USFM archive proposes its file's name as the name and leaves the abbreviation empty.

**Kept once, in the app's own folder.** The draft is converted once into the app's JSON and kept in `~/Library/Application Support/Bible Slides/Translations/` as `<id>.json`, written by `TranslationData.encoded()`, so the original file can move or go. `TranslationStore` follows the [presets store](../system/model.md#the-presets-store-presetstore-th-4): it refuses a folder inside ProPresenter's folders through `OutputLocation.check` before anything is created and on every write, writes atomically, and is given temporary folders in tests. Besides the translations, it keeps `choices.json` (`formatVersion` 1): the numbering chosen for each installed Bible, by ID. An imported translation's numbering lives in its own file, which is written again when you change it. `Remove…` deletes the file. A file in the folder that can't be read is listed as unavailable with its sentence; the app deletes it only when you remove it. Nothing imported is ever committed or bundled; tests import made-up words.

**What a file that can't be imported gives** (`TranslationImportError`, each with its sentence, shown on the sheet): neither JSON nor USFM; a JSON that isn't a translation file (the decoder's reason); a folder or ZIP without `*.usfm` files; the USFM reader's error; an ID already used; the store's refusal.

#### The catalog, the app and the command-line tool

- **`TranslationCatalog`** lists every source in three groups, `bundled`, `proPresenter` and `imported`: its ID, name, abbreviation, language, numbering scheme and whether that can be changed (not for a bundled one), its state (`available`, or `unavailable` with a sentence) and its notes. Listing reads each installed file's metadata through a copy, off the main actor. `load(_ id:)` reads the bundled file, the installed Bible through a copy, or the imported file, with the numbering in use.
- **The app** takes the catalog as its dependency in place of `translations` and `loadTranslation` ([app](../system/app.md#the-model)); tests give one over temporary folders. The pickers list the three groups with available sources only. A remembered ID is kept until the listing ends, and falls back to the default if it isn't listed then. Choosing another numbering for a loaded translation drops it from the planner's memory and replans.
- **The command-line tool:** `--translation`, `--translation2` and `--typed-in` take a bundled ID or a path. A path ending in `.rvbible` is read through a copy in a temporary folder, its numbering guessed from its language; any other path is read as the app's translation file. `--typed-in` names the same ID or path as the translation it means. A file that can't be read ends the run with its sentence (exit 2).

### Numbering (SRC-9, SRC-10, IN-9)

Built: the numbering tables, `VerseMapper` with the edition corrections, the audit ([numbering](../system/numbering.md)), and passages lined up by the typed-in verse, with `numbersDiffer` and empty, flagged sides ([bible](../system/bible.md#passagebuilder)). Still to come:

- **Book names:** a reference can be typed with any loaded translation's book names, or with our own names and short forms. The command-line tool adds every translation it loads ([cli](../system/cli.md#slides-cli-make)); the app does the same with its translations (E06).
- **The list's numbering (IN-9):** the list is typed in one translation's numbering, chosen per list and defaulting to language 1's translation. The core takes it (`Job.Resources.typedIn`) and the command-line tool's `--typed-in` sets it ([cli](../system/cli.md#slides-cli-make)); the app's choice is E06.
- **Warnings (SRC-9):** the command-line tool's report marks each entry whose translations number its verses differently and lists a verse with no counterpart as an issue on its slide ([cli](../system/cli.md#the-report)). The review step shows the same (E06).
- **Showing the references:** the slides already show each translation's own numbers (`Псалом 22:1` / `Psalm 23:1`).

## Decisions

| What | Why |
|---|---|
| Our own parser, built on alias data, instead of a parser library | No Swift library exists, and the alias data is the part that matters |
| Exact matching first; fuzzy matching only suggests | You asked for exact matching in v1, and a wrong book on screen is worse than one more click |
| A number before any `:` is a chapter | `Пс 22` and `Пс 22-23` are whole Psalms in every list we have seen; a one-chapter book is the one exception, because it has no chapter to name |
| The parser reads back every form the reference text writes | A group's name pasted into a list must give the same verses |
| Suggestions come from the names table alone: a prefix, one or two edits, the other keyboard layout | These are the slips of typing a reference in a hurry; anything looser would suggest wrong books |
| Numbering chosen per list, mapped per translation | You type references in whatever translation you have at hand |
| The list's numbering is a translation's, not an abstract scheme | Only a translation's data says which verses exist, so every check and the builder's lists need one |
| Bundle eBible's Synodal as it is, although ProPresenter's edition differs | Its licence and origin are clear, and making it match ProPresenter's would mean editing the text (SRC-8). Changing the edition later replaces one data file: its text, names and numbering corrections |
| Verse counts come from each translation's data | No numbering table matches either Synodal edition everywhere |
| A Psalm title outside the numbered verses is verse 0 | The numbering tables count it that way; folded into verse 1 it would pair three Synodal verses with one KJV verse |
| The USFM reader is tested code in a tool target, not a script; the cleaner is in the core | The bundled text is what the app shows: the spike's script lost six words that only a word count against the source found |
| A cleaner rule set belongs to one source | A rule that is right for eBible's Synodal (a spaced hyphen is a dash) would edit another text. The cleaner itself is in the core because ProPresenter's Bibles (SRC-4) are cleaned when the app reads them |
| The numbers start at the first digit after a letter | It reads `1 Кор 13:4` and `Ин3:16` alike, and leaves trailing text to be reported instead of swallowed into the name |
| An entry that can't be read stays in the list with its outcome | The review step shows every entry; dropping one silently would lose a passage from the service |
| ProPresenter's Bibles and your files are read into a `TranslationData`, not a new `VerseSource` adapter | One adapter serves every source, so nothing after loading changes; a whole translation in memory is already how the bundled ones work |
| Our own ZIP reader and the system's SQLite, in a target of their own (`BibleSources`) | No third-party code and no external tool run on a file from outside; `SlidesCore` stays free of SQLite and decompression |
| An installed Bible is copied, read and the copy removed; its text is never kept | PL-2; ProPresenter's Bibles are licensed per computer, and the KJ21 may not be passed on |
| A Psalm's `^^` title at the start of verse 1 becomes verse 0 | It is the bundled Synodal's shape: the same references show the same title, and it pairs with the KJV's title. Only the title's place changes, not its words |
| A verse number given twice in an installed Bible is a gap, named in the notes | The reader can't tell which row is right; a wrong verse on a slide is worse than a missing one that is reported |
| A cleaner set per installed Bible, and a base set for one not yet compared | The RST's quote rule would change the KJ21's apostrophes; an unknown file gets only the rules that are safe for any text |
| An installed Bible's numbering is guessed from `ZBIBLE_LANGUAGE`, changeable, without corrections | `rvmetadata.xml` has no language; corrections need a comparison chapter by chapter, which is done per edition, as for the bundled two |
| An imported file is converted once into the app's JSON, in the app's own folder | One format to load; the original can move or go; the presets store already shows the pattern, with its refusal of ProPresenter's folders |
| An installed Bible's ID is `propresenter:` and its file name | The same on every launch and on the Mac mini, so a remembered choice survives |
| The KJV's added words carry no mark, and its `¶` is removed | Slides can't show italics; brackets in 20,887 places would clutter the screen; the bundled Synodal shows its added words unmarked too. The paragraph mark is printed in the 1769 text, so removing it stretches SRC-8: it is treated as part of the printed page's layout, like the line breaks. It is one rule of the KJV's cleaner set, and yours to turn off |

## Open questions

- **Which Synodal edition the church wants:** eBible's is bundled; why, and what that means next to ProPresenter's text, is in [translations](../system/translations.md#the-bundled-synodal). The choice is yours: [E01-T06](../tickets/E01-spikes/T06-synodal-edition.md).
- **The KJV's paragraph marks:** `¶` is removed from the bundled KJV, although the 1769 text prints it. Say so if you want it shown.
- **Changing the translation the list is typed in** changes the unit IDs, so manual breaks made before the change don't carry over. Swapping a shown translation keeps them.
- **The New Russian Translation's file** hasn't been seen: whether it is in the older format or the newer USX one, whether it is encrypted, and which artifacts its cleaner set needs are known only once a copy is looked at on the church's Mac. Until then it gets the base set, and if it is in the newer format, reading that format is the next step.
- **Book names of an installed Bible on the slides:** the file's own (`От Иоанна 3:16`, `Псалтирь 22:1`, `1. Царств 3:1`, as ProPresenter shows them, SRC-7), or the church's short forms that the bundled Synodal uses (`Иоанна`, `Псалом`, `1 Царств`). The design takes the file's; say so if the slides should show the short forms.
- **The RST's place names:** about 80 `--` between two capitalized names are hyphens in print (compound place names), but no rule tells them from a dash between two names, so they become dashes. A word list would fix them.
- **A Ukrainian Bible's numbering** is guessed as `eng`, although Ukrainian Bibles mostly number the Psalms like the Synodal. Say so if `Ukrainian` should guess `rsc` too.
- **Which folder wins:** ProPresenter's own choice when the shared and the user's folder hold a Bible of the same name is unverified; the design takes the user's.
- **An `.rvbible` that isn't installed** (a Bible file someone gives you) could be imported through `Import…` too; the design doesn't offer it, because its text would then be kept on disk as the app's JSON.
