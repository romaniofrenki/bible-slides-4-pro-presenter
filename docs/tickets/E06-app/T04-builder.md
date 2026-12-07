---
status: todo
depends_on: [E06-T03]
---

# E06-T04: The reference builder

Pick a reference from lists that stay open and follow the keyboard.

Covers: IN-10

## Acceptance

- [ ] The builder is as the [design](../../designs/app.md#3-the-reference-builder-in-10-under-the-list-while-adding-or-fixing) says: a panel along the bottom of the window with three columns that stay visible while it is open (books, chapters, verses) and, above them, the reference as it will be read or what is still missing. The keyboard stays in the entry's text field: the builder follows the text, and a click in the builder writes into the field.
- [ ] The books are the 66 in the names of the translation the list is typed in; what is typed finds a book by any name in the table of names. Only chapters and verses that translation has are offered, and a book it lacks is dimmed.
- [ ] Typing a reference the usual way drives it from start to end, as the design's "Following the text" says: letters filter, a space or ↩ settles the book, digits and `:` the chapter, digits and `-` the verses, ↓ ↑ move the highlight, ↩ on a complete reference adds it; the builder stays open on the same book afterwards; Esc closes it. Clicking does the same without the keyboard, and a second click or a drag makes a range.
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
