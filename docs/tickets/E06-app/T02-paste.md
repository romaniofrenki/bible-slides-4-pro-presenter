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
- [x] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes.

## Sub-tickets

- [x] The screen and its states.
- [x] Reading the list and coming back; the dropped file.
- [x] The UI review; the `system/` doc.

## Notes

- **Settings on Paste are no undo step.** Before any list there is nothing to undo into, and reading the list clears the undo history anyway, so a change of the settings on Paste is remembered and replans but makes no step. In the workspace each change is a step, as the acceptance asks.
- **The translation choices are known from the start,** without loading a text: `BundledTranslations.names` gives each bundled name (a test checks each is the file's own). So the pickers never show a selection without choices, and each pop-up has its width from the first instant. A translation is loaded when first chosen and kept; a chosen one that can't be loaded stays chosen, and the problem bar says why.
- **Choosing the same translation for both languages** leaves language 2 at none; a typed-in translation that is no longer chosen goes back to language 1.
- **The text area is the system text view in a small wrapper,** not `TextEditor`: the system text view takes a dragged file itself and types its path, so the wrapper hands the file to the model instead. Its font is the body text style. Tab and Shift-Tab leave it, with a fallback to its own next or previous valid key view; with the system's Keyboard navigation off, Tab moves only between text fields.
- **A dropped file** is read only when it is at most 1 MB and is UTF-8 (with or without its byte order mark) or UTF-16 with its mark; otherwise the text stays and one sentence under it says why, announced to VoiceOver on every refusal. The sentences name the file, in straight quotes, without a full stop. A word processor's document or a PDF (`.rtf`, `.rtfd`, `.doc`, `.docx`, `.pdf`, or text starting with `{\rtf`) gets `The file "x" isn't plain text: paste the list instead`; a link is followed; a web link dropped on the window is ignored. `Open List…` (⌘O, on Paste) takes any file and feeds the same path.
- **The settings row wraps** in a narrow window or beside the inspector. `ViewThatFits` was tried first: with the inspector open on Paste in a 1000-pt window it looped the window's layout until AppKit stopped the app. The inspector is 360 to 420 pt wide, so its longest row (`List numbered as` with `Синодальный перевод`) fits at the smallest window; the content's minimum is 640, and the preview pane's 340. The walk pictures Paste with the inspector at 1000 × 700 as the loop's guard.
- **The words** (decided after the UI review; the user's to change): the mode is `Verses per slide` with `As Many as Fit` and `One`; the typed-in choice is `List numbered as`. Form labels are in sentence case; choices, buttons and menu items in title case.
- **The warning mark** is an orange triangle with a white `!` (a palette): 2.1:1 against the light background and 6.6:1 in dark. The multicolor yellow was 1.4:1 in light mode; a hierarchical orange was worse (its fill 1.2:1). The system orange doesn't reach 3:1 on a light background.
- **For the user's check (E06-T07):** with Keyboard navigation on in System Settings, Tab from the text area reaches `Language 1`; Shift-Tab goes back.
- **⌘↩** is on the `Read the List` button as well as in the List menu: the window takes it before the menu, so it works with the caret in the text area (checked once with built key events). A secondary `⌘↩` beside the button shows the key.
- **⌘N on Paste** empties the text area, and ⌘Z brings the text back: no question is asked there, so undo is the way back. It is the text view's own undo, out of the model's reach, so it has no test.
- **A missing theme file** says `Can't find the theme file "Theme"` (the format module's new `notFound`); the command-line tool says it too.
- **Not tested here:** a real drag from Finder, a real ⌘↩ or Tab typed in the text area, the `Open List…` panel, VoiceOver's announcement, and the default button's look in a key window (the pictures are of a window that is never key). In the walk the app is never active and SwiftUI doesn't refresh the main menu from the model; whether the active app does (the `Show`/`Hide Inspector` title, `Open List…` off in the workspace) needs a person at the Mac.
- **The UI review** ran twice. Round 1 (native audit 16/20) found seven things to fix: Tab was trapped in the text area, the ⌘↩ key was shown nowhere on the screen, the inspector cut translation names at the smallest window, a pop-up kept a stale width, the looked-for path was too faint, a refused file was silent for VoiceOver, and the button had its own control size. Round 2 (17/20) confirmed those and added the capitalisation rule, the hint's dimming while the button is off, the warning mark's contrast, one voice for the notices, and `Open List…` taking any file. Left for the epic's polish pass: the wrapped settings row is ragged in a narrow window. Kept on purpose: the ⌘↩ hint in the system's secondary color, and the text area showing its focus by the caret alone.
