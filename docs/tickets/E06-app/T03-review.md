---
status: done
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
- [x] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes.
- [x] `docs/system/` describes the Review list.

## Sub-tickets

- [x] Rows and their states.
- [x] Fixing in place, choosing a candidate, adding from the field.
- [x] Issues counted and walked through; selection and the preview.
- [x] The UI review; the `system/` doc and the scope's `where` column.

## Notes

- **The typed text** shows under a read row when its numbers (the runs of digits) aren't the title's: `Ин 3:16-16` read as `Иоанна 3:16`, or a list typed in language 2's numbering. A shortened book name is the same reference, so `Ин` under `Иоанна` isn't shown, as the design's sketch has it.
- **The chapter's last verse** is named by `PassageError.sentence(chapterEndsFrom:)` in the core; the rows and the command-line tool's report both use it (`no verse 99 in Иоанна 11: the chapter ends at verse 57`). A gap inside a chapter keeps the plain sentence.
- **A candidate** the typed-in translation lacks is named by its code (`1JN`), as the sentence names it; choosing it gives that translation's `has no book` sentence.
- **↑ and ↓ are the list's own** (the system `List`), not model actions: it moves its selection and scrolls to it, and the preview follows the selection (built with E06-T05). The model has no `selectNext`/`selectPrevious`.
- **Every plain character is the list's** while it has the focus: a digit without its candidate and any letter are taken and do nothing, so the list never selects a row by typing.
- **⌫ is the list's delete command** (`.onDeleteCommand`), which is also the system's Edit ▸ Delete: both act only while the list has the focus, and the app adds no menu item of its own (a plain key bound to a menu item would remove entries while typing).
- **Editing in place** reads the text on ↩ and also when the field is left (as Finder's rename does), without taking the focus from what took it; Esc gives the text back. Text with several references keeps the first in the entry and adds the others after it, in the same undo step, the way the add field does. The caret goes after the text. An edit in progress is read before the Export sheet opens, before `New List` asks and before `Next Issue` moves; choosing a candidate of the row being edited ends the edit unread.
- **`Next Issue`** stops at every slide with a mark, a part of a cut verse included, as the preview marks them, and is offered while there is any (marked slides alone too). It gives the keys to the list for an entry, so a digit chooses at once, and to the preview for a slide. It and the Export sheet's links go to a `ListPlace` one way (`reveal`).
- **Checked once by hand,** with hand-built key events in a walk (not kept; [app](../../system/app.md#the-review-pane) lists them): digits, letters, ⌫, ↩ and Esc on the list, in a row's field and in the add field. Not driven by any test: real typing, clicks on rows and candidate buttons, a real paste into the add field, the menus' `Remove` and `Add Reference`, VoiceOver.
- **After the reviews:** a candidate's key is the SF Symbol `N.square`, none from the tenth candidate on; the reason under a row is primary; each change made in the pane is announced; a row's mark shows its number only above 1; undoing an addition selects the entry it was added after; Esc in an empty add field gives the list the focus. The field edited in place keeps the row's height; its text still starts a few points right of the title's (the field's bezel inset).
- **Hand checks for the user** (the walk's app is never active and takes no clicks): clicks on rows and on candidate buttons; a real paste of several lines into the add field; the menus' on and off states (`Add Reference`, `Next Issue`, Edit ▸ `Delete`) in the active app, also with the Export sheet open; VoiceOver on the rows, the candidate buttons and the announcements; holding a letter key down on the list (only key-down presses are the list's: a repeat may reach the list's type-select); the selected row's colors on the accent selection in the active window; clicking a slide while a row is edited (the edit is read and the preview keeps the focus).
- **The UI review** (native audit 16/20, then fixed in the round above) left two things for the epic's polish pass: the text of a row edited in place sits a little to the right of where it was, and the heights of rows with a long sentence. The screenshots test now fails with a sentence instead of hanging, and the walk waits until the window's layout holds still before each picture.
