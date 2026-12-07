---
status: todo
depends_on: [E06-T01]
---

# E06-T02: The Paste screen

Get the list in with one paste and one key.

Covers: — (the first screen of the app)

## Acceptance

- [ ] The screen is as the [design](../../designs/app.md#1-paste) says: the text area with the caret in it and its placeholder, the two translations (the second defaulting to none), the splitting mode, and `Read the List` (⌘↩), which is off while the text is empty.
- [ ] The choice of which translation the list is typed in appears only when the two chosen translations number verses differently.
- [ ] Nothing is planned while text is typed; reading the list opens the workspace with one entry per reference, in order. `New List` (⌘N) comes back to an empty Paste screen after asking, when the list has entries.
- [ ] A text file dropped on the window fills the text area.
- [ ] A theme that can't be found shows which file was looked for and `Choose Theme File…`, on the screen itself.
- [ ] The screen's logic is in the state model and tested there; the screenshots option writes this screen empty, filled, and with the missing-theme state.
- [ ] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes.

## Sub-tickets

- [ ] The screen and its states.
- [ ] Reading the list and coming back; the dropped file.
- [ ] The UI review; the `system/` doc.

## Notes
