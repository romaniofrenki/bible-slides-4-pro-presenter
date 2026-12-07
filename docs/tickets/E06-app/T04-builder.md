---
status: in-progress
depends_on: [E06-T03]
---

# E06-T04: The reference builder

Pick a reference from lists that stay open and follow the keyboard.

Covers: IN-10

## Acceptance

- [ ] The builder is as the [design](../../designs/app.md#3-the-reference-builder-in-10-a-panel-along-the-bottom-while-adding-or-fixing) says: a panel along the bottom of the window with three columns that stay visible while it is open (books, chapters, verses) and, above them, the reference as it will be read or what is still missing. The keyboard stays in the entry's text field: the builder follows the text, and a click in the builder writes into the field.
- [ ] The books are the 66 in the names of the translation the list is typed in; what is typed finds a book by any name in the table of names. Only chapters and verses that translation has are offered, and a book it lacks is dimmed.
- [ ] What the builder shows comes from what the core's parser reads from the field's text, as far as the text has got: the parser gives that partial reading (the name, the book or its candidates, the chapter, the verses, and where it stopped), and the names table finds the books that have a name beginning with a typed prefix. Both are the core's and are tested there; the builder has no rules of its own.
- [ ] The cases of the design's list each show as it says: a name being typed, a name that could be two books, a name no book begins with, a settled book, a typed chapter, a verse or range, and a form the parser doesn't read yet.
- [ ] A click writes text: a book replaces the name and keeps the numbers; a chapter sets the chapter; a verse sets the verse, and a second click or a drag the range.
- [ ] The keys work while the field has the caret, as the design says: ↓ ↑ move the highlight, Tab writes the highlighted item into the text, ↩ reads the text as it stands, Esc restores the old text (or clears the add field) and closes the builder. The entry field is an AppKit text field where SwiftUI's can't hand over those keys.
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
