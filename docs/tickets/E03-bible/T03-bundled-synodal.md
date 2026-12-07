---
status: done
depends_on: [E03-T01]
pr: 16
---

# E03-T03: The bundled Synodal translation

Build the Synodal data file from the checked eBible source with tested code, and serve it to the app offline through `VerseSource`.

Covers: SRC-2, SRC-6, SRC-8

## Acceptance

- [x] `USFMReader` reads a folder of USFM files into books, chapters and verses. Every word between two verse markers belongs to the earlier verse, whatever paragraph markers lie between; every word between a chapter marker and its first verse is the chapter's title (verse 0). A marker the Synodal files don't use stops the reader with an error that names it. Tests use short USFM samples that show each case, including the three that the spike's script got wrong ([Synodal data](../../research/2026-12-07-synodal-data.md)).
- [x] The cleaner set for eBible's Synodal applies exactly the rules in the [design](../../designs/references-and-verses.md#verse-text-src-1-to-src-8), each with a test for what it changes and what it must leave alone (word hyphens, curly quotes). No spaced or dangling hyphen is left in the built data.
- [x] `build-translation` writes the data file from a folder of USFM files, a cleaner set and a names table. The Synodal file is committed in the core's resources with its info (ID, name, language, numbering) and its own short book names. Its numbering is the scheme `rsc` with this edition's corrections: Joshua 24:34–36, Proverbs 4:28–29 and Proverbs 13:14 have no counterpart, and Proverbs 13:15–26 are the scheme's 13:14–25.
- [x] Where the eBible download is on the machine, three tests run: the reader's output holds the same words in the same order as each USFM file (a word is a run of letters and digits; markers are not words); the cleaned text differs from the reader's output only in punctuation, apart from the listed single-place corrections; and a rebuild gives the committed bytes. They skip with a reason that names this ticket when the download is missing.
- [x] `VerseSource` has the bundled adapter and an in-memory one for tests. The bundled Synodal answers book names, verse counts per chapter and verse text; a missing book, chapter or verse gives nil or an empty list, never a crash.
- [x] The test verses (`Иоанна 3:16-17`, `Притчи 9:1-6`, `Псалом 22`, `Псалом 50:1-4`, `Екклесиаст 3:1-8`, `Числа 7:12-14`, `Римлянам 14:24-26`) come back as eBible's edition has them, cleaned. The expected strings in the tests are copied from the USFM files and cleaned by hand, not taken from the built file. Psalm 22's title is verse 0 and is not part of verse 1.
- [x] Nothing in the core or the tool opens a network connection (SRC-6).
- [x] `docs/system/` describes the data file's format, the source (URL, date, checksums, its public-domain line) and how to rebuild it.

## Sub-tickets

- [x] The `TranslationTools` target with `USFMReader`.
- [x] `TextCleaner` in the core, the Synodal rule set and its list of single-place corrections.
- [x] The data file format, the names table for the Synodal, and `build-translation`; the committed file.
- [x] `VerseSource`, `TranslationInfo`, the bundled and the in-memory adapters.
- [x] The `system/` doc and the scope's `where` column.

## Notes

Built as described in [translations](../../system/translations.md).

- **The Synodal file:** `Sources/SlidesCore/Resources/translations/russyn.json`, 6,532,140 bytes (1,469,352 gzipped): 66 books, 1,189 chapters, 31,169 numbered verses, 80 titles (all in Psalms), no gaps. Built twice with identical bytes. It is bigger than the research note's 6,142,548 bytes because it is pretty-printed and carries the titles and the info.
- **What the cleaner changed** (verses and titles): spaced hyphens 2,150 dashes in 1,827 verses; a hyphen after punctuation 247 in 222 verses; a verse-final hyphen 85; whitespace 0 (the reader already joins lines with one space); 30 fixes: the research note's 5 and 25 Latin letters typed for Cyrillic look-alikes (`лицoм` with a Latin `o` twelve times, a lone Latin `c` and `B` as prepositions, `Eто` for `Это`), which the note missed. They were found by scanning for any Latin letter; a test over the committed file now checks that every letter is Cyrillic. The rule counts are the note's, and the reader kept all 571,602 words.
- **Reader edge cases** added after review: a `\v` with no text is a gap; CRLF line ends read like LF, with the right line numbers in errors; a skipped or repeated chapter number, a book not starting at chapter 1, and a chapter with no verse are errors. Two older test samples that began at chapter 22 and chapter 7 now start at chapter 1 or carry the chapters before; what they check is unchanged.
- **Where the built interfaces differ from the design:**
  - `USFMReader.read(folder:)` is `USFMReader.books(inFolder:)`, plus `book(from:file:)` for one file.
  - The design names two Synodal rules (a spaced hyphen, a hyphen after a comma or semicolon). Built as the research note has them: the hyphen after any of `, ; : . ! ? ”` (the file has `,-` 244 times and `?-` `!-` `”-` once each, no `;-`), and a third rule for a verse-final hyphen. The note wins where they disagree.
  - `TextCleaner.clean` throws `FixError` when a fix doesn't match exactly once, so a changed source fails the build instead of passing silently.
  - The names table is part of a recipe file per translation (`Translations/russyn.recipe.json`), which also records the source (URL, date, licence, checksum). The data file carries the info, the names and the text, not the source.
  - A title is verse 0 (index 0 of its chapter), not text in front of verse 1 as in the spike.
- **Loading:** `BundledTranslations.load("russyn")` finds the file through `Bundle.module` and takes 30–45 ms in a debug test run.
- **Network (SRC-6):** no `URLSession`, `NWConnection`, `CFNetwork` or `URLRequest` in `SlidesCore`, `TranslationTools` or `build-translation`; the only `http` is a link in a notice file.
- **Untested:** the three source-gated tests skip on a machine without the eBible download (they ran here). The PGP signature of the download was not checked; its sha256 sums were. Nothing in the app uses the bundled source yet (that is E03-T04).
