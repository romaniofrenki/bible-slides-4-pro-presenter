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

**How the window works.** It starts on Paste. Reading the list opens the workspace: the reviewed list on the left, the slides on the right, both always in view, so every fix shows its slides at once. Export is a sheet over the workspace. There is no wizard and no "back": the list stays editable until the file is saved, and after.

```
┌ Toolbar: [New List]   Language 1 ▾  Language 2 ▾   Splitting ▾   Options ▾          [Export…] ┐
├───────────────────────────────┬──────────────────────────────────────────────────────────────┤
│ Review (the list)             │ Preview (the slides)                                         │
│  ✓ Иоанна 3:16-17   2 slides ●│  ● Иоанна 3:16-17                                            │
│  ✓ Псалом 22:1-6    4 slides ●│   ┌───────┐ ┌───────┐                                        │
│  ⚠ Нечто 1:1                  │   │ slide │ │ slide │                                        │
│     no book called "Нечто"    │   └───────┘ └───────┘                                        │
│  ? 1. Ин 3:16                 │   Иоанна 3:16  Иоанна 3:17                                   │
│     [Иоанна] [1 Иоанна]       │  ● Псалом 22:1-6                                             │
│ ─────────────────────────────│   ┌───────┐ ┌───────┐ ┌───────┐ ┌───────┐                    │
│ [ Add a reference…          ] │   …                                                          │
└───────────────────────────────┴──────────────────────────────────────────────────────────────┘
```

#### 1. Paste

- **Job:** get the list in, with as little as one paste and one key.
- **What is on it:** a large text area with the caret in it and a line of placeholder text that shows the forms it reads (`Ин 3:16; Притчи 9:1-6`); under it the translation for language 1, the translation for language 2 (default: none), and the splitting mode; the button `Read the List` (⌘↩). A text file dropped on the window fills the text area.
- **When the two translations number verses differently,** one more choice appears: which of them the list is typed in (IN-9). Otherwise it isn't shown.
- **States:** empty (the button is off); text typed; a theme that can't be found or read. That last one is not an error dialog: the screen says which file it looked for and offers `Choose Theme File…`, since nothing can be measured without the theme.
- **It remembers** the translations, the mode and the options from last time. It never remembers the list.

#### 2. Review (IN-6), the left side of the workspace

- **Job:** see at a glance which entries were read as meant, and fix the others without leaving the keyboard.
- **A row** is one entry of the list: a status mark, the reference as it was read (`Иоанна 3:16-17`, in language 1's book name), its slide count, a mark when one of its slides has an issue, and its group's color. When an entry wasn't read as typed, the typed text is shown under it.
- **An entry that needs attention** says why in one plain sentence under its text, and offers the fix where there is one: an ambiguous book shows its candidates as buttons; a verse that doesn't exist names the chapter's last verse. These rows are marked in the list and counted in the toolbar (`2 need attention`), and `Next Issue` (⌘') walks through them.
- **Fixing** an entry: ↩ on a row makes its text editable in place, with the builder open under the list; ↩ again reads it. The entry keeps its color and its breaks.
- **Adding:** the field at the foot of the list takes a typed reference (↩ adds it after the selected entry) or opens the builder. Pasting several lines into it adds them all.
- **Selection** (↑ ↓) scrolls the preview to that entry's group, and clicking a slide selects its entry.
- **Empty workspace** (every entry removed): the list says so and the add field keeps the focus.
- **Later:** reorder and delete (IN-8); suggestions for a misspelled book (IN-5); a splitting mode per entry (SPL-7).

#### 3. The reference builder (IN-10), under the list while adding or fixing

- **Job:** pick a reference without knowing how the translation spells its books, with lists that stay open: the opposite of ProPresenter's hover menu.
- **Three columns, always visible while it is open:** books (a filter field over the list of 66 in the translation's own names; typing filters by our whole table of names, so `ин`, `john` and `от иоанна` all find John), chapters (a grid of numbers), verses (a grid of numbers; a second click or a drag makes a range). Only chapters and verses the translation has are offered.
- **Keyboard:** type to filter books, ↓ ↑ to move, → or ↩ to go on to chapters; type a chapter number; type `16` or `16-18` for the verses; ↩ adds the reference and keeps the builder open on the same book for the next one. Esc closes it.
- **The line above the columns** shows the reference as it will be read while it is built (`Иоанна 3:16-18`).

#### 4. Preview (PRV-1, PRV-2), the right side of the workspace

- **Job:** see every slide as ProPresenter will show it, and spot the ones that need a decision.
- **Groups in list order.** A group's header carries its color (a color well: the palette's colors first, then the system picker), its name, and its slide count. Under it its slides flow in rows, each a thumbnail at the slide's real proportions with its label below and the group's color under the label, as in ProPresenter's own grid.
- **A slide is drawn from the deck:** each box in its frame, the text as the styler draws it, on the black that ProPresenter shows behind a transparent slide. What is drawn is what was measured and what will be written.
- **Issues are on the slide,** each naming its box: text that overflows is outlined in red, with the part that won't show dimmed; a tight fit has a yellow mark; a part of a split verse shows which part it is (`2/3`); a missing counterpart marks the empty language. The same marks, counted, are in the group's header and on the entry's row.
- **Size:** a slider and ⌘+ / ⌘− change the thumbnails' size; Space shows the selected slide as large as the pane allows, and ← → move on from there.
- **Later:** click between two verses to break or join them (PRV-3 → SPL-4).

#### 5. Export, a sheet over the workspace

- **Job:** get one file out, and into ProPresenter, knowing what is in it.
- **What is on it:** the presentation's name (default: `Bible Verses` and the date); the folder (default `~/Documents/BibleSlides/`, remembered); one line on what will be written (`6 groups, 12 slides`); what needs a look before saving (entries left out because they weren't read; slides that overflow), each a link back to its place; the ProPresenter version the file is written for, and a warning when the installed one differs (PL-3).
- **A folder inside ProPresenter's own folders is refused** in the sheet, with the reason, before anything is written (PL-2).
- **After saving,** the sheet shows the file: `Show in Finder`, and the file's icon to drag straight into ProPresenter's library or playlist. `Done` (↩) closes it. A file of that name is replaced only after asking.
- **States:** nothing to export (every entry needs attention); saving failed (the reason, in the sheet); the validator refused the file (what it found: this is a defect in the app, and the sheet says so instead of writing a file ProPresenter would half-read).

#### What holds for every screen

- **The app's state is one model,** tested without the UI: the job, the loaded translations and theme, the last output, the selection. Views read it and send it actions; no view computes anything. Every change replans in the background and the screens follow.
- **Words:** every message comes from the same plain sentences the command-line tool prints, so the two never disagree.
- **Screenshots without the screen:** the app can be started so that it walks through its states (paste, workspace with issues, builder open, large slide, export sheet) and writes a picture of each to a folder. That is the smoke test of every screen, and what a design review looks at.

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

- **Deployment target:** which macOS version does the Mac mini run? The app's minimum macOS version follows from it (`@Observable` needs macOS 14).
- **The language of the app's own words:** English for now, like ProPresenter's labels the docs quote. Say so if the operator's screen should be in Russian.
- **The app's name:** `Bible Slides`, after the export folder the design already names.
