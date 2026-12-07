---
status: todo
depends_on: [E06-T03]
---

# E06-T04: The reference builder

Pick a reference from lists that stay open and follow the keyboard.

Covers: IN-10

## Acceptance

- [ ] The builder is as the [design](../../designs/app.md#3-the-reference-builder-in-10-under-the-list-while-adding-or-fixing) says: three columns that stay visible while it is open (books with a filter, chapters, verses) and, above them, the reference as it will be read.
- [ ] The books are the 66 in language 1's own names; the filter finds a book by any name in the table of names. Only chapters and verses that the translation the list is typed in has are offered.
- [ ] The keyboard path works from start to end: filter, move, go on to chapters, type a chapter, type a verse or a range, ↩ to add; the builder stays open on the same book afterwards; Esc closes it. Clicking does the same, and a second click or a drag makes a range.
- [ ] Adding puts the entry after the selected one; fixing replaces the edited entry's text and keeps its ID, color and breaks.
- [ ] The builder's state (filter, chosen book, chapter, range, the reference it shows) is a model tested without the UI, including that it can't produce a reference the translation lacks.
- [ ] The screenshots option writes the builder with a book filtered, a chapter chosen and a range picked.
- [ ] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes.
- [ ] `docs/system/` describes the builder.

## Sub-tickets

- [ ] The builder's model.
- [ ] The three columns and the keyboard path.
- [ ] Adding and fixing through it.
- [ ] The UI review; the `system/` doc and the scope's `where` column.

## Notes
