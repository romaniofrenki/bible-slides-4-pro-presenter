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
### Screens (SwiftUI, Phase 2)

1. **Paste:** a text area, the translation for language 1 and language 2, and the splitting mode.
2. **Review (IN-6):** one row per line, showing how it was read and its status. A line is fixed, or a new one inserted, with the builder (IN-10): book → chapter → verses picked from large lists that filter as you type and stay open; only valid chapters and verses are offered. Later: drag to reorder and delete (IN-8).
3. **Preview (PRV-1, PRV-2):** the slides at their real proportions, grouped by reference, with a color picker per group. Overflowing and split verses are marked. Later: click between two verses to break or join them (PRV-3 → SPL-4).
4. **Export:** save the `.pro` file, show it in Finder, or drag it straight into ProPresenter.

### Command-line tool

`slides-cli` is the first user of the whole path, and stays as the tool for regression runs and for checks on another Mac.

| Command | What it does |
|---|---|
| `slides-cli make <list.txt> -o <file.pro>` | Reads the list, builds the deck and writes the presentation. Options: the theme file (default: the church's `Basic theme`), the translation, the splitting mode, the reference mode, verse numbers on or off, the presentation's name, and breaks for an entry: `--break 2=3,5` starts a new slide before verses 3 and 5 of entry 2. Entries are counted across the whole list, each `;` part being one, as the tool prints them; a verse is written with its chapter (`6:1`) when the entry spans chapters. A group's color is an option too (`--color 2=#3A7BD5`), so the list file holds nothing but references. It prints what happened to each entry and each slide's issues, and ends with an error code when an entry failed or the output path is refused |
| `slides-cli make … --print-deck` | Prints the deck as text instead of writing it, for regression diffs: groups, labels, texts, line counts and issues, but no measured heights, so the output is the same on every Mac |
| `slides-cli fit-check <oracle files>` | Measures ProPresenter's own split points with the app's measurer and reports the mismatches: the check for the Mac mini ([E01-T05](../tickets/E01-spikes/T05-mac-mini-fit-check.md)) |

The tool reads the theme from a copy it makes in a temporary folder, never from ProPresenter's folder itself.

### Safety (PL-2)

- **Read-only toward ProPresenter.** The app never writes under `~/Documents/ProPresenter` or `~/Library/Application Support/RenewedVision`.
- **Themes are copies.** A theme is read from a copy in the app's cache.
- **Output folder.** Output goes to a folder you choose. `OutputLocation.check(_:)` refuses any path inside ProPresenter's folders, following links; the command-line tool and the app both ask it before writing.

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

## Open questions

- **Deployment target:** which macOS version does the Mac mini run? The app's minimum macOS version follows from it (`@Observable` needs macOS 14).
