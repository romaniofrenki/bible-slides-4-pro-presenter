---
name: Bible Slides
description: A native macOS tool that turns a pasted list of Bible references into a ProPresenter presentation.
# Values are points (pt), written as px for the DESIGN.md format. One px here is one point.
# No `colors` and no `typography` group: the app uses only system semantic colors and system
# text styles, which have no fixed value. They are named in the body, as the code names them.
spacing:
  window-edge: "20px"
  stack: "12px"
  control-gap: "20px"
  flow-row-gap: "10px"
  pair: "8px"
  pair-tight: "6px"
  line-gap: "4px"
  row-line-gap: "2px"
  group-gap: "24px"
rounded:
  text-area: "6px"
  bar: "8px"
components:
  problem-bar:
    rounded: "{rounded.bar}"
    padding: "12px"
  problem-bar-edge-to-edge:
    padding: "12px 20px"
  paste-area:
    rounded: "{rounded.text-area}"
    padding: "8px 6px"
  warning-mark:
    width: "18px"
---

# Design System: Bible Slides

This file records the design system as built in `Sources/BibleSlidesUI/`. The app is SwiftUI with AppKit where SwiftUI falls short. There is no CSS: tokens are the SwiftUI and AppKit names the code uses. What each screen does is in [docs/system/app.md](docs/system/app.md); the screens still to build are in [docs/designs/app.md](docs/designs/app.md#screens).

Each new screen adds its components here, in the same change as its code.

## Overview

One window for one job: the operator prepares the slides alone, shortly before a service. The window looks and behaves like macOS itself. Scanning, keyboard speed and system conventions come before expression.

**Key Characteristics:**

- System font, system controls, system colors. Light and dark mode come from the system.
- One window, a standard toolbar, an inspector, the menu bar with a shortcut for every action.
- No decoration. No animation of the app's own. Nothing hidden behind a hover.
- State is said in words and marks, never by color alone.

**Built so far:** the window's shell (toolbar, menus, inspector), the Paste screen in full, the workspace as a skeleton. The Review and Preview panes are placeholders that later tickets replace; their rows and group headers are not canon yet.

## Colors

System semantic colors only. Every color below adapts to light and dark mode and to the system's contrast settings. No hex value is defined anywhere in the UI code.

### Neutral

- **Primary text** (the default foreground; `NSColor.textColor` in the text view): everything the operator reads first. Also the problem bar's `Looked for …` line: `.secondary` is too faint on the yellow tint.
- **`.secondary`**: text that repeats or supports something else: the `⌘↩` hint, the placeholder example, empty texts, counts (`4 slides`), the reason under a row, the theme-reading line, the check mark of a read entry.
- **`.tertiary`**: the `⌘↩` hint while its button is off. Nothing else.
- **`NSColor.textBackgroundColor`**: the paste area and the Preview pane.
- **`.separator`**: the paste area's 1 pt border. `Divider()` between stacked regions.
- **Window and inspector backgrounds**: the system's. Never set.

### Signal

- **`Color.orange` with `.white`**: the warning mark only (see Components).
- **`Color.yellow` at 14% opacity**: the problem bar's fill. At 55% opacity: the inset bar's 1 pt border.
- **`NSColor.keyboardFocusIndicatorColor`**: the paste area's 3 pt border while a file is dragged over the screen.
- **The accent color**: only where the system puts it (the prominent button, the selection, switches).

### Data

- **A group's dot** takes its color from the deck (the group's color in the output file), as sRGB. It is data, not a UI color, and is hidden from VoiceOver; the group's name stands next to it.

### Named Rules

**The System Color Rule.** A new color is a system semantic color or it is data from the deck. No literal RGB in a view.

**The Repeated Text Rule.** `.secondary` marks text that is said elsewhere or supports the line above. Text the operator must act on stays primary.

**The Words First Rule.** Every colored signal has words or a named mark beside it.

## Typography

**Font:** the system font, through text styles. No font name, size or weight is set in a view.

### Hierarchy

- **`.headline`**: a screen's or a group's heading (`Paste the list of references`, a group's name). Form section headers (`Translations`, `Slides`) get theirs from the grouped form.
- **`.body`** (the default; `NSFont.preferredFont(forTextStyle: .body)` in the text view): all other text, the pasted list, labels, sentences.
- **`.callout`**: a second line under a body line: the bar's `Looked for …`, the reason under a row, slide labels.
- **`.monospacedDigit()`**: on counts that stack in a column (`1 slide`, `4 slides`).

### Words

- **Form labels: sentence case.** `Verses per slide`, `List numbered as`, `Verse numbers`, `Reference follows the text`.
- **Buttons, menu items, picker choices: title case.** `Read the List`, `As Many as Fit`, `This Slide's Verses`, `Open List…`.
- **An item that opens a panel or sheet ends with `…`** (the one character, not three dots): `Export…`, `Choose Theme File…`.
- **Headings and placeholders: sentence case.** `Paste the list of references`, `Add a reference…`.
- **A sentence that reports a problem** names the thing, has no full stop, and uses straight quotes: `Can't find the theme file "Theme"`, `The file "Notes.rtf" isn't plain text: paste the list instead`, `No book called "Нечто"`.
- **Empty texts and dialog messages** are full sentences with a full stop: `Nothing planned yet.`, `The list is empty. Add a reference below.`, `The current list will be cleared.`
- **Tooltips** say the action and its shortcut: `Start a new list (⌘N)`.
- **Counts** are worded by the model: `1 slide`, `2 slides`, `1 needs attention`, `2 need attention`.
- **Views compute no text.** Every string a rule decides comes from `AppModel` (`Model/ScreenText.swift`). Error sentences are written where the error is defined, in the core or the format module.

## Layout

All values in points.

- **Window:** one `Window` scene. Default 1280 × 800, smallest 1000 × 700 (content 1000 × 648 under a 52 pt toolbar). `.windowResizability(.contentMinSize)`.
- **Content:** at least 640 wide, so it fits beside the inspector at the smallest window.
- **Inspector:** `.inspector`, 360 to 420 wide, opens at 360. Its longest row fits whole at 360.
- **Workspace:** `HSplitView`. Review 300 to 560 wide, opens at 300. Preview at least 340, takes the rest.
- **Edge:** 20 between a pane's edge and its content (`.padding(20)`).
- **Stack:** 12 between the regions of a screen (`VStack(spacing: 12)`).
- **Controls in a row:** 20 between labeled controls. A row that can run out of width uses `FlowLayout` (20 across, 10 between rows) and wraps; it never clips or shrinks a control.
- **Pairs:** 8 between a mark and its text in the problem bar and the rows, between the key hint and its button, between a spinner and its text. 6 in the notice line and the toolbar's count.
- **Lines:** 4 between the bar's sentence and its detail; 2 between a row's text and its reason.
- **Alignment:** a row of controls sits on `.lastTextBaseline`; a mark and its text on `.firstTextBaseline`. The settings row starts at the paste area's leading edge and the button ends at its trailing edge.
- **Mark column:** every mark in a row is 18 wide, a blank one included, so texts start at the same x.

**The Wrap Rule.** A row of controls wraps at the smallest window and beside the inspector. Check it in the `-smallest` picture. Don't use `ViewThatFits` there: beside the inspector it looped the window's layout.

## Elevation & Depth

Flat. No shadow, material or blur is set by the app. Depth is the system's: the toolbar, the inspector, sheets and dialogs. Regions are separated by `Divider()` and by the panes' system backgrounds.

## Shapes

- The system's control shapes, unchanged.
- Two drawn rectangles only: the paste area (6 radius, 1 pt `.separator` border) and the inset problem bar (8 radius, 1 pt border).
- A group's dot: a 10 pt circle.
- Icons are SF Symbols by name. No custom drawing.

## Components

### Toolbar

- `.windowToolbarStyle(.unified(showsTitle: false))`. The window keeps its name for the Window menu.
- Leading (`.navigation`): `New List`, `Add`. Middle (`.principal`): the warning mark, the attention count in primary text, `Next Issue`; shown only while an entry needs attention. Trailing (`.automatic`, after a `Spacer` item): `Inspector`, `Export…`.
- Each button shows its name and its SF Symbol (`.labelStyle(.titleAndIcon)` on the button, so the style doesn't reach the panes) and has a `.help` with its shortcut.
- The toolbar is attached outside `.inspector`, so the trailing items stay at the window's edge.
- An action not built yet is in place and disabled, in the toolbar and in the menu.

### Menus (`AppCommands`)

- Every toolbar action has a menu item with a shortcut: `New List` ⌘N, `Open List…` ⌘O, `Export…` ⌘E, `Read the List` ⌘↩, `Add` ⌘L, `Next Issue` ⌘', `Show Inspector` / `Hide Inspector` ⌥⌘I. Undo and Redo are the system's.
- Shortcuts use a modifier. Plain keys (space, ⌫, arrows, digits) act only in the pane that has the focus, never as menu shortcuts.

### Problem bar (`ProblemBar`)

Why nothing can be planned. Not a dialog: the rest of the window stays usable.

- **Content:** `WarningMark(label: "Problem")`, the sentence in body text, an optional detail line (`.callout`, primary color, one line, truncated in the middle, selectable, the whole text as its `.help`), and at the trailing edge an optional default bordered button (`Choose Theme File…`).
- **Inset** (on Paste): 12 padding, yellow fill, 8 radius, 1 pt yellow border.
- **Edge to edge** (`edgeToEdge: true`, across the top of a pane): 20 horizontal and 12 vertical padding, yellow fill, a `Divider()` under it. Its content lines up with the pane's 20 pt edge.
- **Accessibility:** a container (`.accessibilityElement(children: .contain)`); the mark reads `Problem`.

### Warning mark (`WarningMark`)

- `exclamationmark.triangle.fill`, `.symbolRenderingMode(.palette)`, `.foregroundStyle(.white, .orange)`: an orange triangle with a white `!`.
- Always in an 18 pt frame (`WarningMark.width`). Other marks in the same column use that width.
- Always has an accessibility label; the default is `Needs attention`. Pass a label that fits the place (`Problem`, `File not taken`).
- The only warning sign in the app. Don't draw another.

### Notice line

Why one action wasn't done, next to where it happened (`pasteNotice` under the paste area).

- `HStack(alignment: .firstTextBaseline, spacing: 6)`: a `WarningMark` with its own label, then the sentence in body text.
- No background, no border, no button.
- Announced to VoiceOver every time it is set, the same sentence again included (`AccessibilityNotification.Announcement`, driven by a counter in the model).
- Cleared by the next edit or the next attempt.

### Settings controls (`ListSettingsControls`)

- The one set of controls over the list's settings, with their labels and choices. It gives the controls without a container; each place lays them out.
- `Picker` and `Toggle` at their default style and size. The labeled picker is a pop-up button in a row; in the grouped form the system draws it as a form row and the toggle as a switch.
- Used twice: the Paste screen's row and the inspector's form. Both bind to the same model, so a change in one shows in the other.
- A control that only sometimes applies (`List numbered as`) appears and goes; it carries a `.help` that explains it.
- A new setting is added here, as a new `Rows` option, not as a control in a view.

### Settings row (Paste)

- `HStack(alignment: .lastTextBaseline, spacing: 20)`: a `FlowLayout` of settings controls, a `Spacer`, then the primary action at the trailing edge.
- The primary action: `Read the List`, `.buttonStyle(.borderedProminent)`, regular size, with `⌘↩` as text before it (`.secondary`; `.tertiary` while the button is off; hidden from VoiceOver, the button's `.help` says it).
- One prominent button per screen.
- While the theme is read: a small `ProgressView` and the reading sentence in `.secondary`, before the hint.

### Inspector form (`InspectorView`)

- `Form` with `.formStyle(.grouped)` and titled `Section`s (`Translations`, `Slides`). Rows are settings controls.
- No custom row, padding or background. A new group of settings is a new `Section`.

### Paste area (`PasteTextArea`)

- The system's plain `NSTextView` in its scroll view, body text style, scrollers hidden until needed. Spelling correction and all substitutions are off: references aren't words.
- Text inset 6 × 8. Background `textBackgroundColor`, 6 radius, 1 pt `.separator` border.
- **Focus:** the caret alone. No focus ring. It takes the caret when the screen appears.
- **Placeholder:** the example `Ин 3:16; Притчи 9:1-6` in `.secondary`, in line with the text, only while the area is empty; hidden from VoiceOver.
- **Keyboard:** Tab and Shift-Tab leave the area for the next and previous control.
- **Drop:** a file dropped anywhere on the screen fills the area. While a file is over the screen the border is `keyboardFocusIndicatorColor`, 3 pt.
- **Accessibility:** label `List of references`, help `For example: ` and the example.

### Empty text

- One sentence from the model, `.secondary`, centered in the pane, 20 padding. No icon, no button.

### Confirmation

- The system's `.confirmationDialog`: a question as the title, one sentence as the message, the destructive button named after the action (`New List`), `Cancel`.

### Accessibility, for every component

- Every control has a name VoiceOver reads. A view built from AppKit sets its label itself.
- A mark has a label. A decoration that repeats nearby text is hidden (`.accessibilityHidden(true)`).
- A row of mark, text and count reads as one element (`.accessibilityElement(children: .combine)`).
- A notice that appears away from the action that caused it is announced.

## Do's and Don'ts

### Do:

- **Do** use system controls at their default size and style.
- **Do** use text styles (`.headline`, `.body`, `.callout`) and system semantic colors by name.
- **Do** give every action a menu item with a shortcut, and say the shortcut in the toolbar button's `.help`.
- **Do** reuse `WarningMark`, `ProblemBar`, `ListSettingsControls` and `FlowLayout` before writing a new view.
- **Do** keep 20 at a pane's edge, 12 between a screen's regions, 20 between labeled controls in a row.
- **Do** let a row of controls wrap at 1000 × 700 and beside the inspector.
- **Do** take every shown string from the model.

### Don't:

- **Don't** animate for its own sake. The app sets no animation or transition; the system's (the inspector sliding in, sheets) are enough.
- **Don't** draw a custom control or restyle a system one.
- **Don't** add decoration: no gradients, shadows, illustrations, badges or tinted panels. The yellow problem bar is the only tinted surface.
- **Don't** mix control sizes among the controls of one row.
- **Don't** write a literal color, font name or font size in a view.
- **Don't** signal with color alone.
- **Don't** bind a plain key as a menu shortcut.
- **Don't** put a full stop after a problem sentence or use curly quotes in one.

## Adding a screen

1. Build it from the components above. Add a new component only when none fits, and record it in Components in the same change.
2. Name its regions with `.screenRegion("name")` (the screen, and each part a reviewer must find: `review.row.<n>`).
3. Add its states to the screenshots walk (`Sources/BibleSlidesUI/Screenshots/ScreenshotWalk.swift`): every state the operator can reach, the empty and the problem states included. Run `BibleSlides --screenshots <folder>` and look at each picture with its `.regions.json`.
4. Take each new state in light and in dark mode.
5. Take the densest state at the smallest window (1000 × 700), with the inspector open if it can be. Nothing clips, nothing overlaps, rows wrap.
6. Check every control's VoiceOver name, every mark's label, and that each notice is announced.
7. Check the keyboard: each action has a menu item and a shortcut, Tab reaches each control, plain keys act only in the focused pane.
8. Check the words against Typography › Words.
9. Update [docs/system/app.md](docs/system/app.md): the screen, the picture table and the menu table.
