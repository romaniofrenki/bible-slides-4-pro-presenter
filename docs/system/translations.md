# Translations

Where verse text comes from (SRC-2, SRC-6, SRC-8): the `VerseSource` interface, the bundled data files, the cleaner, and the tool that builds the files. The books and verse locations are in [bible](bible.md); how numberings are mapped is in [numbering](numbering.md); ProPresenter's installed Bibles are read in [sources](sources.md); your own files are still to come in the [references design](../designs/references-and-verses.md).

## Verse sources

Everything the app asks of a translation goes through `VerseSource` (`Sources/SlidesCore/Bible/`):

| Member | Answer |
|---|---|
| `translation` | its `TranslationInfo`: `id`, `name`, `shortName`, `language`, `numbering`, and `attribution`, the copyright notice its licence asks to be shown with its text (nil for the bundled, installed and imported translations; a nil isn't written, so the data files' bytes don't change) |
| `bookName(_ book:)` | the translation's own short name (`Притчи`); nil when it lacks the book |
| `verseCounts(in:)` | the last verse number of each chapter, chapter 1 first; empty when it lacks the book |
| `text(at:)` | the verse's text; verse 0 is a chapter's title. nil for a missing book, chapter or verse, a gap, a chapter without a title, or a number out of range (0, negative, 999) |
| `hasVerse(at:)` | whether the translation has the verse, its text in memory or not yet fetched. By default, whether `text(at:)` answers |

`Numbering` is a `scheme` (`rsc`) plus the edition's `corrections`, pairs in the numbering tables' notation: `from` the edition's verses, `to` the scheme's, or `null` for no counterpart. Each side is one string: a reference `BOOK C:V`, a range `BOOK C:V-V` within one chapter, or for targets in several places a comma list of such references (`REV 12:18,REV 13:1`); a range never crosses a chapter's end. `VerseMapper` applies them on both ends of a mapping: [numbering](numbering.md).

A **`FetchingVerseSource`** knows its books, names and verse counts now and fetches its text per job: its own `text(at:)` answers nil, and `withText(of: Set<VerseLocation>) async throws -> any VerseSource` gives a source holding the text of every chapter those locations touch, answering as it does everywhere else. `Job.withText` works out the locations ([planning](planning.md#text-fetched-per-job-jobwithtext)). SlidesCore declares the protocol and fetches nothing itself.

There is one adapter: `TranslationData`, a whole translation in memory. It is both the shape of a bundled file and the in-memory source tests build directly. `BundledTranslations.ids` lists the bundled IDs (`["russyn", "kjv"]`) and `BundledTranslations.names` their names (each the file's own, checked by a test), known without loading a file; `BundledTranslations.load(_ id:)` reads one from the core's resource bundle and throws `LoadError.unknownID`, `.missingFile`, or `.noResourceBundle(name:lookedIn:)` when no place holds the bundle, each with its own sentence (an `ExplainedError`, [planning](planning.md#the-job)). The bundle is found by `ResourceBundle` (internal), in the places SwiftPM's generated `Bundle.module` looks (an override in `PACKAGE_RESOURCE_BUNDLE_PATH`, the main bundle's resources, which in `Bible Slides.app` is `Contents/Resources` ([app](app.md#building-and-launching-the-app)), the framework's, next to a command-line tool) but without its crash, so a tool copied without its bundle can say so. `BookNames.standard` reads the book names from the same bundle; it can't throw, so it still stops the program when the bundle is missing, naming the places it looked: callers load a translation first, which reports the missing bundle. It loads the whole file (25–45 ms for either in a debug test run); the caller keeps it. Nothing here opens a network connection: the app works offline (SRC-6).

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

`TextCleaner.ebibleKJV`, for eBible's KJV, has no fixes:

| Part | Changes | Count |
|---|---|---|
| `removeParagraphMark` | `¶ And God said` → `And God said`: the mark and the spaces after it | 2,970 marks, each at the start of a verse (68 of them inside the words of Jesus) |
| `collapseWhitespace` | the spaces the markup leaves: the source's second space after an opening marker (`\wj  ` 1,876 times, `\add  ` 27, `\+add  ` 4, `\nd  ` 1), the spaces around a footnote, the lines' ends | |

The paragraph mark is printed in the 1769 text, so removing it stretches SRC-8 by decision: it is treated as the printed page's layout, like its line breaks ([references design](../designs/references-and-verses.md#decisions)). Nothing else is touched: the 1769 spellings, `æ` (`Cæsar`, `Judæa`: 96), the `’` of possessives (1,997), the one bracket pair the text prints (`[but]`, 1 John 2:23) and the one dash (`sin—;`, Exodus 32:32) stay as they are. After cleaning, no verse or title holds `¶`, a backslash, a `|`, `strong=`, an asterisk after a letter, a double space, or a space at either end (a test over the committed file checks it).

Three more rules serve ProPresenter's installed Bibles: `removeTitleMarks` (`^^`), `doubleHyphenIsDash` (the RST's `--`, a hyphen where it joins a particle) and `asciiQuotesAreCurly` (the RST's `` ` `` and `'`). Their sets, `TextCleaner.proPresenter` and `.proPresenterRST`, are kept with the reader: [sources](sources.md#the-cleaner-sets).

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

## The bundled KJV

`kjv.json`: eBible.org's `eng-kjv2006`, the standardized King James text of 1769 with the 66 books only, 4,601,072 bytes (1,245,441 gzipped). 66 books, 1,189 chapters, 31,102 numbered verses, 116 chapter titles (verse 0; all in Psalms), no gaps.

| | |
|---|---|
| Source | `https://eBible.org/Scriptures/eng-kjv2006_usfm.zip` (the USFM files), fetched 2026-12-07 |
| sha256 | `eng-kjv2006_usfm.zip` b6faa67117ccaba49df9e7df224a553f11758ae7c5d58f0f7979e2b73ac4480b |
| Also fetched, not used for the build | `eng-kjv2006_vpl.zip` 079e779dde42448b5da4b05bf771b2943499ce8ccf60193eef215d739b1567e0; `copyright.htm` f7d610e51146cc5a1908ae0767f9b1d33a4e6d470b8c6be87f1840a155946e2b; `details.html` 8aa92a240c8e12e471cf303b7c6b9d78ad4ceb33273bdb1b393a5e3ef72789f3 |
| Source stamp | "HTML generated with Haiola by eBible.org 15 Nov 2026 from source files dated 15 Nov 2026" |
| Licence | "Public Domain" (eBible.org's `copyright.htm`, which adds that the Crown's letters patent restrict printing in the UK only) |
| Credit | The text comes from [eBible.org](https://ebible.org/eng-kjv2006/), which publishes free Bible texts |
| Book names | as English Bibles print them in references (`Genesis`, `1 Samuel`, `Psalm`, `Song of Solomon`, `Revelation`), from the recipe, not eBible's long titles |
| Numbering | `eng`, with this edition's corrections: `3JN 1:14` is the scheme's `3JN 1:14-15` (the edition ends 3 John one verse earlier than the table), and `REV 13:1` is the scheme's `REV 12:18,REV 13:1` (Revelation 12 ends one verse earlier too: the table's 12:18, "And I stood upon the sand of the sea", opens the KJV's 13:1) |

What the reader keeps and drops: the words with dictionary numbers, added words (italic in print), the divine name (small capitals in print) and the words of Jesus (red in print) give their words unmarked, so slides show `The LORD is my shepherd`, not brackets or styles. Footnotes, the Hebrew letters over Psalm 119's stanzas and the notes after Paul's letters (`Written to the Romans from Corinthus…`) give nothing. A Psalm's title is verse 0, as in the Synodal.

## Building a data file

The tool is not part of the app: the library target `TranslationTools` and the command `build-translation`. It reads the USFM files with `USFMReader`, which lives in `BibleSources` because importing a file you supply reads them too ([sources](sources.md#a-file-you-supply-translationimport)).

- `USFMReader.book(from:file:)` reads one USFM file's text; `USFMReader.books(inFolder:)` reads every `*.usfm` file in a folder, and `USFMReader.books(from:)` a list of files' texts in memory (`(file, text)`), both the same way: the files in the order of their names, the 66 books returned in canon order (other books, such as front matter, are skipped by their `\id`; a book in two files is an error naming the later one). Each `USFMBook` keeps its header's first non-blank `\toc2` (`shortName`) and `\h` (`header`); its `name` is the first of these, else its code. Every word between two verse markers belongs to the earlier verse, whatever paragraph markers lie between, joined with one space; every word between `\c` and the chapter's first `\v` is its title (verse 0). It knows exactly the markers the Synodal and KJV files use, one table for both (`USFMReader.markers`):

  | Kind | Markers | What it gives |
  |---|---|---|
  | header, before the first `\c` | `\id` (the book's code) `\h \toc1 \toc2 \toc3 \mt1 \mt2` | nothing in the text; `\toc2` and `\h` give the book's names |
  | paragraph | `\p \m \q1 \d \b` | its text, and the lines after it, join the current verse with one space (before `\v 1`: the title); `\b` has no text |
  | heading | `\s1` | nothing, nor the lines after it up to the next paragraph, verse or chapter; the verse before it goes on after it |
  | character style | `\w \+w \add \+add \nd \+nd \wj \tl`, each also closed with `*` | its text as the source spaces it, nothing added at the marker; the one space after an opening marker is the marker's, and the attributes after `\|` (`strong="H3068"`) are dropped. Styles nest: a closing marker must close the innermost open style (`USFMError.styleNotOpen`), and every style must close before the next verse, paragraph, heading or chapter, the file's end, or the end of the note it opened in (`.unclosedStyle`) |
  | footnote | `\f` … `\f*`, with `\fr \ft` inside | nothing; it must end on the line it starts on (`USFMError.unclosedNote`) |

  Spaces inside a line stay as the source has them (the cleaner collapses them). Any other marker, a known one where it can't stand (a header marker after `\c`, a note part outside a note, a paragraph or verse inside a note), a bridge such as `\v 1-2`, a chapter number above 200 or a verse number above 300 (`numberOutOfRange`: no real book has one, and a hostile file can't make the reader build a huge chapter), a missing `\id`, a verse before any chapter, a chapter number that isn't the one after the chapter before (a book starts at 1; none skipped or repeated), a chapter with no verse, or a book or verse given twice is a `USFMError` naming the file and the line or chapter; each says itself in one sentence (`"gen.usfm", line 4: the marker \x isn't one the app reads here`). A verse marker with no text is a gap (`null`), as a missing one is. Lines may end in LF or CRLF; a byte-order mark at the start is dropped.
- `TranslationRecipe` is one file per translation in the repo (`Translations/<id>.recipe.json`): the `info` that goes into the file, the cleaner's name, the 66 short book names by USFM code, and the `source` (URL, date, licence, archive checksums).
- `TranslationBuilder.build(recipe:usfmFolder:)` reads, cleans every verse and title, and names each book. It fails on a book without a name, an unknown cleaner, or a fix that doesn't apply.

To rebuild the Synodal, from the repo root, with the vetted USFM files (gitignored, never committed; here `local/quarantine/ebible-russyn/usfm`):

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift run build-translation \
  Translations/russyn.recipe.json local/quarantine/ebible-russyn/usfm \
  Sources/SlidesCore/Resources/translations/russyn.json
```

It prints the counts (`russyn: 66 books, 1189 chapters, 31169 verses, 80 titles`) and exits non-zero with the error on failure, writing nothing.

The KJV the same way, with its recipe and its folder (here `local/quarantine/ebible-kjv/usfm`): it prints `kjv: 66 books, 1189 chapters, 31102 verses, 116 titles`.

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift run build-translation \
  Translations/kjv.recipe.json local/quarantine/ebible-kjv/usfm \
  Sources/SlidesCore/Resources/translations/kjv.json
```

## The checks

Three tests read the USFM folder. They find it through the environment variable `EBIBLE_RUSSYN_USFM`, or else at `local/quarantine/ebible-russyn/usfm` in the main checkout, and are skipped with a reason naming E03-T03 where it is missing:

- the reader keeps every word of every file, in order (571,602 words; a word is a run of letters and digits, found by a tokenizer in the test that doesn't use the reader);
- cleaning changes only punctuation, apart from the 28 fixes that change a word (Num 7:2, Josh 5:6, Prov 10:31 and the 25 look-alikes, each checked), and leaves no spaced or dangling hyphen;
- a rebuild gives the committed file's bytes.

Without the folder, `BundledSynodalTests` still checks the committed file: its info, names, verse counts, titles, and the test verses, whose expected text was copied from the USFM files and cleaned by hand.

The KJV's checks are the same kind, through `EBIBLE_KJV_USFM` or `local/quarantine/ebible-kjv/usfm`, skipped with a reason naming E05-T01:

- the reader keeps every word of every file, in order (793,249 words in 31,102 verses). The test's own tokenizer drops the header, the headings, the footnotes and the attributes, and removes the character styles without a space: the source writes some printed words as two tagged ones (`therein` is `\w there|…\w*\w in|…\w*`) and three as a tagged part and a letter (`\w tha|…\w*t` in Galatians 6:8; also `tears` in Luke 7:44, `against` in Ephesians 6:12), and the reader gives the printed word;
- cleaning changes nothing but `¶` and whitespace, and leaves no `¶` and no double space;
- the whole build gives 1,189 chapters, 31,102 verses and 116 titles, with no gaps; a rebuild gives the committed file's bytes;
- with the vetted versification tables too (`NIDA_VERSIFICATION` or `local/quarantine/nida-versification`), every chapter's verses, after the recipe's corrections, are exactly the `eng` table's (`maxVerses`), for all 66 books.

Without the folder, `BundledKJVTests` checks the committed file: its info, all 66 names, verse counts, Psalm 23's title as verse 0, the test verses (typed from the USFM files with the markup removed by hand), and that no verse or title holds a paragraph mark or any markup left over.
