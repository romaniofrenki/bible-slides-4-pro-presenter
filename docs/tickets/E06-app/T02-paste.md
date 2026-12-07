---
status: in-progress
depends_on: [E06-T01]
---

# E06-T02: The Paste screen

Get the list in with one paste and one key.

Covers: — (the first screen of the app)

## Acceptance

- [x] The screen is as the [design](../../designs/app.md#1-paste) says: the text area with the caret in it and its placeholder, the two translations (the second defaulting to none), the splitting mode, and `Read the List` (⌘↩), which is off while the text is empty.
- [x] The choice of which translation the list is typed in appears only when the two chosen translations number verses differently.
- [x] The settings are one set of controls over the model's settings, shown here and in the inspector (⌥⌘I), which also holds the reference text mode, verse numbers and whether the reference box follows the text. A change in either place shows in the other, replans the list, and can be undone.
- [x] Nothing is planned while text is typed; reading the list opens the workspace with one entry per reference, in order. `New List` (⌘N) comes back to an empty Paste screen after asking, when the list has entries.
- [x] A text file dropped on the window fills the text area.
- [x] A theme that can't be found shows which file was looked for and `Choose Theme File…`, on the screen itself.
- [x] The screen's logic is in the state model and tested there; the screenshots option writes this screen empty, filled, and with the missing-theme state.
- [ ] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes.

## Sub-tickets

- [x] The screen and its states.
- [x] Reading the list and coming back; the dropped file.
- [ ] The UI review; the `system/` doc.

## Notes

- **Settings on Paste are no undo step.** Before any list there is nothing to undo into, and reading the list clears the undo history anyway, so a change of the settings on Paste is remembered and replans but makes no step. In the workspace each change is a step, as the acceptance asks.
- **The translation choices load every bundled translation once,** with the first plan, for their names (both are read at launch, off the main actor). A translation that can't be loaded is left out of the choices and not tried again.
- **Choosing the same translation for both languages** leaves language 2 at none; a typed-in translation that is no longer chosen goes back to language 1.
- **The text area is the system text view in a small wrapper,** not `TextEditor`: the system text view takes a dragged file itself and types its path, so the wrapper hands the file to the model instead. Its font is the system font at 14 pt.
- **A dropped file** is read only when it is at most 1 MB and is UTF-8 (with or without its byte order mark) or UTF-16 with its mark; otherwise the text stays and one sentence under it says why.
- **The settings row wraps** in a narrow window or beside the inspector. `ViewThatFits` was tried first: with the inspector open on Paste in a 1000-pt window it looped the window's layout until AppKit stopped the app. The inspector now opens at 340 pt, so a translation's full name fits; at 280 it is shortened, as a pop-up button does.
- **The mode's labels** stay `Join While They Fit` and `One Verse per Slide`, as built in E06-T01, in title case like the other pop-up items.
- **Not tested here:** a real drag from Finder, ⌘↩ with the caret in the text area, and the default button's look in a key window (the pictures are of a window that is never key). They need a person at the Mac.
