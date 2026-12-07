# References and verses

This design turns the pasted list into passages of verse text in one or two translations. The facts behind it are in [bible sources](../research/2026-12-07-bible-sources.md).

Covers: IN-1, IN-2, IN-3, IN-4, IN-5, IN-9, SRC-1, SRC-3, SRC-4, SRC-5, SRC-6, SRC-7, SRC-8, SRC-9, SRC-10.

## Design

### Parsing (IN-1 to IN-5)

1. **Normalize the text:** Unicode NFC, all dashes to `-`, `ё`→`е` for matching, stress marks removed, `1-е`→`1`.
2. **Split the list** into lines, then into parts on `;`.
3. **Parse each part** as `BOOK CH[:V[-[CH:]V]][,V…]`. The first version accepts only `BOOK CH:V` and `BOOK CH:V-V` (IN-2); the other forms come with IN-3.
4. **Look up the book** in our own table of names: Russian, Ukrainian and English, full names and short forms, without dots. The table is built from openbibleinfo's MIT-licensed data, which needs approval before we add it. A match must be exact (IN-4). Short forms that could mean two books (`Ин`/`Иона`, `Флп`/`Флм`, `Иак`/`Иуд`) are resolved by a fixed table. Any line that's still unclear comes out `ambiguous`.
5. **Check the numbers** against the chapter and verse counts of the translation for language 1.
6. **Fuzzy matching (IN-5)** is a later step. It only suggests books in the review step and never picks one on its own.

### Verse text (SRC-1 to SRC-8)

- **`VerseSource` protocol:** `verses(book, chapter, range) -> [VerseText]`, plus each translation's book names (SRC-7).
- **First backend:** bundled public-domain translations as JSON in the app's resources ([0003](../decisions/0003-bundled-public-domain-translations.md)).
  - Russian Synodal comes first (SRC-2), from eBible.org's `russyn` files. eBible.org is a long-running site of free Bible texts with clear copyright pages. Spike S5 checks the text against ProPresenter's copy.
  - One English translation for testing, KJV or WEB (SRC-3).
- **Text as written (SRC-8):** no editorial changes. Words, brackets, Psalm headings and quotes stay as the translation has them. The cleaner only converts file-format artifacts that aren't part of the printed text: ASCII stand-ins such as `--` for a dash, markup such as `^^`, and stray whitespace. Exactly which artifacts exist depends on the dataset, and spike S5 lists them.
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

## Open questions

None.
