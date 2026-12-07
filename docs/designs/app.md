# App

The app has a core library with no UI, a command-line tool and a SwiftUI app. The modules, the data flow and the screens are below. Platform: [0001](../decisions/0001-native-macos-app-in-swift.md).

Covers: IN-6, IN-8, IN-10, PRV-1, PRV-2, PRV-3, PL-2.

## Design

### Data flow

```mermaid
flowchart LR
  L[Pasted list] --> P[Parser] --> R[Review]
  R --> V[Verse source] --> A[Passage, aligned per translation]
  T[Theme file copy] --> M[Layout + slot mapping]
  A --> S[Styler]
  M --> S
  S --> F[Fit measurer]
  F --> PL[Slide planner]
  PL --> PV[Preview]
  PL --> W[.pro writer]
  W --> C[Validator]
  C --> O[.pro file]
```

The styler builds one attributed string per text box. The measurer, the preview and the RTF writer all use that same string, so a slide always looks the way it was measured.

### Modules

The format lives in one module ([0005](../decisions/0005-domain-model-and-one-format-module.md)). The package is built with SwiftPM, and dependencies run in one direction: the executables → `ProPresenterFormat` → `SlidesCore`.

```
Sources/
  ProPresenterSchema/   generated *.pb.swift from spikes/proto, pinned; no hand-written code
  SlidesCore/           never imports SwiftProtobuf
    Bible/              Book, BookNames, ReferenceParser, VerseSource (+ bundled), PassageBuilder, TextCleaner, Versification
    Theme/              Theme, Layout, Box, BoxStyle, Slot, SlotPreset, SlotMapping
    Typesetting/        BoxText, Styler, Measurer (protocol), TextKitMeasurer
    Planning/           SlidePlanner, SlidePlanInput (mode, overrides, reference mode), Job, ListEntry
    Deck/               Deck, DeckGroup, DeckSlide, Palette
    Safety/             OutputLocation (refuses ProPresenter's folders)
  ProPresenterFormat/   ProThemeFile (read → Theme), ProPresentationFile (write + validate), ProPresenterVersion
  TranslationTools/     USFMReader; the build-translation command writes the bundled data files (not part of the app)
  slides-cli/           wiring: list in → .pro out; prints the Deck for regression diffs
  BibleSlidesApp/       wiring + screens; the preview draws the Deck
```

Seams that already have two adapters:
- **`Measurer`:** TextKit, plus a fake for tests.
- **`VerseSource`:** bundled data, plus an in-memory source for tests.

Everything else stays a concrete type until a second implementation exists. The splitting modes are one `enum` handled in the planner.

### Data model

- **`ParsedEntry`, `Reference`:** one entry of the pasted list as read (its raw text and the outcome), and what it asks for (a book and verse spans). Details: [references and verses](references-and-verses.md#model-and-interfaces).
- **`VerseUnit`:** one verse row of a passage. Holds each translation's verses for the row (usually one; none or several where the numbering differs). Its ID is its first verse's location, and splitting decisions are keyed by it.
- **`Passage`:** a reference fetched from one or two translations: its units, and the reference text of any run of them in each translation's names and numbers.
- **`SlidePlanInput`:** the mode, `overrides: [unitID: BreakDecision]`, the reference mode and the verse-number switch.
- **`Deck`:** the presentation about to be written, made of `DeckGroup`s (each with a name, color, layout and slides). Each `DeckSlide` holds:
  - its label;
  - the text per box, as `BoxText` (one segment per verse on the slide). One styler turns it into the string that is written, and the string that is measured and previewed ([output](presentation-output.md#model-and-interfaces));
  - the fit result of each box and the slide's issues, which the planner sets and the writer ignores.
- **`Job`, `ListEntry`:** the list as the user works on it: its entries, each with a lasting ID that owns its mode, breaks and color, and the list's settings. `job.build(with:)` gives the deck and what happened to each entry ([output](presentation-output.md#the-job)). It can be saved later.
### Screens

The app is one window for one job: preparing the slides for a service, alone, shortly before it starts. Everything the operator needs sits in that window and follows macOS as they know it from ProPresenter and Finder: the system font and controls, a standard toolbar, the menu bar with a shortcut for every action, light and dark mode. Nothing is animated for its own sake, and nothing is hidden behind a hover.

**How the window works.** It starts on Paste. Reading the list opens the workspace: the reviewed list on the left, the slides on the right, both always in view, so every fix shows its slides at once. The builder opens as a panel along the bottom of the window while an entry is added or fixed. The list's settings sit in an inspector on the right that opens and closes (⌥⌘I). Export is a sheet over the workspace. There is no wizard and no "back": the list stays editable until the file is saved, and after. The app has one window; its smallest size is 1000 × 700.

**Every change can be undone** (⌘Z, ⇧⌘Z): an edit, a removed entry, a chosen candidate, a color, a setting.

```
┌ Toolbar: [New List] [Add]   2 need attention [Next Issue]            [Inspector] [Export…] ┐
├───────────────────────────────┬──────────────────────────────────────────────────────────────┤
│ Review (the list)             │ Preview (the slides)                                         │
│  ✓ Иоанна 3:16-17   2 slides ●│  ● Иоанна 3:16-17                                            │
│  ✓ Псалом 22:1-6    4 slides ●│   ┌───────┐ ┌───────┐                                        │
│  ⚠ Нечто 1:1                  │   │ slide │ │ slide │                                        │
│     no book called "Нечто"    │   └───────┘ └───────┘                                        │
│  ? 1. Ин 3:16                 │   Иоанна 3:16  Иоанна 3:17                                   │
│     [Иоанна] [1 Иоанна]       │  ● Псалом 22:1-6                                             │
│ [ Add a reference…          ] │   ┌───────┐ ┌───────┐ ┌───────┐ ┌───────┐                    │
├───────────────────────────────┴──────────────────────────────────────────────────────────────┤
│ Builder (while adding or fixing):   Иоанна 3:16-18                                            │
│  Books [filter]        │ Chapters  1 2 3 4 5 …            │ Verses  1 2 … 16 17 18 … 36      │
└──────────────────────────────────────────────────────────────────────────────────────────────┘
```

#### 1. Paste

- **Job:** get the list in, with as little as one paste and one key.
- **What is on it:** a large text area with the caret in it and a line of placeholder text that shows the forms it reads (`Ин 3:16; Притчи 9:1-6`); under it the translation for language 1, the translation for language 2 (default: none), and the splitting mode; the button `Read the List` (⌘↩). A text file dropped on the window fills the text area.
- **When the two translations number verses differently,** one more choice appears: which of them the list is typed in (IN-9). Otherwise it isn't shown.
- **Nothing is planned while you type here;** the list is read when you press the button.
- **States:** empty (the button is off); text typed; a theme that can't be found or read. That last one is not an error dialog: the screen says which file it looked for and offers `Choose Theme File…`, since nothing can be measured without the theme.
- **It remembers** the translations, the mode and the options from last time. It never remembers the list.

#### 2. Review (IN-6), the left side of the workspace

- **Job:** see at a glance which entries were read as meant, and fix the others without leaving the keyboard.
- **A row** is one entry of the list: a status mark, the reference as it was read (`Иоанна 3:16-17`, in language 1's book name), its slide count, a mark when one of its slides has an issue, and its group's color. When an entry wasn't read as typed, the typed text is shown under it.
- **An entry that needs attention** says why in one plain sentence under its text, and offers the fix where there is one: an ambiguous book shows its candidates as numbered buttons, and the digit chooses one on the selected row; a verse that doesn't exist names the chapter's last verse. These rows are marked in the list and counted in the toolbar (`2 need attention`), and `Next Issue` (⌘') walks through them.
- **Fixing** an entry: ↩ on a row makes its text editable in place and opens the builder; ↩ again reads it. The entry keeps its color and its breaks. The list is replanned when an edit is committed, not on every key.
- **Adding:** the field at the foot of the list (⌘L puts the caret there) takes a typed reference and opens the builder; ↩ adds it after the selected entry. Pasting several lines into it adds them all.
- **Removing:** ⌫ removes the selected entry; a pasted line that was never a reference goes the same way. (Moving entries comes with IN-8.)
- **Selection** (↑ ↓) scrolls the preview to that entry's group, and clicking a slide selects its entry.
- **Empty workspace** (every entry removed): the list says so and the add field keeps the focus.
- **When nothing can be planned** (the theme's font isn't installed, the theme lacks the Bible layouts): a bar across the top of the preview says what is wrong and what to do; the list stays editable.
- **Later:** moving entries (IN-8); suggestions for a misspelled book (IN-5); a splitting mode per entry, in the row's menu (SPL-7).

#### 3. The reference builder (IN-10), a panel along the bottom while adding or fixing

- **Job:** pick a reference without knowing how the translation spells its books, with lists that stay open: the opposite of ProPresenter's hover menu.
- **One place to type.** The keyboard stays in the entry's own text field (the row being fixed, or the add field). The builder shows where that text has got to, and a click in it writes into the field. So typing a reference the usual way is the keyboard path, and the mouse path never needs the keyboard.
- **Three columns, always visible while it is open,** across the window's full width, each scrolling on its own: books (the 66 in the names of the translation the list is typed in), chapters (a grid of numbers), verses (a grid of numbers; a second click or a drag makes a range). Only chapters and verses that translation has are offered; a book it lacks is shown dimmed.
- **What the builder shows is what the parser reads.** The text is read by the same parser that reads the list, as far as it has got: the name before the numbers, then the chapter, then the verses. There is no second set of rules, so `1 Кор 13:4` and `3 Царств` are names with their numbers, as in the list.
  - *While the name is being typed,* the books column shows the books that have a name beginning with it, in any language of the names table, with the best match highlighted; `ин`, `john` and `от иоа` all bring up John.
  - *A name that could be two books* (`1. Ин`) highlights both.
  - *A name no book begins with* empties the column and the line above says so.
  - *Once the name is one book,* its chapters show; once the chapter is typed, its verses; a verse or a range lights up in the grid.
  - *A form the parser doesn't read yet* (`3:16,18`) leaves the columns where the text got to, and the line above says the form isn't read yet.
- **Clicks write text.** A click on a book puts that book's name in place of whatever name the field holds and keeps the numbers; a click on a chapter sets the chapter; on a verse, the verse, and a second click the range.
- **Keys, while the field has the caret:** ↓ ↑ move the highlight in the column the text has reached; Tab writes the highlighted book or number into the text; ↩ reads the text as it stands (a complete reference is added or fixed, anything else stays in the list marked as needing attention) and, after adding, keeps the builder open on the same book; Esc gives the entry its old text back, or clears the add field, and closes the builder.
- **The line above the columns** shows the reference as it will be read while it is built (`Иоанна 3:16-18`), or what is still missing.
- **Later:** a whole chapter and a range across chapters, when the parser reads them (IN-3).

#### 4. Preview (PRV-1, PRV-2), the right side of the workspace

- **Job:** see every slide as ProPresenter will show it, and spot the ones that need a decision.
- **Groups in list order.** A group's header carries its color (a color well: the palette's colors first, then the system picker), its name, and its slide count. Under it its slides flow in rows, each a thumbnail at the slide's real proportions with its label below and the group's color under the label, as in ProPresenter's own grid.
- **A slide is drawn from the deck:** each box in its frame (the `DeckBox`'s frame where the planner moved a reference box, OUT-18, else the layout's), on the black that ProPresenter shows behind a transparent slide. The text is laid out once, at full size, by the same code and in the same container the measurer uses, and that layout is what is drawn, scaled down. So the lines break in the preview exactly where the fit check says they break; laying the text out again at thumbnail size could break them elsewhere. Verse numbers are drawn raised, as ProPresenter shows them, without changing the layout.
- **Issues are on the slide,** each naming its box: text that overflows is outlined in red, with the lines that won't show dimmed; a tight fit has a small caution label (not an outline, so it can't be taken for ProPresenter's own yellow overflow rectangle); a part of a split verse shows which part it is (`2/3`); a missing counterpart marks the empty language. The same marks, counted, are in the group's header and on the entry's row.
- **Size:** a slider and ⌘+ / ⌘− change the thumbnails' size; Space shows the selected slide as large as the pane allows, and ← → move on from there.
- **Later:** in the large view of a slide, click between two verses to break there, and on the gap between two slides to join them (PRV-3 → SPL-4).

#### 5. Export, a sheet over the workspace

- **Job:** get one file out, and into ProPresenter, knowing what is in it.
- **Opening it:** `Export…` in the toolbar or ⌘E.
- **What is on it:** the presentation's name (default: `Bible Verses` and the date); the folder (default `~/Documents/BibleSlides/`, remembered); one line on what will be written (`6 groups, 12 slides`); what needs a look before saving (entries left out because they weren't read; slides that overflow), each a link back to its place, with a tick to leave the unread entries out; the ProPresenter version the file is written for, and a warning when the installed one differs (PL-3).
- **A folder inside ProPresenter's own folders is refused** in the sheet, with the reason, before anything is written (PL-2).
- **After saving,** the sheet shows the file: `Show in Finder`, and the saved file's icon to drag straight into ProPresenter's library or playlist. `Done` (↩) closes it. A file of that name is replaced only after asking.
- **States:** nothing to export (every entry needs attention); saving failed (the reason, in the sheet); the validator refused the file (what it found: this is a defect in the app, and the sheet says so instead of writing a file ProPresenter would half-read).

#### The inspector: the list's settings

- **What is in it:** the same controls as on the Paste screen, and more: the translation for language 1 and for language 2; which of them the list is typed in, when they number verses differently; the splitting mode; the reference text (this slide's verses, or the whole passage); verse numbers on or off; whether the reference box follows the text.
- **A change replans the whole list at once.**
- **Later, in the same place:** the theme and its saved mappings (TH-3, TH-4), the reference on the last slide only or none (OUT-9), the translation's name on the slide (OUT-13), and more translations (SRC-4, SRC-5).

#### What holds for every screen

- **Confirming the list (IN-6):** an entry that was read as meant needs nothing; leaving it is confirming it. An entry that needs attention is fixed or removed in the list, or left out on purpose: the Export sheet names every entry it would leave out, and saving asks for a tick next to them. So no file is written from a list nobody looked at.
- **Plain keys belong to the pane that has the focus.** Space, ⌫, the arrows and the digits act on the list or the preview only while that pane has the focus, never as menu shortcuts, so typing `Ин 3` in a field types.

- **The app's state is one model,** tested without the UI: the job, the loaded translations and theme, the last output, the selection. Views read it and send it actions; no view computes anything. Every change replans in the background and the screens follow.
- **Words:** every error explains itself in one plain sentence, written where the error is defined (the core's in the core, the format's in the format module). The command-line tool and the app both print those sentences, so the two never disagree.
- **Screenshots without the screen:** the app can be started so that it walks through its states (paste, workspace with issues, builder open, large slide, inspector, export sheet) and writes a picture of each window and sheet to a folder, drawn by the window itself, which needs no screen-recording permission. That is the smoke test of every screen, and what a design review looks at.

### Command-line tool

`slides-cli` is built ([cli](../system/cli.md)): `make`, `--print-deck` and `fit-check`. It stays as the tool for regression runs and for checks on another Mac.

### Safety (PL-2)

The command-line tool's part is built ([cli](../system/cli.md#safety-pl-2)): `OutputLocation.check(_:home:)` refuses any path inside ProPresenter's folders, by path and by the folder's identity, and the tool reads its theme from a temporary copy. The app's part is still to build:

- **Read-only toward ProPresenter.** The app never writes under `~/Documents/ProPresenter`, `~/Library/Application Support/RenewedVision` or `/Library/Application Support/RenewedVision`.
- **Themes are copies.** A theme is read from a copy in the app's cache.
- **Output folder.** Output goes to a folder you choose; the app asks `OutputLocation.check` before writing there.

### Build and packaging

- **Toolchain:** Xcode 27.2 is installed but not selected. Run with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.
- **Tests:** Swift Testing.
- **The `.app`:** a small script wraps the SwiftUI target into a `.app` and signs it ad hoc. It is copied to the Mac mini, where Gatekeeper may ask once whether to open it.

## Decisions

| What | Why |
|---|---|
| A command-line tool before the app | It proves the risky path (parse → fit → write → import) without any UI work, and stays useful for regression runs |
| One styler output for measuring, preview and RTF | A preview that differs from the export is the worst possible bug here |
| Logic only in `SlidesCore` | Tests need no UI, and a later web page (backlog) could reuse the core |
| One working window: the list and the slides side by side, export as a sheet | A wizard makes every fix a trip back; with both in view each fix shows its slides at once, and replanning is fast enough to do on every change |
| The builder is a panel that stays open, not a menu | The pain it answers is ProPresenter's hover menu that closes when the mouse slips |
| Native controls and the system look | The operator is in a task under time pressure; familiar controls need no learning, and macOS gives keyboard access, dark mode and accessibility with them |
| The app writes pictures of its own screens | A screen capture needs a permission and a visible window; pictures written by the app work in any run, so every screen is checked every time |

## Open questions

- **Deployment target:** the app needs macOS 14 or later (`@Observable`, the inspector). Whether the Mac mini runs that is still to be checked there ([E01-T05](../tickets/E01-spikes/T05-mac-mini-fit-check.md) notes its version).
- **The language of the app's own words:** English for now, like ProPresenter's labels the docs quote. Say so if the operator's screen should be in Russian.
- **The app's name:** `Bible Slides`, after the export folder the design already names.
