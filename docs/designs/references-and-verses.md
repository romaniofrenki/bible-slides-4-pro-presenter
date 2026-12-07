# References and verses

This design turns the pasted list into passages of verse text in one or two translations. The facts behind it are in [bible sources](../research/2026-12-07-bible-sources.md).

Covers: IN-1, IN-2, IN-3, IN-4, IN-5, IN-9, SRC-1, SRC-3, SRC-4, SRC-5, SRC-6, SRC-7, SRC-8, SRC-9, SRC-10.

## Design

### Model and interfaces

Everything here lives in `SlidesCore/Bible` and is plain values ([modules](app.md#modules)). Three steps turn the pasted list into text: the parser reads each line, the review step shows how it was read, and the passage builder fetches the verses.

**The model:**

- **`Book`:** one of the 66 books, identified by its number (1–66, Protestant order) and its standard three-letter code (`GEN` … `REV`). Display names are never part of it: they belong to a translation.
- **`VerseLocation`:** a book, a chapter and a verse, in one translation's numbering.
- **`Reference`:** what one line asks for: a book and one or more verse spans. A span runs from a start to an end and may cross chapters; a start or end without a verse means the chapter's first or last verse, which only a translation can fill in (whole chapters, IN-3).
- **`ParsedLine`:** one line of the list as read: its raw text and the outcome. The outcome is a `Reference`, or one of: book not found, book ambiguous (with the candidates), or not a reference (with the place the reading stopped). A line is never dropped.
- **`TranslationInfo`:** a translation's ID, name, short name, language and numbering.
- **`Passage`:** a reference fetched from one or two translations: the translations in order, and the `VerseUnit`s. `passage.referenceText(for: units, translation:)` gives the reference of any run of its units in that translation's book name and numbers (`Притчи 9:1-2`); the group name, the slide labels and the reference boxes all come from it (SRC-7).
- **`VerseUnit`:** one row of a passage: an ID that is stable within the passage, and for each translation the verses that belong to the row (0, 1 or 2, since numbering can differ), each with its location and text.

**The interfaces:**

| Interface | What it does |
|---|---|
| `BookNames.match(_ text:)` | Finds the book for a name or short form in any supported language: one book, several candidates, or none. All normalizing (case, `ё`, dots, ordinals, spaces) happens inside. Later it also suggests near matches (IN-5) |
| `ReferenceParser.parse(_ list:)` | The pasted text in, one `ParsedLine` per reference out, in order |
| `VerseSource` (protocol) | One translation's data: its `TranslationInfo`, the name it gives a book, the verse count of each chapter of a book, and the text of one verse. Adapters: the bundled translations, an in-memory one for tests; later ProPresenter's installed Bibles (SRC-4) and a file you supply (SRC-5) |
| `PassageBuilder.passage(for: Reference, from: [VerseSource])` | Checks the reference against the first translation's chapters and verses, fetches the text, and lines the verses up into units. Errors are typed and say what doesn't exist (`no chapter 32 in Притчи`). With two translations it also maps the numbering ([below](#numbering-src-9-src-10-in-9)) |
| `USFMReader`, `TextCleaner` | Read a folder of USFM files into a translation's data, and convert a source's file-format artifacts. They build the bundled data, and later read a translation you supply (SRC-5) |

Verse counts and the existence of a verse always come from the translation's own data, never from a numbering table: the two Synodal editions we have compared differ from each other and from the published table in six chapters ([Synodal data](../research/2026-12-07-synodal-data.md#missing-verses-and-numbering)).

### Parsing (IN-1 to IN-5)

1. **Normalize the text:** Unicode NFC, all dashes to `-`, `ё`→`е` for matching, stress marks removed, `1-е`→`1`.
2. **Split the list** into lines, then into parts on `;`.
3. **Parse each part** as `BOOK CH[:V[-[CH:]V]][,V…]`. The first version accepts only `BOOK CH:V` and `BOOK CH:V-V` (IN-2); the other forms come with IN-3.
4. **Look up the book** in our own table of names: Russian, Ukrainian and English, full names and short forms, without dots. The table is a data file in the repo, built once from openbibleinfo's MIT-licensed data for the 66 books and then ours to edit. A match must be exact (IN-4). Short forms that could mean two books (`Ин`/`Иона`, `Флп`/`Флм`, `Иак`/`Иуд`) are resolved by a fixed table. Any line that's still unclear comes out `ambiguous`.
5. **Check the numbers** against the chapter and verse counts of the translation for language 1. This is the passage builder's job, so a line can be read correctly and still fail here.
6. **Fuzzy matching (IN-5)** is a later step. It only suggests books in the review step and never picks one on its own.

### Verse text (SRC-1 to SRC-8)

- **`VerseSource` protocol:** `verses(book, chapter, range) -> [VerseText]`, plus each translation's book names (SRC-7).
- **First backend:** bundled public-domain translations, one JSON file per translation in the core's resources ([0003](../decisions/0003-bundled-public-domain-translations.md)). A file holds the translation's info, its own book names, and every verse by book, chapter and verse; it is small enough to load whole (about 6 MB).
  - Russian Synodal comes first (SRC-2), from eBible.org's `russyn` USFM files. eBible.org is a long-running site of free Bible texts with clear copyright pages.
  - KJV as the English translation (SRC-3), from eBible.org's `eng-kjv2006`.
  - **The bundled Synodal is eBible's edition, not ProPresenter's.** The two differ in about a fifth of the verses: eBible's keeps the Septuagint additions and marks no added words; ProPresenter's drops the additions and puts added words in brackets ([Synodal data](../research/2026-12-07-synodal-data.md)). The app shows eBible's text as it is. ProPresenter's own text is available through SRC-4.
  - **Building the data:** a command-line tool in the repo reads the checked USFM files with `USFMReader`, applies the cleaner, adds the book names, and writes the JSON file, which is committed. A Psalm's superscription that the source keeps on its own line goes in front of verse 1, where ProPresenter and eBible's own plain-text edition have it.
  - **Book names (SRC-7):** each translation's file carries its own short names (`Притчи`, `Proverbs`), from a names table per translation in the repo. eBible's own book titles are long (`Евангелие от Иоанна`) and are not used.
- **Text as written (SRC-8):** no editorial changes. Words, brackets, Psalm headings and quotes stay as the translation has them. The cleaner only converts file-format artifacts that aren't part of the printed text: ASCII stand-ins such as `--` for a dash, markup such as `^^`, and stray whitespace. Each source has its own set of rules, listed with counts in the [Synodal data](../research/2026-12-07-synodal-data.md#file-format-artifacts-and-the-cleaner-rule-for-each) note. For eBible's Synodal they are: a spaced hyphen that stands for a dash, a hyphen straight after a comma or semicolon that stands for a dash (the comma or semicolon stays), and a Latin `ë` typed for `ё`. Its curly quotes and word hyphens stay.
- **Later backends:**
  - ProPresenter's installed Bibles (SRC-4): copies of the older ZIP + SQLite format; the newer USX format comes after that.
  - A file you supply (SRC-5).

### Numbering (SRC-9, SRC-10, IN-9)

Translations number verses differently (Synodal Psalm 22 is KJV Psalm 23), and the church uses several translations even within one language.

- **Book names:** the table of book names covers every supported language, so a reference can be typed with any translation's book names.
- **The list's numbering (IN-9):** chosen per list, defaulting to language 1's translation. Every translation declares its versification system (for example `rsc` for Synodal, `eng` for KJV).
- **Mapping (SRC-10):** each reference is mapped from the list's numbering to each chosen translation's numbering through the versification tables (CC BY-SA 4.0). One verse may then pair with two verses or with none, which `VerseUnit` already allows.
- **Showing the references:** the slides show each translation's own numbers (`Псалом 22:1` / `Psalm 23:1`).
- **Warnings (SRC-9):** a verse with no counterpart in the other translation is flagged in the review step.

## Decisions

| What | Why |
|---|---|
| Our own parser, built on alias data, instead of a parser library | No Swift library exists, and the alias data is the part that matters |
| Exact matching first; fuzzy matching only suggests | You asked for exact matching in v1, and a wrong book on screen is worse than one more click |
| Numbering chosen per list, mapped per translation | You type references in whatever translation you have at hand |
| Bundle eBible's Synodal as it is, although ProPresenter's edition differs | Its licence and origin are clear, and making it match ProPresenter's would mean editing the text (SRC-8). Which edition the church wants is a question for you ([E01-T06](../tickets/E01-spikes/T06-synodal-edition.md)); the data is one file, so changing the edition changes no code |
| Verse counts come from each translation's data | No numbering table matches either Synodal edition everywhere |
| The USFM reader and the cleaner are part of the core, not a script | The same code builds the bundled data now and reads a translation you supply later (SRC-5) |
| A passage formats its own reference text | The group name, the labels and the reference boxes must agree, in each translation's names and numbers |
| A line that can't be read stays in the list with its outcome | The review step shows every line; dropping one silently would lose a passage from the service |

## Open questions

- **The KJV's added words and paragraph marks:** the printed KJV sets added words in italics and starts paragraphs with `¶`. Slides can't show italics yet, so the choice is between brackets, as eBible's plain-text edition has them (20,887 places), and no mark. Decided when the KJV is bundled (SRC-3).
