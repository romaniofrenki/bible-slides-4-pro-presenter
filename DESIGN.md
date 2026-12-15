---
name: Bible Slides
description: A native macOS tool that turns a pasted list of Bible references into a ProPresenter presentation.
# Values are points (pt), written as px for the DESIGN.md format. One px here is one point.
# The colors are the tokens of Sources/BibleSlidesUI/Views/Look.swift, the one place a view takes a
# color from, and the group palette of Sources/SlidesCore/Deck/Palette.swift. Text keeps the
# system's label colors and the accent is the system's: they have no fixed value and are named in
# the body. Typography: the system font through macOS text styles, whose sizes are fixed on macOS.
colors:
  ground: "#121214"
  pane: "#1A1A1D"
  raised: "#232327"
  control: "#34343A"
  rule: "rgba(255, 255, 255, 0.08)"
  amber: "#FFC04D"
  amber-fill: "rgba(255, 192, 77, 0.10)"
  amber-edge: "rgba(255, 192, 77, 0.40)"
  on-color: "#FFFFFF"
  on-color-secondary: "rgba(255, 255, 255, 0.82)"
  slide-black: "#000000"
  overflow-outline: "#FF3B30"
  group-red: "#C62839"
  group-blue: "#2563D9"
  group-green: "#2E7D32"
  group-purple: "#7B3FC4"
  group-orange: "#B85000"
  group-teal: "#00796B"
  group-magenta: "#B0287A"
  group-olive: "#7D6F00"
typography:
  headline:
    fontFamily: "SF Pro (the system font, .headline)"
    fontSize: "13px"
    fontWeight: 700
  body:
    fontFamily: "SF Pro (the system font, .body)"
    fontSize: "13px"
    fontWeight: 400
  callout:
    fontFamily: "SF Pro (the system font, .callout)"
    fontSize: "12px"
    fontWeight: 400
  subheadline:
    fontFamily: "SF Pro (the system font, .subheadline)"
    fontSize: "11px"
    fontWeight: 400
  caption:
    fontFamily: "SF Pro (the system font, .caption)"
    fontSize: "10px"
    fontWeight: 400
rounded:
  corner: "8px"
  thumbnail: "4px"
  swatch: "3px"
  cell: "5px"
  capsule: "9999px"
spacing:
  window-edge: "20px"
  column-edge: "16px"
  stack: "12px"
  control-gap: "20px"
  flow-row-gap: "10px"
  pair: "8px"
  pair-tight: "6px"
  line-gap: "4px"
  row-line-gap: "2px"
components:
  pane-heading:
    height: "36px"
    padding: "0 16px"
    typography: "{typography.headline}"
  review-row:
    padding: "6px 2px"
  review-row-issue:
    backgroundColor: "{colors.amber-fill}"
    textColor: "{colors.amber}"
    rounded: "{rounded.corner}"
  review-status-square:
    size: "12px"
    rounded: "{rounded.swatch}"
  add-field:
    backgroundColor: "{colors.ground}"
    rounded: "{rounded.capsule}"
    height: "30px"
    padding: "0 8px 0 12px"
  issue-capsule:
    backgroundColor: "{colors.amber-fill}"
    textColor: "{colors.amber}"
    rounded: "{rounded.capsule}"
    height: "28px"
    padding: "0 12px"
  group-header:
    textColor: "{colors.on-color}"
    rounded: "{rounded.capsule}"
    height: "28px"
    padding: "0 12px 0 6px"
  label-bar:
    textColor: "{colors.on-color}"
    typography: "{typography.callout}"
    height: "20px"
    padding: "0 8px"
  label-bar-large:
    height: "24px"
  slide-thumbnail:
    backgroundColor: "{colors.slide-black}"
    rounded: "{rounded.thumbnail}"
    width: "200px (120px to 480px)"
  selection-ring:
    textColor: "{colors.on-color}"
    width: "2px, 2px outside"
  no-slides-strip:
    textColor: "{colors.amber}"
    rounded: "{rounded.corner}"
    height: "36px"
    padding: "0 12px"
  status-bar:
    backgroundColor: "{colors.pane}"
    typography: "{typography.subheadline}"
    height: "32px"
    padding: "0 20px"
  right-column:
    backgroundColor: "{colors.pane}"
    width: "376px (360px to 420px)"
    padding: "16px"
  inspector-row-label:
    typography: "{typography.callout}"
    width: "112px"
  problem-bar:
    backgroundColor: "{colors.amber-fill}"
    rounded: "{rounded.corner}"
    padding: "12px"
  problem-bar-edge-to-edge:
    backgroundColor: "{colors.amber-fill}"
    padding: "12px 20px"
  warning-mark:
    textColor: "{colors.amber}"
    width: "18px"
  paste-area:
    backgroundColor: "{colors.ground}"
    rounded: "{rounded.corner}"
    padding: "8px 6px"
  sheet:
    backgroundColor: "{colors.pane}"
    width: "560px"
    padding: "20px"
  sheet-group:
    backgroundColor: "{colors.raised}"
    rounded: "{rounded.corner}"
    padding: "12px"
  theme-sheet:
    width: "860px"
  translations-sheet:
    width: "640px"
  builder-panel:
    backgroundColor: "{colors.pane}"
    height: "240px (160px to 420px)"
  number-cell:
    backgroundColor: "{colors.control}"
    rounded: "{rounded.cell}"
    size: "36px × 26px"
---

# Design System: Bible Slides

This file records the design system as built in `Sources/BibleSlidesUI/`: the new look of [E13](docs/tickets/E13-new-look/README.md), mockup 11b. The app is SwiftUI with AppKit where SwiftUI falls short. There is no CSS: the tokens are the names the code uses, in `Sources/BibleSlidesUI/Views/Look.swift`. What each screen does is in [docs/system/app.md](docs/system/app.md).

Each new screen adds its components here, in the same change as its code.

## Overview

**Creative North Star: "The booth companion."** The window looks like ProPresenter's own booth screen: dark, dense, and with every slide shown as ProPresenter will show it after the import, under its group's label bar. The operator prepares the slides alone, shortly before a service, in a dim room, and reads the deck here the way they will read it in ProPresenter.

It is an Operate surface on a native platform. Scanning, keyboard speed and macOS conventions come before expression; the character comes from the product itself, the group colors, the label bars and the tinted group headers that ProPresenter will show. Everything else is near-black surfaces in four steps and the system's controls.

**Key Characteristics:**

- Dark always, whatever the system's setting.
- Four surfaces, a line color and one issue color (amber), each a named token; no literal color in a view.
- The system font through text styles; system controls, grouped and rounded where the system rounds them.
- Three columns: the Review list, the slide grid, the selected slide over the Inspector.
- Every colored signal has words beside it. No decoration, no animation of the app's own, nothing hidden behind a hover.

## Colors

Near-black, stepped surfaces with saturated group colors on them, and one warm signal color for everything that needs the operator.

### Surfaces

- **Ground** (`ground`): the darkest surface, what the slides stand on: the slide grid and its pinned group headers, the add field's capsule, the paste area, the right column's empty slide shape.
- **Pane** (`pane`): a column's surface: the Review column, the right column (preview and Inspector), the status bar, the Paste screen, the builder panel, every sheet's ground (`lookSheet()`).
- **Raised** (`raised`): a group inside a sheet (`lookGroup()`), the Translations sheet's list.
- **Control** (`control`): a fill where the system draws none: the builder's number cells, a label bar or a header without a group color.
- **Rule** (`rule`): a 1 pt line between parts of one pane: under a column's heading, over the add field, between the Inspector's groups and parts, the builder's lines, the add field's and the paste area's edge. Between panes the system's divider (`Divider()`) stays.

### Signal

- **Amber** (`amber`): the issue color, and only that: the warning mark, the issue capsule's words, an issue row's sentence and `Issue`, the no-slides strip's words, a notice line's sentence, the Export sheet's items and its version warning, the right column's fit when it is an issue.
- **Amber fill** (`amberFill`): the tint behind an issue: an issue row, the issue capsule, the problem bar, a selected no-slides strip.
- **Amber edge** (`amberEdge`): the 1 pt edge around the amber fill, the rule inside the issue capsule, the line under the problem bar over the grid, the no-slides strip's dashed edge.
- **The accent** is the system's (the user's choice; its default blue is the mockup's): the prominent buttons (`Export…`, `Read the List`, `Save`, `Done`), the system selection, the add field's 2 pt edge while it has the caret, the cursor on the large slide while the preview has the focus, a pin that counts, a mapped box in the layout picture, the builder's selected number cells.
- **System red** (`.red`): the overflow's icon off a group color (on a row, in a header's marks line).
- **System gray** (`NSColor.systemGray`): on the large slide, the marks between verses, the cursor while the preview hasn't the focus and a pin that changes nothing; the join handle's circle, its glyph in `textBackgroundColor`.
- **Keyboard focus color** (`keyboardFocusIndicatorColor`): the paste area's 3 pt edge while a file is dragged over the screen, and the 2 pt ring of the builder's highlighted number cell.

### Text

The system's label colors, which the dark appearance makes light: `.primary` for what the operator reads first and acts on, `.secondary` for what repeats or supports the line above (a reading, a mode, a count, an empty text), `.tertiary` for counts in a heading and on a row, the status bar's dots and slider icons, a disabled hint. On a group's color: `onColor` (white) for words and icons, `onColorSecondary` (white at 82 %) for the label bar's number and a header's reading. The problem bar's detail stays primary: secondary is too faint on the amber tint.

### Data

- **A group's color** comes from the deck, the same in the app and in the exported file: one of the palette's eight (`group-red` to `group-olive`, ProPresenter-like approximations, each with white text at 4.5:1 or better), or one the operator picked (`Other…`). It fills the label bar and the Review row's square, and tints its header (`groupFill`, the color at 30 % over `ground`; `groupEdge`, at 70 %).
- **The slide's colors** (`Sources/BibleSlidesUI/Preview/SlidePaint.swift`) are what ProPresenter shows: the slide's black behind a transparent slide, the overflow's 2 pt outline around the box, the lines that won't show at 40 % opacity.

### Named Rules

**The Token Rule.** A view takes a color from `Look`, from the system (label colors, the accent, the named system colors above) or from the deck. No hex or RGB value is written in a view.

**The Amber Rule.** Amber means "needs the operator", nothing else. A tight fit or a part of a verse is not an issue and isn't amber.

**The Words First Rule.** Every colored signal has words or a named mark beside it: `Issue` beside the amber row, `No slides` in the strip, the count in the issue capsule, the fit in words under the slide.

## Typography

**Font:** the system font (SF Pro), through text styles only. No font name or size is written in a view.

**Character:** the system's own, so the app reads as macOS; hierarchy comes from weight and the label colors, not from size.

### Hierarchy

- **Headline** (`.headline`, 13 pt bold): a column's heading (`Review`, `Preview`, `Inspector`), a screen's or a sheet's title, the builder's reference.
- **Body** (`.body`, 13 pt): all other text, the pasted list, labels, sentences. The reference as typed on a Review row and in a header is body **semibold**.
- **Callout** (`.callout`, 12 pt): a second line under a body line (a row's reading and sentence, the problem bar's detail), the label bar's words, a header's reading and marks line, the no-slides strip, the Inspector's row labels and the entry's title (semibold), the right column's group name and fit, the large slide's marks in words.
- **Subheadline** (`.subheadline`, 11 pt): counts and quiet bars: a heading's count, a row's `2 slides` or `Issue`, the status bar, the Translations list's titles (semibold).
- **Caption** (`.caption`, 10 pt): only a slot's name on its plate in the layout picture.
- **Monospaced digits** (`.monospacedDigit()`): every count and number that stands in a column or changes: slide counts, the issue count, the label bar's number, the heading counts.

### Named Rules

**The 12 Point Rule.** Words under or on a slide's thumbnail (the label bar) are at least 12 pt (`.callout`); the mockup's 11 is too small in the booth. Tiny text inside the slide pictures is ProPresenter's, drawn from the real slide.

### Words

- **Form labels: sentence case.** `Verses per slide`, `Typed in`, `Verse numbers`, `Translation name`, `Reference follows the text`.
- **Buttons, menu items, picker choices: title case.** `Read the List`, `As Many as Fit`, `Next Issue`, `Open List…`.
- **An item that opens a panel or sheet ends with `…`** (the one character): `Export…`, `Theme…`, `Choose Theme File…`.
- **Headings and placeholders: sentence case.** `Paste the list of references`, `Add a reference`.
- **A sentence that reports a problem** names the thing, has no full stop, and uses straight quotes: `No book called "Нечто"`, `Can't find the theme file "Theme"`.
- **Empty texts and dialog messages** are full sentences with a full stop: `No slide is selected.`, `The current list will be cleared.`
- **Tooltips** say the action and its shortcut: `Start a new list (⌘N)`.
- **Counts** are worded by the model: `5 references`, `2 slides`, `1 issue`, `Slide 1 of 2`, `1920 × 1080`.
- **Views compute no text.** Every string a rule decides comes from `AppModel` (`Sources/BibleSlidesUI/Model/`). Error sentences are written where the error is defined.

## Layout

All values in points.

- **Window:** one `Window` scene, dark, its toolbar without the title (`.unified(showsTitle: false)`). Default 1280 × 800, smallest 1000 × 700 (content 1000 × 648 under a 52 pt toolbar). The walk's `80-new-look` is the mockup's 1400 × 860.
- **Three columns:** the Review column (`HSplitView`, 256 to 560, opens at 256), the slide grid (at least 340, takes the rest), and the right column (the system's `.inspector`, 360 to 420, opens at 376, open at launch). The content is at least 640 wide, so it fits beside the right column at the smallest window.
- **Builder:** along the window's bottom under the columns while an entry is fixed or added, 240 high at first, dragged between 160 and 420.
- **Column edges:** a column's heading and the right column's parts are 16 in (`column-edge`); the slide grid, its headers, the status bar, the problem bar over the grid, Paste and every sheet are 20 in (`window-edge`).
- **Grid:** thumbnails 200 wide at first (120 to 480, by 40), never wider than the pane less its edges; 20 between them across (the join handle's 18 fits in the gap) and 12 between rows; 8 between a header and its slides, 16 between groups.
- **Stack:** 12 between the regions of a screen (`VStack(spacing: 12)`); 20 between a sheet's title, groups, notices and buttons.
- **Controls in a row:** 20 between labeled controls. A row that can run out of width uses `FlowLayout` (20 across, 10 between rows) and wraps; it never clips or shrinks a control.
- **Pairs:** 8 between a mark and its text, between a column's parts in a row, between the key hint and its button. 6 inside a capsule or a mark's icon and count.
- **Lines:** 4 between a sentence and its detail; 2 between a row's lines; 4 more above a row's candidate buttons.
- **Mark column:** every mark in a row is 18 wide (`WarningMark.width`), a blank one included, so texts start at the same x.
- **Alignment:** a row of controls sits on `.lastTextBaseline`; a mark and its text on `.firstTextBaseline`.

**The Wrap Rule.** A row of controls wraps at the smallest window and beside the right column; check it in the `-smallest` picture. Where words must stay whole (the status bar), the model gives shorter lines and the view shows the first that fits.

## Elevation & Depth

Flat, by tonal layering: `ground` under `pane` under `raised`, each a step lighter. No shadow, material or blur is set by the app; the system's own (the toolbar, sheets, menus) stay. Columns are parted by the system's divider; parts of one column by a `rule` line.

**The Flat Rule.** Depth is a surface step or a line, never a shadow.

## Shapes

- **8 pt corners** (`Look.corner`): an issue row, the no-slides strip, the inset problem bar, the paste area, a sheet's group, the Translations list.
- **Capsules** (half the height): the toolbar's groups (the system's), the issue capsule, a group header, the add field and its `Add` button.
- **4 pt corners:** a thumbnail (its picture and label bar as one), the right column's slide.
- **Small squares:** the Review row's group square, 12 pt with 3 pt corners; the header's color well, 10 pt with 2 pt corners.
- **The selection ring:** 2 pt, 2 pt outside the thumbnail, its corners following.
- **Drawn lines:** the thumbnail's 1 pt separator edge (an empty slide shows on the ground), on the large slide a 2 pt mark between verses and the cursor's 2 pt outline (3 radius), the layout picture's outlines.
- Icons are SF Symbols by name. No custom drawing beyond the shapes above.

## Components

### Toolbar (`WindowToolbar`)

- Capsule groups, the system's: one `ToolbarItemGroup` per capsule, a fixed `ToolbarSpacer` between two (macOS 26 and later; before, each button keeps its own bezel). Leading (`.navigation`): `New List` | `Add Reference`, then `Undo` | `Redo` (they take the step Edit ▸ Undo and Redo take). Middle (`.principal`): the issue capsule, while there is an issue. Trailing, after a flexible space: `Inspector` (a button-style toggle, on while the column is open), then `Export…`, the one `.borderedProminent` capsule.
- Each button shows its name and its SF Symbol (`.labelStyle(.titleAndIcon)` on the button) and has a `.help` with its shortcut. The toolbar is attached outside `.inspector`, so the trailing items stay at the window's edge.
- **The issue capsule** (`IssueCapsule`), the one toolbar style of our own: a 28 pt capsule of `amberFill` with an `amberEdge` edge, 12 in, the words in `amber`: the warning mark (hidden from VoiceOver), the count (semibold, monospaced digits), a 1 × 16 `amberEdge` rule and a borderless `Next Issue` (`arrow.down`). It hides the system's shared capsule behind it and keeps 8 from its neighbours.

### Menus (`AppCommands`)

- Every toolbar action has a menu item with a shortcut: `New List` ⌘N, `Open List…` ⌘O, `Export…` ⌘E, `Read the List` ⌘↩, `Add Reference` ⌘L, `Next Issue` ⌘', `Show Inspector` / `Hide Inspector` ⌥⌘I, `Larger Slides` ⌘+ (⌘= too), `Smaller Slides` ⌘−, `Show Slide Large` / `Show All Slides` ⌘Y, the `Slide` menu's four breaks ⌥⌘B, ⌥⌘J, ⌥⌘A, ⌥⌘⌫, `Entry` ▸ `Move Up` ⌥⌘↑, `Move Down` ⌥⌘↓, `Edit Reference`, `Delete` (⌘⌫ while the list has the keys), `Clear Breaks`; `Theme…` ⇧⌘T and `Translations…` ⌥⌘L in the app menu. Edit ▸ `Undo` ⌘Z and `Redo` ⇧⌘Z are the system's.
- Shortcuts use a modifier. Plain keys (space, ⌫, arrows, digits, `B` `J` `A`) act only in the pane that has the focus, never as menu shortcuts.

### Column heading (`PaneHeading`)

- 36 high, 16 in, over a `rule` line: the title (`.headline`, a header for VoiceOver) and at the trailing edge a count or a size (`.subheadline`, `.tertiary`, monospaced digits): `Review` · `5 references`, `Preview` · `1920 × 1080`, `Inspector`.

### Review row (`ReviewRowView`)

- A library column's row on `pane`: a system `List` row with the system selection, no separators, 6 above and below. `HStack(alignment: .firstTextBaseline, spacing: 8)`: the status mark in the 18 pt column; the reference as typed (body semibold, one line, whole while the column holds it) with its slide marks and pins after it; a `Spacer`; at the trailing edge the slide count (`.subheadline`, `.tertiary`, monospaced digits) or `Issue`.
- Under it, 2 apart, in `.callout`: how it was read when that isn't the typed text (`.secondary`), the entry's own mode when it differs (`.secondary`), why it needs attention (`amber`), and an ambiguous book's candidates (small bordered buttons, `N.square` key symbol and the name, 6 apart in a `FlowLayout`, 4 under the sentence).
- **States:** read (the group's color as a 12 pt square with 3 pt corners and a separator edge, labeled `Was read`); needs attention (the `WarningMark`, the sentence in amber, `Issue` in amber semibold, the row's ground `amberFill` with an `amberEdge` line and 8 corners inside the row's insets); nothing planned (a blank mark column); edited (the typed text becomes an `EntryTextField` in place, the row's height kept).
- **Accessibility:** a row is one element (`.combine`); with buttons or a field it keeps them reachable (`.contain`). The list is `List of references`; rows reorder with the system's drag and VoiceOver's actions; each change is announced.

### Add field (Review column's foot)

- After a `rule` line, 8 above and below, 12 at the sides: a 30 pt capsule on `ground` with a 1 pt `rule` edge (the accent, 2 pt, while it has the caret, in place of a focus ring), a `+` (`.secondary`, hidden from VoiceOver), then the system's field without its bezel (`EntryTextField`, `isBordered: false`), placeholder `Add a reference`; `Add` beside it, bordered, capsule-shaped, at the large size so it stands as tall, the default button while the field has text.
- `Typed in` on a line of its own under them, 8 below, while the two translations number verses differently.

### Entry field (`EntryTextField`)

- The system's `NSTextField`, body text style, for the add field and a row edited in place. ↩ reads the text, Esc gives it up, ↑ ↓ move the builder's highlight and Tab writes it. No spelling correction or substitution.

### Group header (slide grid)

- Pinned while its slides scroll under it, on `ground` (opaque), 20 at the sides, 8 above.
- A capsule at least 28 high, filled with `groupFill` and edged 1 pt with `groupEdge`, 6 in at the leading edge and 12 at the trailing: the color well (a 10 pt square with 2 pt corners, a borderless menu button with a 22 pt target), the reference as typed (semibold, `onColor`, a header for VoiceOver), then its reading and slide count (`Иоанна 3:16-17 · 2 slides`, `.callout`, `onColorSecondary`, truncated in the middle).
- Under the capsule, only when its slides have marks: each kind's icon and its count in words (`.callout`, `FlowLayout`, 20 across, 4 between rows), 12 in.

### Label bar (`LabelBar`)

- ProPresenter's band under a slide, in the group's color (`control` without one), 8 in, 20 high under a thumbnail and 24 under the right column's slide: the label (`.callout` semibold, `onColor`, one line, truncated in the middle) at the leading edge; at the trailing edge the slide's marks (each kind's icon once, a part with its place), its pins, all `onColor`, then `trailing` (the running number, or `Slide 1 of 2`) in `onColorSecondary`, monospaced digits. Hidden from VoiceOver: the slide says it all itself.

### Slide thumbnail (slide grid)

- The slide's picture at its proportions over its `LabelBar`, one shape with 4 pt corners and a 1 pt separator edge. Nothing drawn on the picture but an overflow; until it is drawn, the black slide shape, no spinner.
- **Selected:** the selection ring, `onColor` while the preview has the keys, `.secondary` otherwise. A click selects; a double click shows it large; ← → and ↑ ↓ move the selection while the preview has the focus.
- **Join handle:** before a slide whose first verse can join the slide before, an 18 pt `link.circle.fill` (on `systemGray`) centred in the 20 pt gap, at the picture's middle: `Join with the slide before`.
- One element for VoiceOver: `Slide 5, <label>`, its marks in words as the value, the actions `Show Large` and select.

### No-slides strip (slide grid)

- In the place of an entry that gives no slides, in list order: 36 high, 8 corners, a 1 pt dashed (4, 3) `amberEdge`, 12 in, all `.callout` in `amber`: the `WarningMark`, the reference as typed (semibold), its sentence (truncated at its end), `No slides` (`.secondary`) at the trailing edge. A plain button: a click selects the entry in the list; `amberFill` while it is selected.

### Mark icons

- One per kind, the same in a label bar, a header and a row: overflow `rectangle.badge.xmark` (system red), a tight fit the `WarningMark`, a part `square.split.1x2`, a verse without a counterpart `text.badge.xmark`. On a group's color every one is `onColor` (a tight fit the plain triangle): red or amber would fight the group's color. Each stands next to its words or has a label.

### Large slide (slide grid)

- In the grid's place: the slide as large as the pane allows (20 at the edges), 12 under it its label and `Slide 2 of 3` (`.secondary`), each mark in words with its icon (`.callout`), and the plain keys' line `B new slide · J join · A alone · ⌫ automatic` (`.callout`, `.secondary`).
- **Breaks by hand** over the picture: a 2 pt `systemGray` mark between verses (a plain button at least 24 × 16), the cursor's outline round the verse's lines (the accent while the preview has the focus), an 18 pt `pin.circle.fill` beside a verse with a decision (on the accent, or on `systemGray` when it changes nothing). Nothing animates, nothing shows on hover.

### Selection ring

- A rounded rectangle 2 pt wide, 2 pt outside the thumbnail: white (`onColor`) while the preview has the keys, so it reads on every group color and on `ground`; gray otherwise.

### Status bar (under the grid)

- After the system divider, always: 32 high on `pane`, 20 in, `.subheadline` `.secondary`. Leading: the theme, the preset in use and the counts, a 3 pt `.tertiary` dot between them, each whole; where they don't fit, the preset goes, then the theme. Trailing, while there are slides: a small 120 pt `Slider` named `Slide size` between a small and a large `rectangle` icon (`.tertiary`, hidden from VoiceOver); while a slide is shown large, a small `Show All Slides` instead.

### Right column (`InspectorView`)

- The system's `.inspector`, on `pane`. In the workspace, on top (`ColumnPreviewPart`): `Preview` with the layout's size, then 16 in the selected slide at the column's width over its 24 pt `LabelBar` (`Slide 1 of 2`), both with 4 pt corners, and 8 under them the group's name (`.secondary`) and the fit in words at the trailing edge (`.callout`; `amber` when it is an issue, else `.secondary`). With no slide selected, the model's sentence (`.callout`, `.secondary`) in a slide-shaped box on `ground`. One VoiceOver stop for the slide, its place, its group and its fit. Then a `rule` line.
- Then `Inspector`, a fixed heading over the scrolling rows (16 in, 8 between rows): the selected entry's settings first under its reference (`.callout` semibold), then the list's translations and `Translations…`, its slides, and its theme (`Theme…`, the presets in use in `.callout` `.secondary`); a `rule` line with 4 above and below between the groups. On Paste only the Inspector part shows.
- **Compact rows** (`InspectorRow`): the label in a 112 pt column (`.callout`, `.secondary`, hidden from VoiceOver: the control carries its own label), the control in the rest, a pop-up as wide as the column; a checkbox or a button alone in the control column. A new setting is a new `ListSettingsControls` row, not a control in a view.

### Color well

- A `Menu` whose label is the group's color: in a header the 10 pt square, borderless; in the Inspector the system's pop-up with a 14 pt round swatch. Items: the palette's eight by name with swatches, a divider, `Automatic`, `Other…` (the system's color panel; applied when the pick ends). Named `Group color`, its value the color's name; tooltip `Change the group's color`.

### Problem bar (`ProblemBar`)

- Why nothing can be planned; not a dialog. `WarningMark(label: "Problem")`, the sentence in body text, an optional detail (`.callout`, primary, one line, truncated in the middle, selectable, whole as its help), and at the trailing edge `Choose Theme File…` or `Edit Mapping…` when one would help.
- **Inset** (on Paste): 12 in, `amberFill`, 8 corners, a 1 pt `amberEdge` edge. **Edge to edge** (over the grid): 20 and 12 in, `amberFill`, a 1 pt `amberEdge` line under it.
- A container for VoiceOver; the sentence is announced when it appears and when it changes.

### Warning mark (`WarningMark`)

- `exclamationmark.triangle.fill` as a palette: the triangle in `amber`, its `!` in `ground`. Always in an 18 pt frame; always labeled (default `Needs attention`; `Problem`, `File not taken`, … where it fits the place). The only warning sign in the app.

### Notice line (`NoticeLine`)

- Why one action wasn't done, next to where it happened (Paste's refused file, a sheet's refusal or failure): `WarningMark` with its own label, 8 apart, then the sentence in `amber`, wrapping. No background, no border, no button. One VoiceOver stop, announced every time it is set.

### Paste screen (`PasteView`, `PasteTextArea`)

- On `pane`, 20 in, 12 between regions: the problem bar, `Paste the list of references` (`.headline`), the text area, a notice line, and the settings row.
- **Text area:** the system's plain `NSTextView`, body text, inset 6 × 8, on `ground` with 8 corners and a 1 pt `rule` edge; the drop highlight a 3 pt `keyboardFocusIndicatorColor` edge. The caret alone, no focus ring. Placeholder `Ин 3:16; Притчи 9:1-6` in `.secondary` while empty. Spelling and substitutions off.
- **Settings row:** `HStack(alignment: .lastTextBaseline, spacing: 20)`: a `FlowLayout` of `ListSettingsControls`, a `Spacer`, then `⌘↩` (`.secondary`, `.tertiary` while off) and `Read the List` (`.borderedProminent`).

### Settings controls (`ListSettingsControls`)

- The one set of controls over the list's settings, without a container: Paste lays them out in a row, the Inspector in compact rows (`inRows`), the add field's foot shows `Typed in`. `Picker` and `Toggle` at their default style and size. Both places bind to the same model.

### Builder panel (`BuilderPanel`)

- Along the window's bottom on `pane`: the line (the reference as it will be read in `.headline`, then the prompt, one line, 20 in, 8 above and below), a `rule` line, then three columns parted by `rule` lines: the books (240 wide), the chapters and the verses. Each column's name (`.callout`, `.secondary`) 12 in over a `rule` line.
- **Book row:** a plain button with the 18 pt mark column; the keys' item on the system selection color with 5 corners. **Number cell:** 36 × 26, 5 corners, `control` fill; selected, the accent fill; the keys' item, a 2 pt keyboard-focus ring 2 outside.
- It never takes the keyboard: the entry field keeps the caret.

### Sheets (`lookSheet()`, `lookGroup()`)

- Every sheet takes `lookSheet()` (its ground `pane`) and is 20 in: the Export sheet 560 wide, the theme sheet 860, the Translations sheet 640, the preset name's sheet 400. A `.headline` title, then 20 between the title, the groups, the notices and the buttons.
- **A group** (`lookGroup()`): its content 12 in on `raised` with 8 corners: the Export sheet's `.columns` form, its saved file (64 pt icon, name, hint), the import step's form. The Translations list is the sheet's one group: an inset `List` with its own ground hidden, on `raised`, clipped to 8 corners, 440 high.
- **Buttons:** at the trailing edge `Cancel` (⎋) then the default action (↩), `.borderedProminent` (`Save`, `Done`, the import step's `Add`); at the leading edge, in `.secondary`, the one thing that holds the default action.
- **Warnings:** the Export sheet's items to look at are a `WarningMark`, the thing's name as a link and why under it in `.callout` `amber`; the version line is `amber` with a mark when it warns, else `.secondary`.
- **The Translations list:** section titles are the section's first row (`.subheadline` semibold, `.secondary`, a header for VoiceOver), not list headers; a row is the name (`.body`) over its abbreviation and language (`.callout`, `.secondary`, `Синод. · ru`), the numbering at its trailing edge; a language heading under `Online` is `.subheadline` `.secondary`, regular weight. What a sheet holds and does is in [docs/system/app.md](docs/system/app.md).
- **The theme sheet** takes the tokens only; its layout is its own (a separate rework owns it): the `.columns` form, its pop-ups one width (360), and 20 to its right a 300 pt column with the layout picture and the sample slide, each under a `.callout` `.secondary` caption.
- **The layout picture** (`LayoutPictureView`): 300 wide at the layout's proportions, on `textBackgroundColor` with a 1 pt separator edge; each text box a 1 pt `.secondary` outline, a mapped box 2 pt in the accent; each box's name on a small plate (`.caption`, 3 pt corners, a 1 pt accent edge when mapped, `.secondary` otherwise).

### Confirmation

- The system's `.confirmationDialog`: a question as the title, one sentence as the message, the destructive button named after the action, `Cancel`.

### Accessibility, for every component

- Every control has a name VoiceOver reads; a view built from AppKit sets its label itself.
- A mark has a label. A decoration that repeats nearby text is hidden.
- A row of mark, text and count reads as one element.
- A notice that appears away from the action that caused it is announced.

## Do's and Don'ts

### Do:

- **Do** take every color from `Look`, the system's label colors and accent, or the deck.
- **Do** use amber for an issue and only for one, with its words beside it.
- **Do** keep words on or under a thumbnail at 12 pt or more (`.callout`).
- **Do** use system controls at their default size and style; the exceptions are named above (the issue capsule, the add field's capsule, the candidate buttons at the small size, the builder's number cells).
- **Do** give every action a menu item with a shortcut, and say the shortcut in its `.help`.
- **Do** reuse `WarningMark`, `NoticeLine`, `ProblemBar`, `PaneHeading`, `LabelBar`, `InspectorRow`, `ListSettingsControls`, `FlowLayout`, `EntryTextField`, `lookSheet()` and `lookGroup()` before writing a new view.
- **Do** keep 16 at a column's edge, 20 at the grid's, a sheet's and Paste's, 12 between a screen's regions.
- **Do** let a row of controls wrap at 1000 × 700 and beside the right column.
- **Do** take every shown string from the model.

### Don't:

- **Don't** follow the system's light appearance: the app is dark always.
- **Don't** write a literal color, font name or font size in a view.
- **Don't** signal with color alone.
- **Don't** add a shadow, gradient, blur or decoration; depth is a surface step.
- **Don't** draw a control the system has, or a second warning sign.
- **Don't** animate for its own sake; the system's (the right column sliding in, sheets) are enough.
- **Don't** mix control sizes among the controls of one row.
- **Don't** bind a plain key as a menu shortcut.
- **Don't** put a full stop after a problem sentence or use curly quotes in one.

## Adding a screen

1. Build it from the components above. Add a new component only when none fits, and record it in Components in the same change.
2. Name its regions with `.screenRegion("name")` (the screen, and each part a reviewer must find: `review.row.<n>`).
3. Add its states to the screenshots walk (`Sources/BibleSlidesUI/Screenshots/ScreenshotWalk.swift`): one picture per state, dark (the app is dark always), the empty and the problem states included. Run `Scripts/check-app.sh` with `OUT=<folder>` and look at each picture with its `.regions.json`.
4. Take the densest state at the smallest window (1000 × 700), with the right column open if it can be. Nothing clips, nothing overlaps, rows wrap.
5. Check every control's VoiceOver name, every mark's label, and that each notice is announced.
6. Check the keyboard: each action has a menu item and a shortcut, Tab reaches each control, plain keys act only in the focused pane.
7. Check the words against Typography › Words.
8. Update [docs/system/app.md](docs/system/app.md): the screen, the picture table and the menu table.
