---
status: todo
depends_on: [E06-T05]
---

# E06-T03: The Review list

Show how each entry was read, and let the operator fix the ones that weren't read as meant.

Covers: IN-6

## Acceptance

- [x] The list is as the [design](../../designs/app.md#2-review-in-6-the-left-side-of-the-workspace) says: one row per entry with its status, the reference as read, its slide count, an issue mark and its color; the typed text under an entry that wasn't read as typed.
- [x] An entry that needs attention says why in one sentence. An ambiguous book offers its candidates as numbered buttons, the digit chooses one on the selected row, and choosing one fixes the entry; a verse that doesn't exist names the chapter's last verse.
- [x] ↩ on a row edits its text in place and ↩ again reads it; the entry keeps its ID, color and breaks. The field at the foot of the list (⌘L) adds a typed reference after the selected entry, and several pasted lines add several entries. ⌫ removes the selected entry. Each of these can be undone.
- [x] The list has no type-to-select: a digit chooses a candidate only on a selected row that shows candidates, and ⌫ and the arrows act only while the list has the focus.
- [x] The toolbar counts the entries that need attention, and `Next Issue` (⌘') walks through them and through slides with issues.
- [x] ↑ and ↓ move the selection, and the preview follows it.
- [x] Every action is the state model's and is tested there; the screenshots option writes the list with a clean entry, an unread one and an ambiguous one.
- [ ] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes.
- [x] `docs/system/` describes the Review list.

## Sub-tickets

- [x] Rows and their states.
- [x] Fixing in place, choosing a candidate, adding from the field.
- [x] Issues counted and walked through; selection and the preview.
- [ ] The UI review; the `system/` doc and the scope's `where` column.

## Notes

- **The typed text** shows under a read row when its numbers (the runs of digits) aren't the title's: `Ин 3:16-16` read as `Иоанна 3:16`, or a list typed in language 2's numbering. A shortened book name is the same reference, so `Ин` under `Иоанна` isn't shown, as the design's sketch has it.
- **The chapter's last verse** is named by `PassageError.sentence(chapterEndsFrom:)` in the core, which the rows use; the command-line tool's report keeps the plain `no verse 40 in Иоанна 3` (changing `sentence` itself would change the core's and the tool's pinned sentences). A gap inside a chapter keeps the plain sentence.
- **A candidate** the typed-in translation lacks is named by its code (`1JN`), as the sentence names it; choosing it gives that translation's `has no book` sentence.
- **↑ and ↓ are the list's own** (the system `List`), not model actions: it moves its selection and scrolls to it, and the preview follows the selection (built with E06-T05). The model has no `selectNext`/`selectPrevious`.
- **Every plain character is the list's** while it has the focus: a digit without its candidate and any letter are taken and do nothing, so the list never selects a row by typing.
- **Edit ▸ `Remove`** has no ⌫ shown beside it: a SwiftUI menu item shows a key only by binding it, and a plain key bound to a menu would remove entries while typing. ⌫ is the list's.
- **Editing in place** reads the text on ↩ and also when the field is left (as Finder's rename does); Esc gives it back. Text with several references keeps the first in the entry and adds the others after it, in the same undo step, the way the add field does. The caret goes after the text, not over a selection of it.
- **`Next Issue`** stops at every slide with a mark, a part of a cut verse included, as the preview marks them.
- **Checked once by hand,** with hand-built key events in a walk (not kept; [app](../../system/app.md#the-review-pane) lists them): digits, letters, ⌫, ↩ and Esc on the list, in a row's field and in the add field. Not driven by any test: real typing, clicks on rows and candidate buttons, a real paste into the add field, the menus' `Remove` and `Add Reference`, VoiceOver.
