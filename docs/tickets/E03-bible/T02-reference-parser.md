---
status: done
pr: 14
depends_on: [E03-T01]
---

# E03-T02: The reference parser

Turn the pasted list into entries, each read as a reference or kept with the reason it couldn't be read.

Covers: IN-1, IN-2

## Acceptance

- [x] A list with one reference per line, with several on a line separated by `;`, or both, gives one `ParsedEntry` per reference, in order, each with its raw text and its line. Empty lines and empty entries are skipped.
- [x] `BOOK CH:V` and `BOOK CH:V-V` are read into a `Reference` with one span, with either kind of dash. `Reference` and its spans can already hold cross-chapter ranges, whole chapters and verse lists, which the parser starts reading with IN-3.
- [x] The name is split from the numbers as the [system doc](../../system/bible.md#referenceparser) says: `1 Кор 13:4-7`, `2-е Коринфянам 1:3`, `Песня Песней 2:1` and `Ин3:16` are read correctly, and `Ин 3:16 (чтение)` is reported as text after the numbers, not as an unknown book.
- [x] An entry without a book name takes the book of the entry before it on the same line; with none before it, it is not a reference.
- [x] An unknown book, an ambiguous book (with its candidates), a form the first version doesn't read, and text after the numbers each give their own outcome, and the outcome says where the reading stopped. Nothing is ignored silently and no entry is dropped.
- [x] The parser never checks whether a chapter or verse exists.

## Sub-tickets

- [x] `Reference`, its spans and `ParsedEntry`.
- [x] Splitting the list, and splitting an entry into name and numbers.
- [x] Reading the numbers and looking up the book; the outcomes.
- [x] The `system/` doc and the scope's `where` column.

## Notes

- **Where the reading stopped (`at`):** an offset in `raw`, in characters, up to and including its length (a problem at the end: `Ин 3:`). For trailing text it is the first character of that text, after the spaces (`Ин 3:16 (чтение)` → the bracket, 8); for a form not read yet, where the numbers start; for malformed numbers, the offending number or separator (`Ин 3:18-16` → the `16`).
- **Order of the outcomes:** no numbers, no book, the book (not found or ambiguous), then the numbers: malformed (a stray separator, a zero, a number too long, a backwards range), then trailing text, then a form not read yet. So junk after a chapter (`Ин 3.16`, `Ин 3 16`) is trailing text, never a promise of a later form. An entry that takes its book from the one before it gets that entry's book outcome when the book was not found or ambiguous. A name without numbers (`Ин`) is not looked up, so it gives no book to the entries after it (`Ин; 3:16` → no book).
- **Numbers first:** an entry with no letter, or one that starts with `CH:` and has no digit after a letter (`Ин 3:16; 4:1 (чтение)`), is numbers first; the second entry there is trailing text on John 4:1. Only `CH:` counts, so a numbered book's name alone (`1 Кор`, `1-е Коринфянам`) is still a name with no numbers.
- **Dashes, spaces and invisible characters:** every Unicode dash reads as `-` (so IN-3's "both kinds of dash" already holds for `CH:V-V`), and tabs and no-break spaces as spaces. A BOM, U+200B–U+200F, U+2060 and the soft hyphen are dropped from the list before anything else, and `raw` is without them. Numbers are ASCII digits.
- **List markers** (`1.`, `12)`, `(3)`, digits only): the name is looked up with and without the marker, and every book either gives is a candidate. `1. Ин 3:16` is ambiguous between John and 1 John rather than silently 1 John; `1) Ин`, `12. Ин`, `2) Пс` read as John and Psalms; `1. Кор`, `1. Царств` keep their number. `2. Corinthians` is ambiguous between 1 and 2 Corinthians because the table lists `Corinthians` alone for 1 Corinthians. `I.`/`II.` stay numerals of the name.
- **`standaloneText`** (for the next epic): the entry as typed on a line of its own, with the inherited book name in front. A test checks that parsing it alone gives the entry's outcome, offsets moved by the added name.
- **Left for IN-5** (visible, not silent): bullets and quotes around a name, and a comma-separated list of references on one line.
