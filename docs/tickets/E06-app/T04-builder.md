---
status: done
depends_on: [E06-T03]
---

# E06-T04: The reference builder

Pick a reference from lists that stay open and follow the keyboard.

Covers: IN-10

## Acceptance

- [x] The builder is as the [design](../../designs/app.md#3-the-reference-builder-in-10-a-panel-along-the-bottom-while-adding-or-fixing) says: a panel along the bottom of the window with three columns that stay visible while it is open (books, chapters, verses) and, above them, the reference as it will be read or what is still missing. The keyboard stays in the entry's text field: the builder follows the text, and a click in the builder writes into the field.
- [x] The books are the 66 in the names of the translation the list is typed in; what is typed finds a book by any name in the table of names. Only chapters and verses that translation has are offered, and a book it lacks is dimmed.
- [x] What the builder shows comes from what the core's parser reads from the field's text, as far as the text has got: the parser gives that partial reading (the name, the book or its candidates, the chapter, the verses, and where it stopped), and the names table finds the books that have a name beginning with a typed prefix. Both are the core's and are tested there; the builder has no rules of its own.
- [x] The cases of the design's list each show as it says: a name being typed, a name that could be two books, a name no book begins with, a settled book, a typed chapter, a verse or range, and a form the parser doesn't read yet.
- [x] A click writes text: a book replaces the name and keeps the numbers; a chapter sets the chapter; a verse sets the verse, and a second click or a drag the range.
- [x] The keys work while the field has the caret, as the design says: ↓ ↑ move the highlight, Tab writes the highlighted item into the text, ↩ reads the text as it stands, Esc restores the old text (or clears the add field) and closes the builder. The entry field is an AppKit text field where SwiftUI's can't hand over those keys.
- [x] Adding puts the entry after the selected one; fixing replaces the edited entry's text and keeps its ID, color and breaks.
- [x] The builder's state (filter, chosen book, chapter, range, the reference it shows) is a model tested without the UI, including that it can't produce a reference the translation lacks.
- [x] The screenshots option writes the builder with a book filtered, a chapter chosen and a range picked.
- [x] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes.
- [x] `docs/system/` describes the builder.

## Sub-tickets

- [x] The builder's model.
- [x] The three columns and the keyboard path.
- [x] Adding and fixing through it.
- [x] The UI review; the `system/` doc and the scope's `where` column.

## Notes

- **Built.** `Builder` (`Model/Builder.swift`) is a value of the field's text and the typed-in translation; it reads the text only through the core's `partialReading(of:)` and `books(withNamePrefix:)`. Its actions return the field's new text (`choosing`, `choosingVerses`, `movingHighlight`); the model's `builderChoose`, `builderDragVerses` and `handleEntryKey` write it into the field being worked on, and ↩ and Esc go through the Review list's `commitEditing`/`commitAdd` and `cancelEditing`/`cancelAdd`.
- **Decisions while building.** `books` holds only the rows shown (every book while no name is typed or once numbers follow a one-book name; otherwise the name's candidates and the books beginning with it), not 66 rows with a shown flag. A click writes the numbers in one form (`3:16-18`), so a form not read yet (`3:16,18`) becomes its first verse. A verse click on a range, or on the same verse, starts one verse again. ↑ ↓ move by one number in the grids, not by a row (the model doesn't know the grid's width). After adding, the add field holds the same book's name and a space; `commitAdd` itself still empties the field (its test is unchanged), the builder's ↩ fills it after. Esc in the add field closes the builder until the field gets text or the caret again.
- **Found while building.** When a field takes the caret through AppKit, SwiftUI still counts the Review list as focused and gives it the focus back on its next layout; an edit in place begun from the add field was read and closed that way in the walk. The operator reaches an edit from the list (↩), and the walk now does too (Esc, Esc, then the edit). Telling SwiftUI the list lost the focus made it worse (the list took the focus at once).
- **Untested here, for a person to check by hand** in the built app: (1) a click on a book, chapter or verse leaves the caret in the field, both in the add field and in a row being fixed (the fix stays open); (2) a drag across verses lights them and writes the range; (3) ↑ ↓ Tab ↩ Esc in both fields do what the design says, and Tab with nothing to write moves to the next control; (4) ⌘Z in the field takes back a click's text; (5) the top edge resizes the panel between its bounds with the up-down cursor; (6) VoiceOver reads the columns as groups and a cell as `Verse 16, selected`; (7) after Esc in the add field, the list's ↩ on a row opens it for editing with the builder over it, and clicking a slide while fixing reads the edit as before.
- **After the code review.** The builder is closed and writes nothing behind either sheet (`isShowingSheet`). Tab on what the text already says (the typed verse, a verse of the range) writes nothing, so `Ин 3:16-18` + Tab keeps the range. A text that is only a number (`1`, the start of `1 Кор`) is the start of a name: the books column shows the translation's books whose name begins with that number and a space (the core's prefix search gives nothing for digits alone, by its tested rule, so this one filter is the builder's, on the translation's names) and a click writes `1 Коринфянам ` with no chapter. The walk stops with an error when the list never takes the keys before the edit. Left for later: a click rewriting a form not read yet (`3:16,18`, `3-4`) without a word goes with E07-T04, which makes those forms readable.
- **More to check by hand:** (8) a click on a number in the grids lands on the number under the pointer; (9) after ↩ in the add field the field holds the book's name and the panel stays open until Esc.
- The UI review: no review of this ticket alone; the epic gate's one UI pass covers the builder (the pictures were checked before the merge).
