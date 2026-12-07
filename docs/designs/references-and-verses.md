# References and verses

This design turns the pasted list into passages of verse text in one or two translations. The facts behind it are in [bible sources](../research/2026-12-07-bible-sources.md) and [Synodal data](../research/2026-12-07-synodal-data.md).

Covers: IN-3, IN-4, IN-5, IN-9, SRC-1, SRC-3, SRC-4, SRC-5, SRC-6, SRC-8, SRC-9, SRC-10.

## Design

### Model and interfaces

Everything here lives in `SlidesCore/Bible` and is plain values ([modules](app.md#modules)). Three steps turn the pasted list into text: the parser reads each line, the review step shows how it was read, and the passage builder fetches the verses.

**The model:**

- **`Book`** and **`VerseLocation`** are built: [bible](../system/bible.md#books). A one-chapter book reads `Иуд 3` as verse 3.
- **`Reference`** and **`ParsedEntry`** are built: [bible](../system/bible.md#references). A start or end of a span without a verse means the start or the end of the chapter, which only a translation can fill in (whole chapters, IN-3). The start of a chapter is its title where it has one, so `Пс 22` shows the title and `Пс 22:1-6` doesn't.
- **`TranslationInfo`** and its `Numbering` are built: [translations](../system/translations.md#verse-sources).
- **`Passage`** and **`VerseUnit`** are built: [bible](../system/bible.md#passages). A unit already holds none or several verses per translation, which the numbering mapping needs ([below](#numbering-src-9-src-10-in-9)).

**The interfaces:**

| Interface | What it does |
|---|---|
| `BookNames.match(_ text:)` | Built: [bible](../system/bible.md#booknames). A loaded translation's book names are added to it, so they can always be typed (IN-9). Later it also suggests near matches (IN-5) |
| `ReferenceParser.parse(_ list:)` | Built for IN-1 and IN-2: [bible](../system/bible.md#referenceparser). IN-3 adds the other number forms |
| `VerseSource` (protocol) | Built, with the bundled translations and an in-memory source for tests: [translations](../system/translations.md#verse-sources). Later adapters: ProPresenter's installed Bibles (SRC-4) and a file you supply (SRC-5) |
| `PassageBuilder.passage(for: Reference, typedIn: VerseSource, from: [VerseSource])` | Built for translations with equal numbering: [bible](../system/bible.md#passagebuilder). Sources whose numbering differs are refused today (`numberingDiffers`); SRC-10 replaces that branch with the mapping ([below](#numbering-src-9-src-10-in-9)) |
| `TextCleaner` | Built, with the rule set for eBible's Synodal: [translations](../system/translations.md#the-cleaner-src-8). The later readers of ProPresenter's Bibles and of your own files bring their own sets |
| `passage.referenceText(forUnits:translation:)` | Built: [bible](../system/bible.md#the-reference-text) |

**Rules that hold everywhere:**

- Verse counts and the existence of a verse always come from a translation's own data, never from a numbering table. The two Synodal editions we compared differ from each other and from the published table in six chapters ([Synodal data](../research/2026-12-07-synodal-data.md#missing-verses-and-numbering)).
- A list is always typed in the numbering of one translation (default: language 1's). So every check, and the builder's lists of chapters and verses (IN-10), read that translation's data.

### Parsing (IN-3, IN-5)

The parser is built for IN-1 and IN-2: [bible](../system/bible.md#referenceparser). It splits the list, evens out the dashes, splits the name from the numbers, looks up the book and takes a missing book from the entry before it. What is left:

1. **The other number forms (IN-3):** read the numbers as `CH[:V[-[CH:]V]][,V…]` or `CH-CH` in full: whole chapters (`3`), chapter ranges (`3-4`), cross-chapter ranges (`3:16-4:2`) and verse lists (`3:16,18`). The parser already recognizes these forms and reports them as not read yet (`unsupportedForm`); IN-3 turns them into spans, with no model change. A one-chapter book reads `Иуд 3` as verse 3.
2. **Fuzzy matching (IN-5)** is a later step. It only suggests books in the review step and never picks one on its own. Bullets and quotes around a name, and a comma-separated list of references on one line, belong here too: today they come out as an unknown book or as trailing text. List markers (`1.`, `2)`) are already read: [bible](../system/bible.md#referenceparser).

Whether the chapters and verses exist is not the parser's question. The passage builder checks that against the translation, so an entry can be read correctly and still fail there.

### Verse text (SRC-1 to SRC-8)

The bundled Synodal is built: its data file, the cleaner and the tool that builds it ([translations](../system/translations.md)). Still to come:

- **KJV** as the English translation (SRC-3), from eBible.org's `eng-kjv2006`, in the same file format and through the same tool and a recipe of its own. The reader takes in the KJV's markers on purpose, marker by marker, from a scan of its 66 files; a marker that isn't on the list is still an error:
  - a word with its dictionary number (`\w …|strong="…"\w*`) gives the word, also when it stands inside another marker (`\+w`);
  - added words (`\add`), the divine name (`\nd`) and words of Jesus (`\wj`), nested or not, give their words, unmarked;
  - a footnote (`\f … \f*`, with its own inner markers) gives nothing;
  - a Psalm's title (`\d`) is the chapter's title, verse 0, as in the Synodal;
  - headings inside the text (the Hebrew letters of Psalm 119, the notes after Paul's letters) and blank lines give nothing: they are not verse text.

  Its cleaner set removes the paragraph mark `¶` and tidies the spaces left behind; nothing else. Its numbering is the scheme `eng` with two corrections ([numbering](#numbering-src-9-src-10-in-9)); a test holds its verse counts against the scheme's table with those corrections applied.
- **The KJV's book names:** its file carries its own short names from its recipe (`Proverbs` and so on), which every reference text then uses ([SRC-7](../system/bible.md#the-reference-text)). eBible's own book titles are long and are not used.
- **Text as written (SRC-8)** holds for every later source: words, brackets, Psalm titles and quotes stay as the translation has them, and each source brings a cleaner set that converts only its own file-format artifacts.
- **Later sources:**
  - ProPresenter's installed Bibles (SRC-4): copies of the older ZIP + SQLite format; the newer USX format comes after that. They are cleaned when the app reads them, with a rule set for their artifacts ([counts](../research/2026-12-07-synodal-data.md#file-format-artifacts-and-the-cleaner-rule-for-each)).
  - A file you supply (SRC-5).

### Numbering (SRC-9, SRC-10, IN-9)

Translations number verses differently (Synodal Psalm 22 is KJV Psalm 23), and the church uses several translations even within one language.

- **Book names:** a reference can be typed with any loaded translation's book names, or with our own names and short forms.
- **The list's numbering (IN-9):** the list is typed in one translation's numbering, chosen per list and defaulting to language 1's translation.
- **Each translation declares its numbering:** a scheme (for example `rsc` for Synodal, `eng` for KJV) plus its edition's corrections, where the edition differs from the scheme's table. The bundled Synodal needs them for Joshua 24:34–36, Proverbs 4:28–29 and Proverbs 13:14–26. They travel in the translation's data file.
- **Mapping (SRC-10):** each reference is mapped from the list's numbering to each chosen translation's numbering through the versification tables. One verse may then pair with several verses or with none, which `VerseUnit` allows.
  - **The tables** are data files in the core's resources, one per scheme (`rsc`, `eng`), built once from the Copenhagen Alliance's versification data and then ours to correct. That data is CC BY-SA 4.0, so the files carry that licence and its credit in a notice next to them, apart from the app's own code. A table lists pairs from the scheme's verses to the verses of the common numbering the tables share; a verse it doesn't list has the same number there. In our files one entry can name several targets, also in another chapter, which the published format can't.
  - **`VerseMapper(from:to:)`** is the one interface: `map(_ location)` gives the locations in the other numbering: none, one or several. A numbering it has no table for is a typed error when the passage is built.
  - **The rule, in both directions.** Going to the common numbering, a listed verse goes to every verse it is listed for, and any other verse keeps its number. Coming back, a common verse goes to every verse of the scheme that is listed for it, and also keeps its number unless that number is itself a listed verse of the scheme (which then stands for something else). Ranges of the same length pair verse by verse; ranges of different lengths pair every verse of one with all of the other. A mapped verse that the target translation doesn't have is dropped.
  - **An edition's corrections** are pairs of the same kind, between the edition and its scheme, applied first on the way out and last on the way in. Besides the Synodal's, the KJV has two: its 3 John and Revelation 12 each end one verse earlier than the `eng` table.
  - **Where a table is wrong for our two translations,** its file is corrected and the correction is listed in the notice. A wrong pair is always corrected, never just listed: a check against the real tables found them in 2 Corinthians 11 and 13, Acts 19, Isaiah 3, Leviticus 14, 1 Samuel 20, and around the titles of Psalms 86, 115 and 147.
  - **Psalm titles** are verse 0 where a translation keeps them outside the numbered verses, and the tables pair them like any verse. For Synodal Psalm 50 the tables give: 50:1 has no KJV counterpart, 50:2 is the KJV's title of Psalm 51, and 50:3 is 51:1.
  - **The audit.** A test maps every verse of each bundled translation to the other. Every verse that comes out with no counterpart, and every verse that two verses map to, is in a committed list with its reason; the test fails when the list and the result differ. Only a verse that truly has no counterpart may stay on the list (a Psalm title one translation lacks, the Synodal's extra verses): about fifty lines. This is how a wrong pairing is found before it is on a slide.
  - **Lining up a passage:** the units follow the verses of the translation the list is typed in, one unit per typed-in verse, and a unit's ID is that verse's location. Each unit takes, from each chosen translation, the verses its typed-in verse maps to that exist there and that no earlier unit of the passage has taken. So a verse that two typed-in verses map to is shown once, with the first; the second unit's side stays empty and is flagged. A unit that ends up with no verse in any chosen translation is not made.
- **Showing the references:** the slides show each translation's own numbers (`Псалом 22:1` / `Psalm 23:1`).
- **Warnings (SRC-9):** a passage says whether its translations number its verses differently (some shown verse has another chapter or verse number than the typed-in verse it stands with), and the command-line tool's report and the review step show that for the entry. A verse with no counterpart in the other translation is flagged on its slide.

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
| The USFM reader is tested code in a tool target, not a script; the cleaner is in the core | The bundled text is what the app shows: the spike's script lost six words that only a word count against the source found |
| A cleaner rule set belongs to one source | A rule that is right for eBible's Synodal (a spaced hyphen is a dash) would edit another text. The cleaner itself is in the core because ProPresenter's Bibles (SRC-4) are cleaned when the app reads them |
| The numbers start at the first digit after a letter | It reads `1 Кор 13:4` and `Ин3:16` alike, and leaves trailing text to be reported instead of swallowed into the name |
| An entry that can't be read stays in the list with its outcome | The review step shows every entry; dropping one silently would lose a passage from the service |
| The KJV's added words carry no mark, and its `¶` is removed | Slides can't show italics; brackets in 20,887 places would clutter the screen; the bundled Synodal shows its added words unmarked too. The paragraph mark is printed in the 1769 text, so removing it stretches SRC-8: it is treated as part of the printed page's layout, like the line breaks. It is one rule of the KJV's cleaner set, and yours to turn off |
| A unit's ID is its typed-in verse's location | Units follow the typed-in verses one for one, so the ID is unique and stays the same whichever translations are shown; a break set in the preview survives swapping either of them |
| The published tables are corrected where they leave our two translations unpaired, and an audit lists every verse without a counterpart | Three chapters end differently in the two and the tables say nothing; without the audit a wrong pairing would first be seen on a slide |
| A verse two typed-in verses map to is shown once, with the first | Showing it twice would put the same text on two slides; an empty, flagged side says what happened |
| The numbering tables are separate data files with their own licence | They are CC BY-SA 4.0; kept apart, they don't pull the app's code under that licence |

## Open questions

- **Which Synodal edition the church wants:** eBible's is bundled; why, and what that means next to ProPresenter's text, is in [translations](../system/translations.md#the-bundled-synodal). The choice is yours: [E01-T06](../tickets/E01-spikes/T06-synodal-edition.md).
- **The KJV's paragraph marks:** `¶` is removed from the bundled KJV, although the 1769 text prints it. Say so if you want it shown.
- **Changing the translation the list is typed in** changes the unit IDs, so manual breaks made before the change don't carry over. Swapping a shown translation keeps them.
