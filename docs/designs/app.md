# App

The app has a core library with no UI, a command-line tool and a SwiftUI app. The modules, the data flow and the screens are below. Platform: [0001](../decisions/0001-native-macos-app-in-swift.md).

Covers: IN-6, IN-8, IN-10, PRV-3.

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
  BibleSources/         ZipArchive, RVBibleReader (SQLite3, read-only), USFMReader, TranslationImport, TranslationStore, TranslationCatalog (SRC-4, SRC-5)
  TranslationTools/     the recipe and the build-translation command that writes the bundled data files (not part of the app)
  slides-cli/           wiring: list in → .pro out; prints the Deck for regression diffs
  BibleSlidesUI/        the model and the screens (the shell is built: docs/system/app.md); the preview draws the Deck
  BibleSlides/          the app's @main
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

#### The inspector: the list's settings

- **Built:** the theme row, the list's controls, the reference text, verse numbers and the reference box's place ([app, the window](../system/app.md#the-window)).
- **Later, in the same place:** the `Translation name` switch in `Slides` (OUT-13, [output](presentation-output.md#text-on-a-slide)).

#### What holds for every screen

- **The design system:** every screen is built from the components and rules in [DESIGN.md](../../DESIGN.md), and adds to it what it introduces.
- **Confirming the list (IN-6):** an entry that was read as meant needs nothing; leaving it is confirming it. An entry that needs attention is fixed or removed in the list, or left out on purpose: the Export sheet names every entry it would leave out, and saving asks for a tick next to them. So no file is written from a list nobody looked at.
- **Plain keys belong to the pane that has the focus.** Space, ⌫, the arrows and the digits act on the list or the preview only while that pane has the focus, never as menu shortcuts, so typing `Ин 3` in a field types.
- **Words:** every error explains itself in one plain sentence, written where the error is defined (the core's in the core, the format's in the format module). The command-line tool and the app both print those sentences, so the two never disagree.

## Decisions

| What | Why |
|---|---|
| A command-line tool before the app | It proves the risky path (parse → fit → write → import) without any UI work, and stays useful for regression runs |
| One styler output for measuring, preview and RTF | A preview that differs from the export is the worst possible bug here |
| Logic only in `SlidesCore` | Tests need no UI, and a later web page (backlog) could reuse the core |
| One working window: the list and the slides side by side, export as a sheet | A wizard makes every fix a trip back; with both in view each fix shows its slides at once, and replanning is fast enough to do on every change |
| The builder is a panel that stays open, not a menu | The pain it answers is ProPresenter's hover menu that closes when the mouse slips |
| Native controls and the system look | The operator is in a task under time pressure; familiar controls need no learning, and macOS gives keyboard access, dark mode and accessibility with them |

## Open questions

- **Deployment target:** the app needs macOS 14 or later (`@Observable`, the inspector). Whether the Mac mini runs that is still to be checked there ([E01-T05](../tickets/E01-spikes/T05-mac-mini-fit-check.md) notes its version).
- **The language of the app's own words:** English for now, like ProPresenter's labels the docs quote. Say so if the operator's screen should be in Russian.
- **The app's name:** `Bible Slides`, after the export folder the design already names.
