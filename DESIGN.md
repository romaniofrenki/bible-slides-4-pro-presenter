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
  group-header:
    padding: "8px 20px 0px 20px"
    height: "28px at least"
    to-slides: "8px"
  slide-grid:
    padding: "0px 20px"
    column-gap: "20px"
    row-gap: "12px"
    item-gap: "16px"
  slide-thumbnail:
    width: "120px to 480px, 200px at first"
    label-bar: "20px"
    rounded: "4px"
  selection-ring:
    width: "2px"
    gap: "2px"
  status-bar:
    height: "32px"
    padding: "0 20px"
    slider-width: "120px"
  sheet:
    width: "560px"
    padding: "20px"
  theme-sheet:
    width: "860px"
    padding: "20px"
  translations-sheet:
    width: "640px"
    padding: "20px"
    list-height: "440px"
  layout-picture:
    width: "300px"
    outline: "1px, a mapped box 2px"
  saved-file-icon:
    width: "64px"
  review-row:
    padding: "2px 0px"
    color-dot: "10px"
    candidate-gap: "6px"
  review-add-field:
    padding: "8px 10px"
  builder-panel:
    height: "240px at first, 160px to 420px"
    line-padding: "8px 20px"
    books-width: "240px"
  builder-book-row:
    padding: "3px 4px"
    rounded: "5px"
  number-cell:
    width: "36px"
    height: "26px"
    gap: "4px"
    rounded: "5px"
    ring: "2px, 2px outside the cell"
---

# Design System: Bible Slides

> [!NOTE]
> The new look ([E13](docs/tickets/E13-new-look/README.md), [design](docs/designs/new-look.md)) replaces this file's colour and appearance rules: the app is dark always, its surfaces come from the tokens in `Views/Look.swift`, and warnings are amber. Where this file says light and dark from the system, no hex in UI code, orange or yellow warnings, or a picture per state in light and dark, the new look wins. E13-T07 rewrites this file from the built app.

This file records the design system as built in `Sources/BibleSlidesUI/`. The app is SwiftUI with AppKit where SwiftUI falls short. There is no CSS: tokens are the SwiftUI and AppKit names the code uses. What each screen does is in [docs/system/app.md](docs/system/app.md); the screens still to build are in [docs/designs/app.md](docs/designs/app.md#screens).

Each new screen adds its components here, in the same change as its code.

## Overview

One window for one job: the operator prepares the slides alone, shortly before a service. The window looks and behaves like macOS itself. Scanning, keyboard speed and system conventions come before expression.

**Key Characteristics:**

- System font, system controls, system colors. Light and dark mode come from the system.
- One window, a standard toolbar, an inspector, the menu bar with a shortcut for every action.
- No decoration. No animation of the app's own. Nothing hidden behind a hover.
- State is said in words and marks, never by color alone.

**Built so far:** the window's shell (toolbar, menus, inspector), the Paste screen, the Preview pane with breaks by hand, the Export sheet and the theme sheet in full, the Review list and the reference builder.

## Colors

System semantic colors only. Every color below adapts to light and dark mode and to the system's contrast settings. No hex value is defined anywhere in the UI code.

### Neutral

- **Primary text** (the default foreground; `NSColor.textColor` in the text view): everything the operator reads first. Also the problem bar's `Looked for …` line: `.secondary` is too faint on the yellow tint.
- **`.secondary`**: text that repeats or supports something else: the `⌘↩` hint, the placeholder example, empty texts, counts (`4 slides`), how a row's reference was read, the theme-reading line.
- **`.tertiary`**: the `⌘↩` hint while its button is off, and a book the translation lacks in the builder. Nothing else.
- **`NSColor.textBackgroundColor`**: the paste area and the Preview pane.
- **`.separator`**: the paste area's 1 pt border. `Divider()` between stacked regions.
- **Window and inspector backgrounds**: the system's. Never set.

### Signal

- **`Color.orange` with `.white`**: the warning mark only (see Components).
- **`Color.yellow` at 14% opacity**: the problem bar's fill. At 55% opacity: the inset bar's 1 pt border.
- **`NSColor.keyboardFocusIndicatorColor`**: the paste area's 3 pt border while a file is dragged over the screen.
- **The accent color**: only where the system puts it (the prominent button, the selection, switches), and a mapped box's outline and its name plate's edge in the layout picture (the name itself is `.primary`), and the builder's selected number cells, their number in `NSColor.alternateSelectedControlTextColor`.
- **`NSColor.selectedContentBackgroundColor`** with **`alternateSelectedControlTextColor`**: the builder's highlighted book row, the item the keys act on, as a list's selection looks.
- **`NSColor.keyboardFocusIndicatorColor`**: also the 2 pt ring of the builder's highlighted number cell.
- **`.quaternary`**: the fill of a number cell that isn't selected.
- **`Color.red`** (the system red): the overflow's icon in the app's chrome (under a slide, in a header, on a row).
- **`NSColor.systemGray`**: on the slide shown large, the marks between verses, the cursor's outline while the preview hasn't the focus (the accent color while it has), and the circle of a pin that changes nothing (a pin that counts is on the accent color); the join handle's circle in the grid. It reads on the slide's black and on the pane in both modes.

### Data

- **A group's color** comes from the deck (the group's color in the output file), as sRGB: the color well's swatch, the 3 pt bar under each of its thumbnails and the 10 pt dot on its entry's row. It is data, not a UI color: the well says its name (`colorName`) to VoiceOver, and the group's name stands next to it.
- **The slide's colors** (`Preview/SlidePaint.swift`) are what ProPresenter shows, not UI colors: the slide's black (`#000000`, behind a transparent slide); the overflow's outline, `#FF3B30` (the system red's light value, fixed so the picture is the same in light and dark), 2 pt wide in the picture's points, just around the box and kept on the slide; the lines that won't show, drawn at 40% opacity. The picture has a 1 pt `.separator` edge around it, so an empty slide shows on a dark pane.

### Named Rules

**The System Color Rule.** A new color is a system semantic color or it is data from the deck. No literal RGB in a view.

**The Repeated Text Rule.** `.secondary` marks text that is said elsewhere or supports the line above. Text the operator must act on stays primary.

**The Words First Rule.** Every colored signal has words or a named mark beside it.

## Typography

**Font:** the system font, through text styles. No font name, size or weight is set in a view.

### Hierarchy

- **`.headline`**: a screen's or a group's heading (`Paste the list of references`, a group's name). Form section headers (`Translations`, `Slides`) get theirs from the grouped form.
- **`.body`** (the default; `NSFont.preferredFont(forTextStyle: .body)` in the text view): all other text, the pasted list, labels, sentences.
- **`.callout`**: a second line under a body line: the bar's `Looked for …`, the reason (primary: it is what to act on; amber in a Review row) and how a row's reference was read, a slide's label under its thumbnail, a group header's marks line, the marks in words under the large slide.
- **`.caption`**: only a slot's name on its plate inside the layout picture, where a box may be a single line high.
- **`.monospacedDigit()`**: on counts that stack in a column (`1 slide`, `4 slides`).

### Words

- **Form labels: sentence case.** `Verses per slide`, `Typed in`, `Verse numbers`, `Translation name`, `Reference follows the text`.
- **Buttons, menu items, picker choices: title case.** `Read the List`, `As Many as Fit`, `This Slide's Verses`, `Open List…`.
- **An item that opens a panel or sheet ends with `…`** (the one character, not three dots): `Export…`, `Choose Theme File…`.
- **Headings and placeholders: sentence case.** `Paste the list of references`, `Add a reference`.
- **A sentence that reports a problem** names the thing, has no full stop, and uses straight quotes: `Can't find the theme file "Theme"`, `The file "Notes.rtf" isn't plain text: paste the list instead`, `No book called "Нечто"`.
- **Empty texts and dialog messages** are full sentences with a full stop: `Nothing planned yet.`, `The list is empty. Add a reference below.`, `The current list will be cleared.`
- **Tooltips** say the action and its shortcut: `Start a new list (⌘N)`.
- **Counts** are worded by the model: `1 slide`, `2 slides`, `1 issue`, `2 issues`, `1 slide overflows`, `2 slides are a tight fit`, `3 slides hold a part of a verse`, `1 slide has a verse without a counterpart`.
- **A mark names its box:** `Language 2 verse box: no counterpart`, `Verse box: overflow, 2 lines hidden`.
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
- **Lines:** 4 between the bar's sentence and its detail; 2 between a row's text and its reason; 4 more above a row's candidate buttons.
- **Alignment:** a row of controls sits on `.lastTextBaseline`; a mark and its text on `.firstTextBaseline`. The settings row starts at the paste area's leading edge and the button ends at its trailing edge.
- **Mark column:** every mark in a row is 18 wide, a blank one included, so texts start at the same x.
- **Builder:** under the workspace's split view, full width, 240 high at first, its top edge dragged between 160 and 420. The line 20 in, 8 above and below; a `Divider()`; then the books (240 wide), a `Divider()`, the chapters and a `Divider()` and the verses, the two grids sharing the rest. Each column: its name 12 in and 8 from the top, a `Divider()` 4 under it (a row scrolled under the name is cut by that line), then its scroll area with 4 above its first row; the grids 8 in, 4 between cells.

- **Preview:** a group header's 12 above it, 12 between it and its slides, 24 between a group's last row and the next header. Thumbnails 20 apart across (the join handle's 18 fits in the gap, off every slide's text), 20 between rows (so a color bar isn't read as the next row's top). A thumbnail is never wider than the pane less its 20 pt edges.

**The Wrap Rule.** A row of controls wraps at the smallest window and beside the inspector. Check it in the `-smallest` picture. Don't use `ViewThatFits` there: beside the inspector it looped the window's layout.

## Elevation & Depth

Flat. No shadow, material or blur is set by the app. Depth is the system's: the toolbar, the inspector, sheets and dialogs. Regions are separated by `Divider()` and by the panes' system backgrounds.

## Shapes

- The system's control shapes, unchanged.
- Drawn shapes, only these: the paste area (6 radius, 1 pt `.separator` border), the inset problem bar (8 radius, 1 pt border), and in the preview the thumbnail's 1 pt `.separator` edge, the selection ring, a group header's tinted capsule, the no-slides strip's dashed edge, and on the slide shown large a mark between verses (a 2 pt line) and the cursor's outline (2 pt, 3 radius, one shape round the verse's lines: a step where the lines' widths change, one shape a box it is in).
- The color well's swatch: a 14 pt circle with a 1 pt `.separator` edge.
- The selection ring: a rounded rectangle 2 pt wide, 2 pt outside the thumbnail (its picture and label bar), white while the preview has the focus.
- Icons are SF Symbols by name. No custom drawing.

## Components

### Toolbar

- `.windowToolbarStyle(.unified(showsTitle: false))`. The window keeps its name for the Window menu.
- Capsule groups, the system's (E13): one `ToolbarItemGroup` per capsule, a fixed `ToolbarSpacer` between two (macOS 26 and later). Leading (`.navigation`): `New List` | `Add Reference`, then `Undo` (`arrow.uturn.backward`) | `Redo` (`arrow.uturn.forward`). `Undo` and `Redo` take the step Edit ▸ Undo and Redo take, so the two never disagree; each is on while there is a step to take and no sheet is open. Middle (`.principal`): the amber issue capsule (`amberFill`, `amberEdge` edge, amber words; the system's shared capsule hidden behind it): the warning mark (hidden from VoiceOver: the count says it), the issue count and `Next Issue` (`arrow.down`, the mockup's arrow), while there is an issue (an entry that needs attention, a slide that overflows or has a verse without a counterpart; a tight fit and a part of a verse aren't issues). Trailing (`.automatic`, after a flexible space: `ToolbarSpacer(.flexible)` from macOS 26, a `Spacer` item before): `Inspector` (a button-style toggle, on while the column is open), then `Export…`, the one `.borderedProminent` capsule.
- Each button shows its name and its SF Symbol (`.labelStyle(.titleAndIcon)` on the button, so the style doesn't reach the panes) and has a `.help` with its shortcut.
- The toolbar is attached outside `.inspector`, so the trailing items stay at the window's edge.
- An action not built yet is in place and disabled, in the toolbar and in the menu.

### Menus (`AppCommands`)

- The app menu holds `Theme…` ⇧⌘T and `Translations…` ⌥⌘L after `Settings`: the theme sheet and the Translations sheet.
- Every toolbar action has a menu item with a shortcut: `New List` ⌘N, `Open List…` ⌘O, `Export…` ⌘E, `Read the List` ⌘↩, `Add Reference` ⌘L (the same name as the toolbar's, so VoiceOver tells it from the add field's `Add` button), `Next Issue` ⌘', `Show Inspector` / `Hide Inspector` ⌥⌘I, `Larger Slides` ⌘+ (⌘= too), `Smaller Slides` ⌘−, `Show Slide Large` / `Show All Slides` ⌘Y, the `Slide` menu's four breaks by hand ⌥⌘B, ⌥⌘J, ⌥⌘A, ⌥⌘⌫ (their plain keys act only in the large view). `Entry` ▸ `Move Up` ⌥⌘↑ and `Move Down` ⌥⌘↓ move the selected entry; `Entry` ▸ `Edit Reference` has no shortcut (↩ stays the list's) and `Entry` ▸ `Delete` shows ⌘⌫ while the list has the keys; `Entry` ▸ `Clear Breaks` has no shortcut. The row's context menu holds `Edit Reference` and `Delete` too. Edit ▸ `Undo` ⌘Z and `Redo` ⇧⌘Z are the system's items; the toolbar's `Undo` and `Redo` take the same step.
- Shortcuts use a modifier. Plain keys (space, ⌫, arrows, digits) act only in the pane that has the focus, never as menu shortcuts. So the Review list removes an entry with the system's Edit ▸ Delete (`.onDeleteCommand`): ⌫ and the menu item act only while the list has the focus. The app's own `Delete` is in the `Entry` menu (⌘⌫, shown only while the list has the focus, so it never takes ⌘⌫ from a field) and in a row's context menu.

### Problem bar (`ProblemBar`)

Why nothing can be planned. Not a dialog: the rest of the window stays usable.

- **Content:** `WarningMark(label: "Problem")`, the sentence in body text, an optional detail line (`.callout`, primary color, one line, truncated in the middle, selectable, the whole text as its `.help`), and at the trailing edge an optional default bordered button (`Choose Theme File…`, or `Edit Mapping…` when the preset in use doesn't fit the theme).
- **Inset** (on Paste): 12 padding, yellow fill, 8 radius, 1 pt yellow border.
- **Edge to edge** (`edgeToEdge: true`, across the top of a pane): 20 horizontal and 12 vertical padding, yellow fill, a `Divider()` under it. Its content lines up with the pane's 20 pt edge.
- **Accessibility:** a container (`.accessibilityElement(children: .contain)`); the mark reads `Problem`; the sentence is announced (`AccessibilityNotification.Announcement`) when the bar appears and whenever the sentence changes.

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
- The mode picker's label is `Verses per slide` on Paste and `Splitting` in the inspector (`modeLabel`): its longest choice, `As Many as Fit`, must fit whole beside its label at 360 pt (checked in `38b-inspector-list-mode`); `Splitting` is also the label of the entry's own picker below it.
- Used in three places: the Paste screen's row, the inspector's form and (`.typedIn` only) the add field's bar. `Typed in` is never in the inspector: it decides what is typed in the add field, so it stands there. Both bind to the same model, so a change in one shows in the other.
- A control that only sometimes applies (`Typed in`) appears and goes; it carries a `.help` that explains it.
- A new setting is added here, as a new `Rows` option, not as a control in a view.

### Settings row (Paste)

- `HStack(alignment: .lastTextBaseline, spacing: 20)`: a `FlowLayout` of settings controls, a `Spacer`, then the primary action at the trailing edge.
- The primary action: `Read the List`, `.buttonStyle(.borderedProminent)`, regular size, with `⌘↩` as text before it (`.secondary`; `.tertiary` while the button is off; hidden from VoiceOver, the button's `.help` says it).
- One prominent button per screen.
- While the theme is read: a small `ProgressView` and the reading sentence in `.secondary`, before the hint.

### Inspector form (`InspectorView`)

- `Form` with `.formStyle(.grouped)` and titled `Section`s (`Theme`, `Translations`, `Slides`, and while an entry is selected one titled with its reference). Rows are settings controls.
- The `Translations` section's two pickers list their choices in `Section`s named `Bundled`, `ProPresenter`, `Imported` and `Online` (a group with none is left out; `Online` by language, then name, as the Translations sheet lists it, with no headings inside the menu), and a plain `Translations…` button follows them, as `Clear Breaks` does: it opens the Translations sheet.
- The `Theme` section's one row: the theme's name as its title, the presets in use as its subtitle (`One language: …` and `Two languages: …`, each saying when the chosen preset fell back) (the grouped form draws the second `Text` of a label in `.secondary`), and `Theme…` at the trailing edge.
- The selected entry's section holds `EntryModePicker` (`Splitting`: `List Default`, a divider, the three modes), `Color` (the group header's color well in a `LabeledContent`) and `Clear Breaks` (a plain button, off while there is nothing to clear). The same picker, titled `Splitting`, is in the row's context menu and the `Entry` menu. The label is short on purpose: beside it the third mode's name must fit at 360 pt.
- No custom row, padding or background. A new group of settings is a new `Section`.

### Paste area (`PasteTextArea`)

- The system's plain `NSTextView` in its scroll view, body text style, scrollers hidden until needed. Spelling correction and all substitutions are off: references aren't words.
- Text inset 6 × 8. Background `textBackgroundColor`, 6 radius, 1 pt `.separator` border.
- **Focus:** the caret alone. No focus ring. It takes the caret when the screen appears.
- **Placeholder:** the example `Ин 3:16; Притчи 9:1-6` in `.secondary`, in line with the text, only while the area is empty; hidden from VoiceOver.
- **Keyboard:** Tab and Shift-Tab leave the area for the next and previous control.
- **Drop:** a file dropped anywhere on the screen fills the area. While a file is over the screen the border is `keyboardFocusIndicatorColor`, 3 pt.
- **Accessibility:** label `List of references`, help `For example: ` and the example.

### Review row (`ReviewRowView`)

- A library column's row (E13): `HStack(alignment: .firstTextBaseline, spacing: 8)` in a system `List` row with the system selection and no separators, 6 above and below: the status mark in the 18 pt mark column; the reference as typed (body semibold, always one line, whole while the column holds it) and after it the slide marks (`MarkCountsView`: an icon and a number per kind); a `Spacer`; at the trailing edge the slide count (`.subheadline`, `.tertiary`, `.monospacedDigit()`, never truncated) or `Issue`. The typed text and its marks (the slide marks, the pin count) share the first line while they fit the column (`ViewThatFits`); when they don't, the text stays whole on the first line and the marks go to the second, after the mode line or alone. Only a text wider than the column alone is cut, in its middle, with the whole text as its help.
- Under the typed text, 2 apart, in `.callout`: how it was read, in language 1's book name, when that isn't the typed text (`.secondary`, one line), the entry's own splitting mode when it differs from the list's (`one verse per slide`, `.secondary`: it repeats a setting), and why the entry needs attention (amber: it is what to act on) (a problem sentence: `No book called "Нечто"`, `No verse 40 in Иоанна 3: the chapter ends at verse 36`).
- **States:** read (the group's color as a 12 pt square with 3 pt corners, labeled `Was read`; the slide count); needs attention (the `WarningMark`, the sentence in amber, `Issue` in amber semibold at the trailing edge, hidden from VoiceOver; the row's ground `amberFill` with an `amberEdge` line and 8 corners, inside the row's insets); nothing planned (a blank mark column, the typed text alone); ambiguous (needs attention, and its candidate buttons); unknown book with suggestions (needs attention, the sentence `No book called "…". Did you mean:` and below it the candidate buttons, numbered; without suggestions the sentence alone); edited (the typed text is an entry field).
- **Heading:** `Review` (`.headline`) and the count (`5 references`, `.subheadline`, `.tertiary`) at its trailing edge, 36 high, 16 in, over a `rule` line.
- **Candidate buttons:** the system's bordered button at the small control size, the row's own controls, 6 apart in a `FlowLayout` (6 between rows), 4 under the sentence. The label is the key as the SF Symbol `N.square` (`keySymbol`, from the model; none from the tenth on, which no digit chooses), in primary, hidden from VoiceOver, then the book's name (`[1] Иоанна`). VoiceOver name `Read it as Иоанна`, hint `Press 1`; tooltip `Read it as Иоанна (1)`. The digit on the selected row does the same.
- **Marks:** each kind's icon at the small image scale, no taller than the title's line, and its number only above 1 (`rowNumber`): a bare `1` would read as part of the reference. After them the entry's breaks by hand the same way: a `pin.fill` and the number above 1, `.secondary` (`PinCount`).
- **Accessibility:** a row is one element (`.combine`); a row with candidate buttons or a field keeps them reachable (`.contain`). The list is named `List of references`; its rows reorder with the system's drag (`onMove`: the system's drag feedback, no drawing of our own) and keep VoiceOver's reorder actions. Each change made in the pane (added, changed, removed, moved) is announced (`reviewAnnouncement`, counted).
- **Editing in place:** the field takes the typed text's place with negative padding (3 above and below, 4 at the leading edge), so the row keeps its height.

### Entry field (`EntryTextField`)

- The system's text field (`NSTextField`, rounded bezel, body text style), used for the add field and for a row edited in place; the builder writes into it, as one change of the field's own, the caret after it.
- ↩ reads the text, Esc gives it up, ↑ ↓ move the builder's highlight and Tab writes it (or moves on when there is nothing to write). Pasted lines keep their line breaks. No spelling correction or substitution. The caret goes after the text when it takes the focus.
- **The add field:** at the foot of the Review list, after a `rule` line, 8 above and below and 12 at the sides; a capsule 30 high on `ground` with a `rule` edge (the accent color, 2 pt, while it has the caret), a `+` (`.secondary`, hidden from VoiceOver), then the field without its own bezel and focus ring (`isBordered: false`); placeholder `Add a reference`, VoiceOver name `Add a reference`, tooltip `Add references after the selected entry (⌘L)`; the `Add` button (bordered, capsule-shaped, large size so it stands as tall as the capsule, tooltip `Add the references after the selected entry (↩)`) stands at its trailing end, the default button while the field has text and off while it is blank. ⌘L puts the caret in it; Esc empties it, and in an empty field gives the list the focus.
- **`Typed in`:** a second line of the bar, under the field and `Add`, at the leading edge, 8 pt below the field; the label and a regular pop-up of the two translations by name, tooltip `The translation whose book names and verse numbers the list is typed in; changing it reads the list again`, VoiceOver hint `Reads the whole list again in this translation's numbering`. It is there while the two translations number verses differently, with the builder open or closed, because changing it reads the whole list again; with one language, or two numbered alike, the bar is the field and `Add` alone. It stands on a line of its own because at the column's 256 pt the field, `Add` and a labelled pop-up would crowd one line.
- **In a row:** in place of the typed text, VoiceOver name `Reference`.

### Builder panel (`BuilderPanel`, `BuilderColumns.swift`)

The reference builder along the window's bottom while an entry is fixed or added. It never takes the keyboard: the entry field keeps the caret, and the panel's rows and cells are plain buttons and views that take no focus.

- **Line:** the reference as it will be read in `.headline`, then the prompt in body text, primary (it is what to do next or what is wrong); one line, truncated in the middle.
- **Column name:** `Books`, `Chapters`, `Verses` in `.callout`, `.secondary`, hidden from VoiceOver (each column is a group of that name).
- **Book row:** a plain button: the 18 pt mark column (`checkmark` for the chosen book, labeled `Chosen`; `questionmark.circle` for each book an ambiguous name could be, labeled `Could be this book`), the name in body text. The keys' item: the selection's background, 5 radius, and its text color. A book the translation lacks: `.tertiary`, disabled. The keys' item, else the chosen book, is scrolled to the middle.
- **Number cell:** the number in body text with `.monospacedDigit()`, centered in 36 × 26, 5 radius, `.quaternary` fill; selected: the accent fill and the selected text color; the keys' item: a 2 pt ring in the keyboard focus color, 2 outside the cell. A press and release chooses; across verse cells, a drag lights them while it runs and makes the range. VoiceOver: `Verse 16`, the button trait, and `selected`.
- **Top edge:** a `Divider()` with an 8 pt grip; the up-down resize cursor over it.

### Group header (Preview)

- Pinned at the top while its slides scroll under it, on `ground` (opaque), 20 at the sides, 8 above (16 between groups), 8 to its slides.
- A capsule at least 28 high, filled with the group's color at 30 % (`Look.groupFill`) and edged with it at 70 % (`Look.groupEdge`), 6 in at the leading edge and 12 at the trailing: the color well (a 10 pt square), the reference as typed (semibold, white, a header for VoiceOver), its reading and slide count (`Иоанна 3:16-17 · 2 slides`, `.callout`, white at 82 %, truncated in the middle).
- Under the capsule, only when its slides have marks: each kind's icon and its count in words (`.callout`, `FlowLayout`, 20 across, 4 between rows), 12 in.

### No-slides strip (Preview)

- In the grid, in the place of an entry that gives no slides: 36 high, 8 radius, a 1 pt dashed `amberEdge`, 12 in: the `WarningMark`, the reference as typed (amber, semibold), its sentence (amber, truncated at its end), `No slides` (`.secondary`) at the trailing edge, all `.callout`. A plain button: a click selects the entry in the list; `amberFill` while it is selected.

### Color well (Preview)

- A `Menu` whose label is the group's color as a swatch (in a group header a 10 pt square with 2 pt corners, a borderless button; in the inspector the system's pop-up with a round swatch). Its items: the palette's eight by name with their swatches, a divider, `Automatic`, `Other…` (the system's color panel; the color applies when a pick ends). A check mark on the group's own choice.
- Named `Group color` for VoiceOver, its value the color's name (`Blue`, `Automatic`, `Custom`); its tooltip `Change the group's color`.

### Slide thumbnail (Preview)

- The slide's picture at its proportions, nothing drawn on it but an overflow. Until it is drawn, the black slide shape; no spinner.
- Under it, the label bar (`LabelBar`), 20 high, in the group's color, 8 in: the label (`.callout` semibold, white, 12 pt at the least, one line, truncated in the middle) at the leading edge; at the trailing edge the slide's marks (each kind's icon once, a part as `2/3`) and its pins counted (`PinCount`), all white, then the slide's running number (`.monospacedDigit()`, white at 82 %). The picture and the bar share 4 pt corners and a 1 pt `.separator` edge.
- **Join handle:** before a slide whose first verse can join the slide before (none before a group's first slide or between the parts of a cut verse), an 18 pt `link.circle.fill` button (the link in `textBackgroundColor`, on `systemGray`) centred in the 20 pt gap before it, at the picture's middle (at a wrapped row's start it is in the pane's margin): `Join with the slide before`, its help naming the verse.
- Selected: the selection ring. A click selects; a double click shows it large. ← → move the selection from slide to slide, ↑ ↓ by a row in the same column, while the preview has the focus.
- One element for VoiceOver: `Slide 5, <label>`, its marks in words as the value, the actions `Show Large` and select.

### Mark icons

- One per kind, the same in a label bar, in a header and on a row: overflow `rectangle.badge.xmark` in the system red; a tight fit the `WarningMark`; a part `square.split.1x2`; a verse without a counterpart `text.badge.xmark`. In a label bar, on the group's color, every one is white (a tight fit the plain triangle). Each stands next to its words or has a label.

### Large slide (Preview)

- In place of the grid: the slide as large as the pane allows (20 at the edges), and 12 under it its label, `Slide 2 of 3` (`.secondary`), and each mark in words with its icon (`.callout`).
- ← → move on; Space, Esc, a double click or `Show All Slides` go back.
- **Breaks by hand**, over the picture at the model's places (fractions of the slide): a **mark** at each place where one verse ends and the next begins, a 2 pt `systemGray` line as high as the line, in a plain button at least 24 high and 16 wide (`Start a new slide at verse 3`); the **cursor**, the verse's lines outlined as one shape; a **pin**, an 18 pt `pin.circle.fill` (the pin white, on the accent color, or on `systemGray` when the decision changes nothing, which its help says), in the slide's margin beside the lines of the verse's box, on the verse's line, never on any text. A verse's lines take a click (the cursor) and a secondary click (the system context menu with the four choices). Nothing animates, nothing shows on hover.
- 12 above the slide when it holds a part of a cut verse, the note (`.callout`, with the split mark). Under the marks in words, the plain keys' line `B new slide · J join · A alone · ⌫ automatic` (`.callout`, `.secondary`).

### Status bar (Preview)

- Under the grid, after a `Divider()`, always: 32 high on `pane`, 20 at the sides (in line with the grid), `.subheadline` `.secondary`. Leading: the theme, the preset in use and the counts, a 3 pt `.tertiary` dot between them, never cut: where they don't fit, the preset goes, then the theme. Trailing, while there are slides: a small 120 pt `Slider` named `Slide size` between a small and a large `rectangle` icon (`.tertiary`, hidden from VoiceOver); while a slide is shown large, a small `Show All Slides` instead.

### Empty text

- One sentence from the model, `.secondary`, centered in the pane, 20 padding. No icon, no button.

### Sheet (`ExportSheetView`)

A task that needs the operator's answer before the window goes on: the Export sheet. Over the workspace, never a wizard.

- **Frame:** `.sheet` on the window, 560 wide, 20 padding, height from its content. A `.headline` title, a heading in sentence case (`Export the presentation`) with the header trait, then 20 between the title, the form, a notice and the buttons.
- **Form:** `Form` with `.formStyle(.columns)`: labels in sentence case right-aligned in the leading column (`Name`, `Folder`, `Contents`, `Before you save`, `ProPresenter`), the controls in the trailing one. A value the model words (`2 groups, 3 slides`) is plain text in its row.
- **A folder:** the system's `NSPathControl` in its `.popUp` style as the Save panel draws it (the chosen folder with its icon and name, the folders above it in its menu, each by name; a standard path row cut the names of a deep path to icons; not editable, never the first responder), its folders from the model (from the home folder when under it; the generic folder icon for one that doesn't exist yet) and the whole path as its help, with `Choose…` after it: the standard open panel for one folder, as a sheet on the sheet, that can't make a folder (a folder made there would skip the PL-2 check).
- **Items to look at:** each row is a `WarningMark`, the thing's name as a `.link` button that closes the sheet and goes to its place, and why under it (`.callout`, `.secondary`). The entries the file leaves out come first, then the tick that must be set before the action (`Leave these entries out`) right under them, then the items that are written all the same (a translation the file goes without, a slide that overflows or has a verse without a counterpart). Each list scrolls past about five items (a scroll area of 230 pt at most); the tick is outside the scroll areas, with 8 under it, when nothing follows, so it sits with its items, not with the next row.
- **A notice in the sheet** (a refusal, a failure, nothing to export) is a notice line under the row it is about, or over the buttons: one sentence, never an alert, one VoiceOver stop (`.combine`). The model counts announcements (a refusal, each failure, the saved file) and the view posts each.
- **Marks:** every `WarningMark` in the sheet is 8 from its text, so the sheet has two text edges: the control column and the text after a mark.
- **A warning line** (the version line): `.secondary` text, primary with a `WarningMark` when it warns.
- **Buttons:** at the trailing edge, `Cancel` (`.cancelAction`, ⎋) then the default action (`.defaultAction`, ↩), off while it can't be done. At the leading edge, in `.secondary`, the one thing that holds the default action, worded by the model, which is also the button's help; or a leading button for a side action (`Show in Finder`).
- **After the action:** the same sheet shows the result: the file's 64 pt icon and name, draggable to another app as that file (`onDrag`, `NSItemProvider(contentsOf:)`), a one-line hint (`.callout`, primary), and `Done` (↩; ⎋ closes it too, through a hidden cancel-action button that takes no focus).
- **Pictures:** a sheet is its own window: the walk draws it over the window, where it sits, a question on it over it, and places its regions on the window (`export.*`, `theme.*`).
- **The theme sheet** (`ThemeSheetView`) is the same sheet, 860 wide: the form (`Theme file`, `Languages` as a segmented control, `Preset` with `Delete` beside its pop-up, then 12 above the mapping's group: `Layout`, one row per slot, `Notes`) and, 20 to its right, a 300 pt column with the layout's boxes and the sample slide, each under a `.callout` `.secondary` caption (`Boxes`, `Sample slide`). Without a theme only the file row and `Languages` show: the file row says why. The pop-ups (preset with `Delete`, layout, slots) share one width, 360, so the form has one right edge; a long name truncates inside its pop-up instead of widening the form. A pop-up lists its items in title case and starts with `None` where nothing may be chosen; the preset pop-up ends with `New Mapping`, and shows `Unsaved Mapping` for a mapping not saved yet. The check's sentence for a slot is a notice line under that slot's pop-up. Its buttons: on a mapping not saved yet one `Save…` (it asks for the name); on a preset `Save As…` and `Save` (off while held); then `Done` (↩, ⎋ too, off while a chosen file is read). The hold line says what holds `Save` once the mapping was changed, or that `Done` waits for a file; never that nothing changed. `Done` with changes not saved asks the system's question, `Save the mapping before closing?`, with `Save…`, `Don't Save` and `Cancel`. Naming a preset is a small sheet on it (400 wide: a heading, the `Name` field, the store's refusal as a notice line, `Cancel` and `Save`); deleting asks in a confirmation. A save, a new guess and every problem are announced through the sheet's counter.

### Translations sheet (`TranslationsSheetView`)

The same sheet, 640 wide, for choosing nothing and managing sources: which translations the app can use, one to add from a file, one to take away.

- **List:** a `List` (`.listStyle(.inset)`, 440 high (fixed: a `minHeight` makes the sheet open at it; at the smallest window with two notices under it the buttons stay in view, `76`), a 1 pt `.separator` border; a `List`, not a form, so a row can be selected) in sections titled `Bundled`, `ProPresenter`, `Imported` and `Online`. A title is the section's first row (`.subheadline` semibold, `.secondary`, a header for VoiceOver), not a list header: the list pins and bands a header, and only the first section's would be. A row: the name (`.body`) over its abbreviation and language (`.callout`, `.secondary`, `Синод. · ru`); at the trailing edge the numbering under its label `Numbered as` (`.secondary`, so `English (eng)` isn't read as a second language): a pop-up named `Numbering` for a source whose numbering can change, plain `.secondary` text for a bundled one; then `Remove…` on an imported one (off for a translation the list uses, with its reason under it in `.callout`, `.secondary`, and as its help). A source that can't be used has a notice line (the `WarningMark` and its sentence) under its name in place of the numbering. A loaded source's notes are under it in `.callout`, `.secondary`. The row is one VoiceOver container named after the source.
- **Under a section's rows:** the spinner and its line while the listing runs, or the empty sentence in `.secondary`; `Looked in` and each folder in `.callout`, `.secondary`, one line, truncated in the middle, selectable, the path as its help; and, under the imported rows, `Import…` (the open panel, one file or folder, as a sheet on the sheet). These rows can't be selected.
- **The `Online` group** comes last, after `Imported`, titled as the others; one per online service, in the app's order of services, each with its own key row, state line and rows. With one service the title is `Online`; with several each names its service (`Online · YouVersion`), as the key label does. With no key and a list in a service's online translation the sheet opens scrolled to that service's title. Under the title:
  - **The key row** (`OnlineKeyRow`, a private composition of system controls, regular size, `.firstTextBaseline`, 8 apart): the label (`YouVersion API key`, `.body`, fixed width, hidden from VoiceOver as the field carries it), then a rounded-border secure field filling the width (prompt `Paste the key`, or `Paste your own key` while the app's built-in key is used, no autocorrection) and a plain bordered `Save`; once a key is saved, `Saved` (`.body`, primary: the word is the state, no mark, no color) and a plain bordered `Remove`, with no question and no `…`, off while the key is checked; its help says what it does: `Delete the key from this Mac's Keychain`, ending ` and use the built-in key again` when the app has one. The built-in key itself is never removed and has no `Remove`. The same places in every state, so nothing moves. ↩ in the field saves and `Done` gives up ↩ only while the field has the focus: once the key is saved the focus moves to `Remove` (when it comes on), and after `Remove` to the field, so ↩ is `Done`'s again. The key is never shown back, nor its length once saved, nor any part of it.
  - **The built-in key's note**, 4 under the key row while the app's built-in key is used (none saved): `Using the built-in key`, `.secondary`, as the count is: information, not an instruction. The group is then used as with a saved key.
  - **The state line**, 4 under the key row (or the note) at the list's text edge: one line, wrapping: the ask for a key (a full stop: an instruction) in primary text, as the system's secondary label is under 4.5:1 on white; the spinner (small) and `Checking the key…`, or the count (`25 translations available to this key`), both `.secondary`; a failure is a notice line (`Can't list translations`), primary text, selectable, with a plain `Check Again` at the trailing edge for a failure that may pass with time. The count or the failure is announced each time the check ends, the same failure coming back included (a counter in the model).
  - **Language headings**, only with two or more languages: the language's name (`English`), `.subheadline`, `.secondary`, regular weight, 8 above, a header trait: the group title's size, one step down in weight, so it reads as a part of `Online`.
  - **The rows** are installed Bibles' (name over `NIV · en`, `Numbered as` and the `Numbering` pop-up, no `Remove…`). **The notice line:** a chosen translation's copyright notice under its name, after a warning and before the notes, in `.callout`, `.secondary`, selectable, wrapping, never cut, never only a tooltip, as one paragraph. No dividers or indentation of their own.
- **Notices:** the refusal of a file, the failure of a removal or a numbering change, and the store's refusal of the key are notice lines under the list, never under a row that may be scrolled away; the store's refusal of the app's folder is one at the top, under the heading, with `Import…` off. Each is announced to VoiceOver when it appears.
- **The import step** replaces the list in the same sheet: the heading `Import a translation`, a `.columns` form (`Contents` as plain text, `ID`, `Name`, `Abbreviation` and `Language` fields, `Numbering` as a pop-up), the store's refusal as a notice line, and the row of buttons: at the leading edge in `.secondary` what holds `Add`, at the trailing edge `Cancel` (⎋) and `Add` (↩, off while it can't be done; the same sentence is its help). Closing during the step drops the draft.
- **`Remove…`** asks in the system's confirmation dialog: the question names the translation, the message says what happens to its file, then `Remove` (destructive) and `Cancel`.
- **Buttons:** `Done` at the trailing edge (↩; ⎋ too, through a hidden button), as on the theme sheet.

### Layout picture (`LayoutPictureView`)

The layout being mapped, beside the theme sheet's slot pop-ups.

- 300 wide at the layout's proportions, on `textBackgroundColor` with a 1 pt `.separator` edge, clipped.
- Every text box as a 1 pt `.secondary` outline; a mapped box 2 pt in the accent color, drawn over the others. Then, in a second pass over all outlines, each mapped box's slots' names (`Language 1 verse`, or `Verse, Reference` for a box used twice) in `.caption`, `.primary`, on a small plate of `textBackgroundColor` with a 1 pt accent edge: legible whatever the accent color. A plate sits 4 in from the box's top leading corner, centred on a box lower than a plate, and moves under an earlier plate it would cover. An unmapped box has a plate too, in `.secondary` with a 1 pt `.secondary` edge, its own name (the layout's), placed after the mapped boxes' plates so those keep their place.
- One element for VoiceOver: `Layout picture`, its value the mapping in words from the model (`Verse: bibleVerse, Reference: no box`).
- The sample slide under it is a `SlidePicture`, drawn by the preview's renderer, one element for VoiceOver (`Sample slide`, its value the slide's label and marks in words); with no sample, the model's sentence (`.callout`, `.secondary`, centered) in the slide's shape with a `.separator` edge.

### Confirmation

- The system's `.confirmationDialog`: a question as the title, one sentence as the message, the destructive button named after the action (`New List`), `Cancel`.

### Accessibility, for every component

- Every control has a name VoiceOver reads. A view built from AppKit sets its label itself.
- A mark has a label. A decoration that repeats nearby text is hidden (`.accessibilityHidden(true)`).
- A row of mark, text and count reads as one element (`.accessibilityElement(children: .combine)`).
- A notice that appears away from the action that caused it is announced.

## Do's and Don'ts

### Do:

- **Do** use system controls at their default size and style. Two exceptions: the candidate buttons inside a Review row are small, to fit a list row; the builder's number cells are drawn, as a grid of many small targets no system control gives.
- **Do** use text styles (`.headline`, `.body`, `.callout`) and system semantic colors by name.
- **Do** give every action a menu item with a shortcut, and say the shortcut in the toolbar button's `.help`.
- **Do** reuse `WarningMark`, `ProblemBar`, `ListSettingsControls`, `FlowLayout` and `EntryTextField` before writing a new view.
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
