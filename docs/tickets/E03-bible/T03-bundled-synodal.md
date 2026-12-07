---
status: todo
depends_on: [E03-T01]
---

# E03-T03: The bundled Synodal translation

Build the Synodal data file from the checked eBible source with tested code, and serve it to the app offline through `VerseSource`.

Covers: SRC-2, SRC-6, SRC-8

## Acceptance

- [ ] `USFMReader` reads a folder of USFM files into books, chapters and verses. Every word between two verse markers belongs to the earlier verse, whatever paragraph markers lie between; every word between a chapter marker and its first verse is the chapter's title (verse 0). A marker the Synodal files don't use stops the reader with an error that names it. Tests use short USFM samples that show each case, including the three that the spike's script got wrong ([Synodal data](../../research/2026-12-07-synodal-data.md)).
- [ ] The cleaner set for eBible's Synodal applies exactly the rules in the [design](../../designs/references-and-verses.md#verse-text-src-1-to-src-8), each with a test for what it changes and what it must leave alone (word hyphens, curly quotes). No spaced or dangling hyphen is left in the built data.
- [ ] `build-translation` writes the data file from a folder of USFM files, a cleaner set and a names table. The Synodal file is committed in the core's resources with its info (ID, name, language, numbering) and its own short book names. Its numbering is the scheme `rsc` with this edition's corrections: Joshua 24:34–36, Proverbs 4:28–29 and Proverbs 13:14 have no counterpart, and Proverbs 13:15–26 are the scheme's 13:14–25.
- [ ] Where the eBible download is on the machine, three tests run: the reader's output holds the same words in the same order as each USFM file (a word is a run of letters and digits; markers are not words); the cleaned text differs from the reader's output only in punctuation, apart from the listed single-place corrections; and a rebuild gives the committed bytes. They skip with a reason that names this ticket when the download is missing.
- [ ] `VerseSource` has the bundled adapter and an in-memory one for tests. The bundled Synodal answers book names, verse counts per chapter and verse text; a missing book, chapter or verse gives nil or an empty list, never a crash.
- [ ] The test verses (`Иоанна 3:16-17`, `Притчи 9:1-6`, `Псалом 22`, `Псалом 50:1-4`, `Екклесиаст 3:1-8`, `Числа 7:12-14`, `Римлянам 14:24-26`) come back as eBible's edition has them, cleaned. The expected strings in the tests are copied from the USFM files and cleaned by hand, not taken from the built file. Psalm 22's title is verse 0 and is not part of verse 1.
- [ ] Nothing in the core or the tool opens a network connection (SRC-6).
- [ ] `docs/system/` describes the data file's format, the source (URL, date, checksums, its public-domain line) and how to rebuild it.

## Sub-tickets

- [ ] The `TranslationTools` target with `USFMReader`.
- [ ] `TextCleaner` in the core, the Synodal rule set and its list of single-place corrections.
- [ ] The data file format, the names table for the Synodal, and `build-translation`; the committed file.
- [ ] `VerseSource`, `TranslationInfo`, the bundled and the in-memory adapters.
- [ ] The `system/` doc and the scope's `where` column.

## Notes
