---
status: todo
depends_on: [E03-T01]
---

# E03-T02: The reference parser

Turn the pasted list into entries, each read as a reference or kept with the reason it couldn't be read.

Covers: IN-1, IN-2

## Acceptance

- [ ] A list with one reference per line, with several on a line separated by `;`, or both, gives one `ParsedEntry` per reference, in order, each with its raw text and its line. Empty lines and empty entries are skipped.
- [ ] `BOOK CH:V` and `BOOK CH:V-V` are read into a `Reference` with one span, with either kind of dash. `Reference` and its spans can already hold cross-chapter ranges, whole chapters and verse lists, which the parser starts reading with IN-3.
- [ ] The name is split from the numbers as the [design](../../designs/references-and-verses.md#parsing-in-1-to-in-5) says: `1 Кор 13:4-7`, `2-е Коринфянам 1:3`, `Песня Песней 2:1` and `Ин3:16` are read correctly, and `Ин 3:16 (чтение)` is reported as text after the numbers, not as an unknown book.
- [ ] An entry without a book name takes the book of the entry before it on the same line; with none before it, it is not a reference.
- [ ] An unknown book, an ambiguous book (with its candidates), a form the first version doesn't read, and text after the numbers each give their own outcome, and the outcome says where the reading stopped. Nothing is ignored silently and no entry is dropped.
- [ ] The parser never checks whether a chapter or verse exists.

## Sub-tickets

- [ ] `Reference`, its spans and `ParsedEntry`.
- [ ] Splitting the list, and splitting an entry into name and numbers.
- [ ] Reading the numbers and looking up the book; the outcomes.
- [ ] The `system/` doc and the scope's `where` column.

## Notes
