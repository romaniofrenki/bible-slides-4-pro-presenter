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
- **`Passage`** and **`VerseUnit`** are built: [bible](../system/bible.md#passages), lined up through the numbering mapping ([numbering](../system/numbering.md)).

**The interfaces:**

| Interface | What it does |
|---|---|
| `BookNames.match(_ text:)` | Built: [bible](../system/bible.md#booknames). A loaded translation's book names are added to it, so they can always be typed (IN-9). Later it also suggests near matches (IN-5) |
| `ReferenceParser.parse(_ list:)` | Built for IN-1 and IN-2: [bible](../system/bible.md#referenceparser). IN-3 adds the other number forms |
| `VerseSource` (protocol) | Built, with the bundled translations and an in-memory source for tests: [translations](../system/translations.md#verse-sources). Later adapters: ProPresenter's installed Bibles (SRC-4) and a file you supply (SRC-5) |
| `PassageBuilder.passage(for: Reference, typedIn: VerseSource, from: [VerseSource])` | Built, with sources in other numberings lined up through `VerseMapper`: [bible](../system/bible.md#passagebuilder), [numbering](../system/numbering.md) |
| `TextCleaner` | Built, with the rule sets for eBible's Synodal and KJV: [translations](../system/translations.md#the-cleaner-src-8). The later readers of ProPresenter's Bibles and of your own files bring their own sets |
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
- **Later sources:**
  - ProPresenter's installed Bibles (SRC-4): copies of the older ZIP + SQLite format; the newer USX format comes after that. They are cleaned when the app reads them, with a rule set for their artifacts ([counts](../research/2026-12-07-synodal-data.md#file-format-artifacts-and-the-cleaner-rule-for-each)).
  - A file you supply (SRC-5).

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
| The KJV's added words carry no mark, and its `¶` is removed | Slides can't show italics; brackets in 20,887 places would clutter the screen; the bundled Synodal shows its added words unmarked too. The paragraph mark is printed in the 1769 text, so removing it stretches SRC-8: it is treated as part of the printed page's layout, like the line breaks. It is one rule of the KJV's cleaner set, and yours to turn off |

## Open questions

- **Which Synodal edition the church wants:** eBible's is bundled; why, and what that means next to ProPresenter's text, is in [translations](../system/translations.md#the-bundled-synodal). The choice is yours: [E01-T06](../tickets/E01-spikes/T06-synodal-edition.md).
- **The KJV's paragraph marks:** `¶` is removed from the bundled KJV, although the 1769 text prints it. Say so if you want it shown.
- **Changing the translation the list is typed in** changes the unit IDs, so manual breaks made before the change don't carry over. Swapping a shown translation keeps them.
