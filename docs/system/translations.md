# Translations

Where verse text comes from (SRC-2, SRC-6, SRC-8): the `VerseSource` interface, the bundled data files, the cleaner, and the tool that builds the files. The books and verse locations are in [bible](bible.md); the parts not built yet (KJV, ProPresenter's installed Bibles, your own files, numbering maps) are in the [references design](../designs/references-and-verses.md).

## Verse sources

Everything the app asks of a translation goes through `VerseSource` (`Sources/SlidesCore/Bible/`):

| Member | Answer |
|---|---|
| `translation` | its `TranslationInfo`: `id`, `name`, `shortName`, `language` and `numbering` |
| `bookName(_ book:)` | the translation's own short name (`Притчи`); nil when it lacks the book |
| `verseCounts(in:)` | the last verse number of each chapter, chapter 1 first; empty when it lacks the book |
| `text(at:)` | the verse's text; verse 0 is a chapter's title. nil for a missing book, chapter or verse, a gap, a chapter without a title, or a number out of range (0, negative, 999) |

`Numbering` is a `scheme` (`rsc`) plus the edition's `corrections`, pairs in the numbering tables' notation: `from` the edition's verses, `to` the scheme's, or `null` for no counterpart. Nothing maps through them yet (SRC-10).

There is one adapter: `TranslationData`, a whole translation in memory. It is both the shape of a bundled file and the in-memory source tests build directly. `BundledTranslations.ids` lists the bundled IDs (`["russyn"]`); `BundledTranslations.load(_ id:)` reads one from the core's resource bundle and throws `LoadError.unknownID`, `.missingFile`, or `.noResourceBundle(name:lookedIn:)` when no place holds the bundle. The bundle is found by `ResourceBundle` (internal), in the places SwiftPM's generated `Bundle.module` looks (an override in `PACKAGE_RESOURCE_BUNDLE_PATH`, the main bundle's resources, the framework's, next to a command-line tool) but without its crash, so a tool copied without its bundle can say so. `BookNames.standard` reads the book names from the same bundle; it can't throw, so it still stops the program when the bundle is missing, naming the places it looked: callers load a translation first, which reports the missing bundle. It loads the whole file (30–45 ms for the Synodal in a debug test run); the caller keeps it. Nothing here opens a network connection: the app works offline (SRC-6).

## The data file

One JSON file per translation: `Sources/SlidesCore/Resources/translations/<id>.json`, written by `TranslationData.encoded()`. Keys are sorted, the JSON is pretty-printed, non-ASCII and slashes are written as they are, and the file ends with a newline, so the same data always gives the same bytes. The shape, cut down to one book (`Псалом Асафа.` is Psalm 72's title):

```json
{
  "books" : [
    {
      "chapters" : [
        [ null, "verse 1", "verse 2" ],
        [ "the chapter's title", "verse 1" ]
      ],
      "code" : "PSA",
      "name" : "Псалом"
    }
  ],
  "info" : {
    "id" : "russyn",
    "language" : "ru",
    "name" : "Синодальный перевод",
    "numbering" : {
      "corrections" : [ { "from" : "PRO 13:15-26", "to" : "PRO 13:14-25" } ],
      "scheme" : "rsc"
    },
    "shortName" : "Синод."
  }
}
```

`chapters[c - 1][v]` is chapter c, verse v: the index is the verse number. Index 0 is the chapter's title or `null`; a `null` after it is a gap. Books are in canon order, keyed by their USFM code.

## The cleaner (SRC-8)

`TextCleaner` converts the file-format artifacts of one source's text and nothing else. It is a list of rules applied to every verse and title, then a short list of `Fix`es for slips at single places. A fix's text must occur exactly once in its verse after the rules, or `clean` throws `FixError`, so a changed source can't pass silently. A rule set belongs to one source: a spaced hyphen is a dash in eBible's Synodal, but might not be in another file.

`TextCleaner.ebibleSynodal`, with what each part changed in the bundled Synodal (verses and titles):

| Part | Changes | Count |
|---|---|---|
| `spacedHyphenIsDash` | `свет - день` → `свет — день` | 2,150 dashes in 1,827 verses |
| `hyphenAfterPunctuationIsDash` | `сказал,- и` → `сказал, — и`; the mark (`, ; : . ! ? ”`) stays | 247 dashes in 222 verses |
| `verseFinalHyphenIsDash` | `сказал, -` at the verse's end → `сказал, —` | 85 |
| `collapseWhitespace` | runs of whitespace → one space, none at the ends | 0 (the reader already joins lines with one space) |
| slip fixes | Num 7:2 `се- мейств` → `семейств`; Josh 5:6 and Prov 10:31 a Latin `ë` → `ё`; Ezra 5:6 `своими- Афарсахеями` and 1 Thess 4:6 `Господь- мститель` → a dash | 5 |
| look-alike fixes | a Latin letter typed for the Cyrillic one that looks the same, each replaced by the letter the printed word has: `лицoм` with a Latin `o` in Judg 6:22, 11:11, 13:20; Prov 17:24; Lam 2:19, 3:35; Ezek 1:12, 2:4, 3:9; Zeph 1:7; Mal 3:14, 3:16. Acts 7:33 `cтоишь`, 8:2 `Cтефана`; 1 Cor 4:21 the preposition `с` as a Latin `c`, 6:19 `kоторого`, 11:29 the preposition `В` as a Latin `B`; 2 Cor 3:10 `преимуществeнной`, 9:9 `вo`; Col 2:16 `cубботу`, 2:17 `Eто` (Latin `E` → `Э`), 3:13 `кo`; 1 John 2:16 `всe`, 2:18 `познаeм`, 3:19 `узнаeм` | 25 |

A hyphen with a letter on both sides (`что-нибудь`, `Ецион-Гавер`) and the curly quotes `“…”` are never touched. The rule counts match the [Synodal data](../research/2026-12-07-synodal-data.md#file-format-artifacts-and-the-cleaner-rule-for-each) note; the look-alike letters were found after it, by a scan for any Latin letter. In the source code each fix's Latin letter is written as a `\u{…}` escape with the word in a comment, so it can't be "corrected" by eye. After cleaning, no verse holds a spaced or dangling hyphen, and every letter of every verse and title is Cyrillic (a test over the committed file checks it).

## The bundled Synodal

`russyn.json`: eBible.org's edition of the Russian Synodal, 6,532,140 bytes (1,469,352 gzipped). 66 books, 1,189 chapters, 31,169 numbered verses, 80 chapter titles (verse 0; all in Psalms), no gaps.

| | |
|---|---|
| Source | `https://eBible.org/Scriptures/russyn_usfm.zip` (the USFM files), fetched 2026-12-07 |
| sha256 | `russyn_usfm.zip` 9af20fe73fff9370acc8fd03cc0ffa718e1cf107d83fc401d41dcadc6c4e4a88 |
| Also fetched, not used for the build | `russyn_vpl.zip` e8f12f3f3e5856a859034ac5614a8a67d112c7afa59c2af9f42be46e45d68198; `copyright.htm` 3ffe417bba4e62efe73e4f796f6584f232a35eee025d25c4bacb2da56c8115dc; `details.html` ae44fe72fa982e54f337aea21176870a18d56dbb67c77e150816d3e5634f0b5c |
| Source stamp | "HTML generated with Haiola by eBible.org 30 Oct 2026 from source files dated 12 Dec 2025" |
| Licence | "Synodal Translation of the Holy Bible in Russian / Public Domain" (eBible.org's `copyright.htm`) |
| Credit | The text comes from [eBible.org](https://ebible.org/russyn/), which publishes free Bible texts |
| Book names | the church's short forms (`Иоанна`, `Псалом`, `1 Царств`), from the recipe, not eBible's long titles |
| Numbering | `rsc`, with this edition's corrections: `JOS 24:34-36`, `PRO 4:28-29` and `PRO 13:14` have no counterpart; `PRO 13:15-26` are the scheme's `PRO 13:14-25` |

**It is eBible's edition, not ProPresenter's.** The two differ in about a fifth of the verses ([Synodal data](../research/2026-12-07-synodal-data.md)); the app shows eBible's text as it is. It is bundled because its licence and origin are clear, and making it match ProPresenter's would mean editing the text (SRC-8); changing the edition later replaces this one file. Next to the church's ProPresenter text:

- about 1,600 verses have a few more words (the Septuagint additions, such as `И стало так.` in Genesis 1:6), and no verse shows brackets for added words;
- six chapters number their verses differently: `2 Кор 11:33`, `Песн 1:17` and `Ис 3:26` don't exist here (their text is in the verse before), and Proverbs 13:15–26 sit one number later than in ProPresenter;
- a Psalm's title that stands outside the numbered verses (`Псалом Давида.`) is verse 0, not part of verse 1.

Which edition the church wants is still open: [E01-T06](../tickets/E01-spikes/T06-synodal-edition.md).

## Building a data file

The tool is not part of the app: the library target `TranslationTools` and the command `build-translation`.

- `USFMReader.book(from:file:)` reads one USFM file; `USFMReader.books(inFolder:)` reads every `*.usfm` file in a folder and returns the 66 books in canon order (other books, such as front matter, are skipped by their `\id`). Every word between two verse markers belongs to the earlier verse, whatever paragraph markers lie between, joined with one space; every word between `\c` and the chapter's first `\v` is its title (verse 0). It knows exactly the markers the Synodal files use: `\id \h \toc1 \toc2 \toc3 \mt1` before the first `\c`, then `\c \v \p \m \q1 \d`. Any other marker, a bridge such as `\v 1-2`, a missing `\id`, a verse before any chapter, a chapter number that isn't the one after the chapter before (a book starts at 1; none skipped or repeated), a chapter with no verse, or a book or verse given twice is a `USFMError` naming the file and the line or chapter. A verse marker with no text is a gap (`null`), as a missing one is. Lines may end in LF or CRLF; a byte-order mark at the start is dropped.
- `TranslationRecipe` is one file per translation in the repo (`Translations/<id>.recipe.json`): the `info` that goes into the file, the cleaner's name, the 66 short book names by USFM code, and the `source` (URL, date, licence, archive checksums).
- `TranslationBuilder.build(recipe:usfmFolder:)` reads, cleans every verse and title, and names each book. It fails on a book without a name, an unknown cleaner, or a fix that doesn't apply.

To rebuild the Synodal, from the repo root, with the vetted USFM files (gitignored, never committed; here `local/quarantine/ebible-russyn/usfm`):

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift run build-translation \
  Translations/russyn.recipe.json local/quarantine/ebible-russyn/usfm \
  Sources/SlidesCore/Resources/translations/russyn.json
```

It prints the counts (`russyn: 66 books, 1189 chapters, 31169 verses, 80 titles`) and exits non-zero with the error on failure, writing nothing.

## The checks

Three tests read the USFM folder. They find it through the environment variable `EBIBLE_RUSSYN_USFM`, or else at `local/quarantine/ebible-russyn/usfm` in the main checkout, and are skipped with a reason naming E03-T03 where it is missing:

- the reader keeps every word of every file, in order (571,602 words; a word is a run of letters and digits, found by a tokenizer in the test that doesn't use the reader);
- cleaning changes only punctuation, apart from the 28 fixes that change a word (Num 7:2, Josh 5:6, Prov 10:31 and the 25 look-alikes, each checked), and leaves no spaced or dangling hyphen;
- a rebuild gives the committed file's bytes.

Without the folder, `BundledSynodalTests` still checks the committed file: its info, names, verse counts, titles, and the test verses, whose expected text was copied from the USFM files and cleaned by hand.
