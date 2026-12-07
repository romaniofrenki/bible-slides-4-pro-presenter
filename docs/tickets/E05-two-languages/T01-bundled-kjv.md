---
status: todo
depends_on: [E03-T03]
---

# E05-T01: The bundled KJV

Bundle the King James Version as the English translation, built from eBible.org's public-domain files by the same tool as the Synodal.

Covers: SRC-3

## Acceptance

- [ ] The reader takes in the KJV's markers as the [design](../../designs/references-and-verses.md#verse-text-src-1-to-src-8) lists them, from a scan of the 66 files that the ticket's Notes record with counts: words with dictionary numbers, added words, the divine name and words of Jesus give their words unmarked, nested or not; footnotes, headings inside the text and blank lines give nothing; a Psalm's title is verse 0. A marker that isn't on the list is still an error. The Synodal still builds to the same bytes.
- [ ] The KJV's cleaner set removes `¶` and the spaces it leaves behind, and nothing else.
- [ ] `Translations/` gets the KJV's recipe: its info (ID `kjv`, name `King James Version`, short name `KJV`, language `en`, numbering `eng` with its two corrections: 3 John and Revelation 12 end one verse earlier than the scheme's table), its 66 book names as English Bibles print them in references (`Genesis`, `1 Samuel`, `Psalm`, `Proverbs`, `Song of Solomon`, `Matthew`, `1 Corinthians`, `Revelation`, …; the ticket's Notes list all 66) and its source. The data file is committed in the core's resources and listed among the bundled translations.
- [ ] Where the eBible download is on the machine: the words of every book in the reader's output equal the words the source keeps (the verse text without notes, headings and marker attributes), in order; cleaning changes nothing but `¶` and whitespace; a rebuild gives the committed bytes. The tests skip with a reason that names this ticket when the download is missing.
- [ ] The KJV's verse count per chapter equals the `eng` scheme's table for all 66 books once the recipe's corrections are applied; any other difference fails the test (checked where the checked table is on the machine).
- [ ] Test verses come back as the KJV has them (`John 3:16-17`, `Proverbs 9:1-6`, `Psalm 23`, `Psalm 51:1-2`, `Ecclesiastes 3:1-8`), with expected strings typed from the source files; Psalm 23's title is verse 0.
- [ ] `docs/system/translations.md` describes the KJV: its source, date, checksums and public-domain line, what the reader drops, and how to rebuild it.

## Sub-tickets

- [ ] The reader's KJV markers, with samples for each.
- [ ] The cleaner set, the recipe with its names, the build; the committed file.
- [ ] The source-gated tests and the test verses.
- [ ] The `system/` doc and the scope's `where` column.

## Notes
