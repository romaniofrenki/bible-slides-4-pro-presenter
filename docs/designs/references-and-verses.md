# References and verses

This design turns the pasted list into passages of verse text in one or two translations. The facts behind it are in [bible sources](../research/2026-12-07-bible-sources.md) and [Synodal data](../research/2026-12-07-synodal-data.md).

Covers: IN-1, IN-2, IN-3, IN-4, IN-5, IN-9, SRC-1, SRC-3, SRC-4, SRC-5, SRC-6, SRC-7, SRC-8, SRC-9, SRC-10.

## Design

### Model and interfaces

Everything here lives in `SlidesCore/Bible` and is plain values ([modules](app.md#modules)). Three steps turn the pasted list into text: the parser reads each line, the review step shows how it was read, and the passage builder fetches the verses.

**The model:**

- **`Book`:** one of the 66 books, identified by its number (1–66, Protestant order) and its standard three-letter code (`GEN` … `REV`). It knows whether it has only one chapter (`Иуд 3` is then verse 3). Display names are never part of it: they belong to a translation.
- **`VerseLocation`:** a book, a chapter and a verse, in one translation's numbering. Verse 0 is a Psalm's title, where the translation keeps the title outside the numbered verses; the numbering tables use the same convention.
- **`Reference`:** what one entry of the list asks for: a book and one or more verse spans. A span runs from a start to an end and may cross chapters. A start or end without a verse means the start or the end of the chapter, which only a translation can fill in (whole chapters, IN-3). The start of a chapter is its title where it has one, so `Пс 22` shows the title and `Пс 22:1-6` doesn't.
- **`ParsedEntry`:** one entry of the list as read: its raw text, the line it came from, and the outcome. The outcome is a `Reference`, or one of: book not found, book ambiguous (with the candidates), or not a reference (with the place the reading stopped). An entry is never dropped.
- **`TranslationInfo`:** a translation's ID, name, short name, language and numbering. The numbering is a scheme such as `rsc` or `eng`, plus that edition's own corrections to it: a list of pairs in the numbering tables' notation, from the edition's verses to the scheme's verses, or to none (`PRO 13:15-26` → `PRO 13:14-25`; `JOS 24:34-36` → none).
- **`Passage`:** a reference fetched from one or two translations: the translations in order, and the `VerseUnit`s.
- **`VerseUnit`:** one row of a passage. It holds, for each translation, the verses that belong to the row, each with its location and text: usually one, but none or several where the numbering differs. Its ID is the location of its first verse in the first translation that has one, so it stays the same when the mode, the theme or the other translation changes.

**The interfaces:**

| Interface | What it does |
|---|---|
| `BookNames.match(_ text:)` | Finds the book for a name or short form: one book, several candidates, or none. All normalizing happens inside: case, `ё`→`е`, stress marks, dots, ordinals (`1-е`→`1`), optional spaces. The table holds our own names (RU, UK, EN) and takes in the book names of every loaded translation, so a translation's exact names can always be typed (IN-9). Later it also suggests near matches (IN-5) |
| `ReferenceParser.parse(_ list:)` | The pasted text in, one `ParsedEntry` per reference out, in order |
| `VerseSource` (protocol) | One translation's data: `translation` (its `TranslationInfo`); `bookName(_:)`, nil when it lacks the book; `verseCounts(in:)`, the last verse number of each chapter, empty when it lacks the book; `text(at:)`, nil when the verse doesn't exist (a gap inside a chapter is possible). Adapters: the bundled translations, an in-memory one for tests; later ProPresenter's installed Bibles (SRC-4) and a file you supply (SRC-5) |
| `PassageBuilder.passage(for: Reference, typedIn: VerseSource, from: [VerseSource])` | Reads the reference in the numbering of the translation it was typed in, checks that its chapters and verses exist there, fetches the text from each translation, and lines the verses up into units. Errors are typed and say what doesn't exist (`no chapter 32 in Притчи`); a range that ends past the chapter's last verse is an error too, never cut short. In the first version `typedIn` is the one translation; with two it also maps the numbering ([below](#numbering-src-9-src-10-in-9)) |
| `TextCleaner` | Applies a named set of rules to a verse's text. A set belongs to one source: the tool that builds the bundled data uses the set for that source, and the later readers of ProPresenter's Bibles and of your own files bring theirs |
| `passage.referenceText(for: units, in: translation)` | The reference of any run of the passage's units, in that translation's book name and its own numbers. The group name, the slide labels and the reference boxes all come from it (SRC-7) |

**The reference text**, for a run of units in one translation:

| Run | Text |
|---|---|
| one verse | `Притчи 9:1` |
| verses in a row | `Притчи 9:1-6` |
| with a verse skipped | `Иоанна 3:16,18` |
| across a chapter end | `Матфея 5:48-6:4` |
| a whole chapter | its verses: `Псалом 22:1-6` |
| a run that starts with a Psalm title | the same; verse 0 is never shown as a number |
| a Psalm title alone | `Псалом 22` |
| the translation has no verse in the run | empty; the reference box stays empty |

**Rules that hold everywhere:**

- Verse counts and the existence of a verse always come from a translation's own data, never from a numbering table. The two Synodal editions we compared differ from each other and from the published table in six chapters ([Synodal data](../research/2026-12-07-synodal-data.md#missing-verses-and-numbering)).
- A list is always typed in the numbering of one translation (default: language 1's). So every check, and the builder's lists of chapters and verses (IN-10), read that translation's data.

### Parsing (IN-1 to IN-5)

1. **Split the list** into lines, then each line into entries on `;`. Empty lines and empty entries are skipped; every other entry gives one `ParsedEntry`.
2. **Normalize the dashes:** every kind of dash becomes `-`. Everything else about spelling is `BookNames`' job.
3. **Split an entry into name and numbers.** The numbers start at the first digit that comes after a letter; the book name is everything before it. So `1 Кор 13:4-7` has the name `1 Кор`, `2-е Коринфянам 1:3` the name `2-е Коринфянам`, and `Ин3:16` the name `Ин`. An entry with no such digit has no numbers.
4. **Read the numbers** as `CH[:V[-[CH:]V]][,V…]`. The first version accepts only `CH:V` and `CH:V-V` (IN-2); the other forms come with IN-3. A form it doesn't read is "not a reference", and so is anything left after the numbers (`Ин 3:16 (чтение)`): nothing is ignored silently, and the outcome says where the reading stopped.
5. **Look up the book** with `BookNames`. A match must be exact (IN-4). Short forms that could mean two books (`Ин`/`Иона`, `Флп`/`Флм`, `Иак`/`Иуд`) are resolved by a fixed table of the usual meaning; any name that's still unclear comes out ambiguous, with its candidates.
6. **An entry without a book name** (`Ин 3:16; 4:1`) takes the book of the entry before it on the same line. If there is none, it is "not a reference".
7. **Fuzzy matching (IN-5)** is a later step. It only suggests books in the review step and never picks one on its own.

Whether the chapters and verses exist is not the parser's question. The passage builder checks that against the translation, so an entry can be read correctly and still fail there.

**The table of names** is a data file in the repo: Russian, Ukrainian and English full names and short forms for the 66 books. It is built once from openbibleinfo's MIT-licensed data and is then ours to edit.

### Verse text (SRC-1 to SRC-8)

- **Bundled translations:** public-domain translations, one JSON file per translation in the core's resources ([0003](../decisions/0003-bundled-public-domain-translations.md)). A file holds the translation's info with its numbering, its own book names, and every verse by book, chapter and verse number, with gaps and Psalm titles (verse 0) where the translation has them. It is small enough to load whole (about 6 MB).
  - Russian Synodal comes first (SRC-2), from eBible.org's `russyn` USFM files. eBible.org is a long-running site of free Bible texts with clear copyright pages.
  - KJV as the English translation (SRC-3), from eBible.org's `eng-kjv2006`.
- **The bundled Synodal is eBible's edition, not ProPresenter's.** The two differ in about a fifth of the verses: eBible's keeps the Septuagint additions and marks no added words; ProPresenter's drops the additions and puts added words in brackets. The app shows eBible's text as it is. What this means next to the church's ProPresenter text:
  - about 1,600 verses have a few more words (`И стало так.` in Genesis 1:6), and no verse shows brackets;
  - six chapters number their verses differently: `2 Кор 11:33`, `Песн 1:17` and `Ис 3:26` don't exist here (their text is in the verse before), and Proverbs 13:15–26 sit one number later than in ProPresenter;
  - a Psalm's title that stands outside the numbered verses (`Псалом Давида.`) is shown with the whole Psalm (`Пс 22`), not with `Пс 22:1-6`; ProPresenter shows it inside verse 1;
  - ProPresenter's own text is one choice away once its installed Bibles can be read (SRC-4).
- **Building the data:** a tool target in the package, `TranslationTools` with the command `build-translation`, turns a folder of checked USFM files into the JSON file, which is committed. It is not part of the app.
  - `USFMReader.read(folder:)` gives books, chapters and verses with their text. Every word between two verse markers belongs to the earlier verse, whatever paragraph markers lie between; every word between a chapter marker and its first verse is the chapter's title (verse 0). It reads the markers the Synodal files use and stops with an error that names any other marker, so a new source is taken in on purpose, marker by marker (the KJV's word, note and heading markers come with SRC-3).
  - The build runs the verses through the cleaner set for that source and no other.
  - Two checks guard the text. The reader's output holds the same words in the same order as the USFM files, where a word is a run of letters and digits. And the cleaned text differs from the reader's output only in punctuation, apart from the listed single-place corrections.
  - The checked source files stay outside the repo (they are a download). The system doc records where they came from and their checksums. A test rebuilds the file from them and expects the committed bytes; it skips with a reason when the download isn't on the machine.
- **Book names (SRC-7):** each translation's file carries its own short names (`Притчи`, `Proverbs`), from a names table per translation kept with the tool. eBible's own book titles are long (`Евангелие от Иоанна`) and are not used.
- **Text as written (SRC-8):** no editorial changes. Words, brackets, Psalm titles and quotes stay as the translation has them. A cleaner set only converts file-format artifacts that aren't part of the printed text. For eBible's Synodal ([counts](../research/2026-12-07-synodal-data.md#file-format-artifacts-and-the-cleaner-rule-for-each)):
  - a spaced hyphen that stands for a dash becomes a dash;
  - a hyphen straight after a comma or semicolon that stands for a dash becomes a dash, and the comma or semicolon stays;
  - slips of the file at single places (a Latin `ë` typed for `ё`, a word broken by a typesetting hyphen) are corrected from a short list keyed by verse.

  Its curly quotes and word hyphens stay.
- **Later sources:**
  - ProPresenter's installed Bibles (SRC-4): copies of the older ZIP + SQLite format; the newer USX format comes after that.
  - A file you supply (SRC-5).

### Numbering (SRC-9, SRC-10, IN-9)

Translations number verses differently (Synodal Psalm 22 is KJV Psalm 23), and the church uses several translations even within one language.

- **Book names:** a reference can be typed with any loaded translation's book names, or with our own names and short forms.
- **The list's numbering (IN-9):** the list is typed in one translation's numbering, chosen per list and defaulting to language 1's translation.
- **Each translation declares its numbering:** a scheme (for example `rsc` for Synodal, `eng` for KJV) plus its edition's corrections, where the edition differs from the scheme's table. The bundled Synodal needs them for Joshua 24:34–36, Proverbs 4:28–29 and Proverbs 13:14–26. They travel in the translation's data file.
- **Mapping (SRC-10):** each reference is mapped from the list's numbering to each chosen translation's numbering through the versification tables (CC BY-SA 4.0). One verse may then pair with several verses or with none, which `VerseUnit` allows. A Psalm title is verse 0 on both sides of the tables, so Synodal Psalm 50:1–2 pair with the KJV's title of Psalm 51, and 50:3 with 51:1.
- **Showing the references:** the slides show each translation's own numbers (`Псалом 22:1` / `Psalm 23:1`).
- **Warnings (SRC-9):** a verse with no counterpart in the other translation is flagged in the review step.

## Decisions

| What | Why |
|---|---|
| Our own parser, built on alias data, instead of a parser library | No Swift library exists, and the alias data is the part that matters |
| Exact matching first; fuzzy matching only suggests | You asked for exact matching in v1, and a wrong book on screen is worse than one more click |
| Numbering chosen per list, mapped per translation | You type references in whatever translation you have at hand |
| The list's numbering is a translation's, not an abstract scheme | Only a translation's data says which verses exist, so every check and the builder's lists need one |
| Bundle eBible's Synodal as it is, although ProPresenter's edition differs | Its licence and origin are clear, and making it match ProPresenter's would mean editing the text (SRC-8). Changing the edition later replaces one data file: its text, names and numbering corrections |
| Verse counts come from each translation's data | No numbering table matches either Synodal edition everywhere |
| A Psalm title outside the numbered verses is verse 0 | The numbering tables count it that way; folded into verse 1 it would pair three Synodal verses with one KJV verse |
| A unit's ID is its first verse's location | Manual breaks are stored by unit; an index would point at another verse as soon as the other translation changes the rows |
| The USFM reader is tested code in a tool target, not a script; the cleaner is in the core | The bundled text is what the app shows: the spike's script lost six words that only a word count against the source found |
| A cleaner rule set belongs to one source | A rule that is right for eBible's Synodal (a spaced hyphen is a dash) would edit another text. The cleaner itself is in the core because ProPresenter's Bibles (SRC-4) are cleaned when the app reads them |
| A whole-chapter reference shows the Psalm's title; a reference that names verses doesn't | The title belongs to the Psalm, not to verse 1; pairing it with verse 1 breaks the pairing with the KJV |
| The numbers start at the first digit after a letter | It reads `1 Кор 13:4` and `Ин3:16` alike, and leaves trailing text to be reported instead of swallowed into the name |
| A passage formats its own reference text | The group name, the labels and the reference boxes must agree, in each translation's names and numbers |
| An entry that can't be read stays in the list with its outcome | The review step shows every entry; dropping one silently would lose a passage from the service |

## Open questions

- **Which Synodal edition the church wants:** eBible's is bundled for the reasons above, with the effects listed under [Verse text](#verse-text-src-1-to-src-8). The choice is yours: [E01-T06](../tickets/E01-spikes/T06-synodal-edition.md).
- **The KJV's added words and paragraph marks:** the printed KJV sets added words in italics and starts paragraphs with `¶`. Slides can't show italics yet, so the choice is between brackets, as eBible's plain-text edition has them (20,887 places), and no mark. Decided when the KJV is bundled (SRC-3).
- **Swapping language 1 for a translation with another numbering** changes the unit IDs, so manual breaks made before the swap don't carry over. Accepted for now; decided with SPL-4 if it matters.
