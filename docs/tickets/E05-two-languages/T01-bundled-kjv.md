---
status: todo
depends_on: [E03-T03]
---

# E05-T01: The bundled KJV

Bundle the King James Version as the English translation, built from eBible.org's public-domain files by the same tool as the Synodal.

Covers: SRC-3

## Acceptance

- [ ] The reader takes in the KJV's markers as the [design](../../designs/references-and-verses.md#verse-text-src-1-to-src-8) lists them: words with dictionary numbers, added words, the divine name and words of Jesus give their words unmarked; footnotes, cross references and headings inside the text give nothing; a Psalm's title is verse 0. A marker it doesn't know is still an error. The Synodal still builds to the same bytes.
- [ ] The KJV's cleaner set removes `¶` and nothing else.
- [ ] `Translations/` gets the KJV's recipe: its info (ID, name, short name, language `en`, numbering `eng` with no corrections), its 66 short book names (`Psalm`, `Proverbs`, `Song of Solomon`, `Revelation`, …) and its source. The data file is committed in the core's resources and listed among the bundled translations.
- [ ] Where the eBible download is on the machine: the words of every book in the reader's output equal the words the source keeps (the verse text without notes, headings and marker attributes), in order; cleaning changes nothing but `¶` and whitespace; a rebuild gives the committed bytes. The tests skip with a reason that names this ticket when the download is missing.
- [ ] The KJV's verse count per chapter equals the `eng` scheme's table for all 66 books (checked where the checked table is on the machine, or against the bundled table once it exists).
- [ ] Test verses come back as the KJV has them (`John 3:16-17`, `Proverbs 9:1-6`, `Psalm 23`, `Psalm 51:1-2`, `Ecclesiastes 3:1-8`), with expected strings typed from the source files; Psalm 23's title is verse 0.
- [ ] `docs/system/translations.md` describes the KJV: its source, date, checksums and public-domain line, what the reader drops, and how to rebuild it.

## Sub-tickets

- [ ] The reader's KJV markers, with samples for each.
- [ ] The cleaner set, the recipe with its names, the build; the committed file.
- [ ] The source-gated tests and the test verses.
- [ ] The `system/` doc and the scope's `where` column.

## Notes
