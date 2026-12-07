---
status: todo
depends_on: [E06-T05]
---

# E06-T03: The Review list

Show how each entry was read, and let the operator fix the ones that weren't read as meant.

Covers: IN-6

## Acceptance

- [ ] The list is as the [design](../../designs/app.md#2-review-in-6-the-left-side-of-the-workspace) says: one row per entry with its status, the reference as read, its slide count, an issue mark and its color; the typed text under an entry that wasn't read as typed.
- [ ] An entry that needs attention says why in one sentence. An ambiguous book offers its candidates as numbered buttons, the digit chooses one on the selected row, and choosing one fixes the entry; a verse that doesn't exist names the chapter's last verse.
- [ ] ↩ on a row edits its text in place and ↩ again reads it; the entry keeps its ID, color and breaks. The field at the foot of the list (⌘L) adds a typed reference after the selected entry, and several pasted lines add several entries. ⌫ removes the selected entry. Each of these can be undone.
- [ ] The list has no type-to-select: a digit chooses a candidate only on a selected row that shows candidates, and ⌫ and the arrows act only while the list has the focus.
- [ ] The toolbar counts the entries that need attention, and `Next Issue` (⌘') walks through them and through slides with issues.
- [ ] ↑ and ↓ move the selection, and the preview follows it.
- [ ] Every action is the state model's and is tested there; the screenshots option writes the list with a clean entry, an unread one and an ambiguous one.
- [ ] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes.
- [ ] `docs/system/` describes the Review list.

## Sub-tickets

- [ ] Rows and their states.
- [ ] Fixing in place, choosing a candidate, adding from the field.
- [ ] Issues counted and walked through; selection and the preview.
- [ ] The UI review; the `system/` doc and the scope's `where` column.

## Notes
