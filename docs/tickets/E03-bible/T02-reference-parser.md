---
status: in-review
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

- **Where the reading stopped (`at`):** an offset in `raw`, in characters. For trailing text it is the first character of that text, after the spaces (`Ин 3:16 (чтение)` → the bracket, 8); for a form not read yet, where the numbers start; for malformed numbers, the offending number or separator (`Ин 3:18-16` → the `16`).
- **Order of the outcomes:** no numbers, no book, the book (not found or ambiguous), then the numbers: malformed, then a form not read yet, then a backwards range, then trailing text. An entry that takes its book from the one before it gets that entry's book outcome when the book was not found or ambiguous. A name without numbers (`Ин`) is not looked up, so it gives no book to the entries after it.
- **Dashes and spaces:** every Unicode dash reads as `-` (so IN-3's "both kinds of dash" already holds for `CH:V-V`), and tabs and no-break spaces as spaces, both inside the name and around the numbers. Numbers are ASCII digits; a zero, or a number too long for an `Int`, is malformed.
- **Numbers only, then text** (`Ин 3:16; 4:1 (чтение)`): the second entry has a letter but no digit after one, so it is reported as no numbers, not as trailing text. Rare; worth revisiting with IN-3.
- **Leading list numbering is not stripped** (IN-5): `2) Пс 22:1` and `12. Ин 3:16` are books not found, but `1. Ин 3:16` reads as **1 John 3:16**, because `BookNames` drops the dot and `1 Ин` is 1 John's short form. The review step shows the book, so it is visible, not silent; a test pins it.
