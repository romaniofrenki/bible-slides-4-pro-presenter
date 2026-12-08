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

#### 1. Paste

Built: the text area, the translations and the typed-in choice (IN-9, `List numbered as`), `Verses per slide`, `Read the List`, `Open List…`, the dropped file and the missing-theme state ([app, the window](../system/app.md#the-window)). Nothing of it is left to build.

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

Built: the groups in list order with their color well, the slides drawn from the deck with the core's own layout, the marks, the sizes and the slide shown large ([app, the preview](../system/app.md#the-preview)). The issues are marked beside the slide, not on it: only an overflow is drawn on the picture (a red outline, the lines that won't show dimmed); a slide's other marks are on the line under its thumbnail, in words under the slide shown large, and counted in the group's header and on the entry's row. Left to build: breaks by hand in the large view ([below](#breaks-by-hand-in-the-preview-prv-3)).

#### 5. Export, a sheet over the workspace

Built: the name, the folder and its refusal (PL-2), what will be written, "Before you save" with its tick (IN-6), the version line (PL-3), saving, replacing, the failures, and the saved file with `Show in Finder` and its drag ([app, exporting](../system/app.md#exporting-the-export-sheet)). A slide's item selects that slide in the preview. Nothing of it is left to build.

#### The inspector: the list's settings

- **Built:** the same controls as on the Paste screen, and the reference text (`This Slide's Verses`, `Whole Passage`, `Last Slide Only`, `None`: OUT-8, OUT-9), verse numbers and whether the reference box follows the text; a change replans the whole list at once ([app, the window](../system/app.md#the-window)).
- **Later, in the same place:** the theme and its saved mappings (TH-3, TH-4, [below](#the-theme-sheet-th-3-th-4)), the `Translation name` switch in `Slides` (OUT-13, [output](presentation-output.md#text-on-a-slide)), and a `Translations…` row under the language pickers that opens the [Translations sheet](#the-translations-sheet-src-4-src-5).

#### Breaks by hand in the preview (PRV-3)

- **Job:** move a verse to the next slide, or pull it back, without leaving the slides.
- **Where:** the slide shown large (Space). Its verses are marked off: a thin mark at each place where one verse ends and the next begins, in the verse box of the first language that has both verses. The core's text layout gives the place: for each segment of a box's text, its range and where it starts on its line. The preview's grid shows the result at once.
- **With the mouse:** a click on the mark between two verses starts a new slide at the second one. Between two slides of a group in the grid, a small join handle sits in the gap; a click pulls the next slide's first verse back onto the slide before it. There is no handle between the parts of a cut verse. A verse's context menu has all four choices.
- **With the keyboard,** in the large view: ↑ ↓ move a verse cursor through the slide's verses, and on from the last verse to the next slide's first. `B` starts a new slide at the verse under the cursor, `J` joins it to the slide before (it is off unless the verse is its slide's first), `A` gives it a slide of its own, and ⌫ gives the verse back to the automatic rule. These plain keys act only while the large view has the focus; a line under the slide names them. The same four are in the `Slide` menu, with ⌥⌘B, ⌥⌘J, ⌥⌘A and ⌥⌘⌫; its items are off unless the large view has the focus.
- **What is shown:** a verse with a decision of its own carries a small pin, in the large view and as a count on the thumbnail and on the entry's row. A decision that changes nothing (a new slide where one starts anyway) shows its pin dimmed. `Clear Breaks` in the entry's menu removes all of an entry's decisions.
- **What it can't do** is said where the operator would try: a verse cut into parts shows its parts without lines between them, and the line above the slide says that a long verse is cut by the box, not by hand.
- **A forced join that doesn't fit** is flagged `overflow` as built; the join is still made, because the operator asked for it.
- Every decision is one undo step and stays with its entry through fixes.

#### The selected entry (SPL-7)

- **In the inspector,** under the list's settings, a section for the selected entry: its `Verses per slide` (`List Default`, then the three modes), its color, `Clear Breaks`. With no entry selected the section isn't shown.
- **The same choices** are in the row's context menu and in the `Entry` menu of the menu bar.
- A row whose mode differs from the list's says so in its secondary line (`Verses per slide: One`).

#### Moving entries (IN-8)

- Rows can be dragged to a new place, and ⌥⌘↑ / ⌥⌘↓ move the selected entry one place; both are in the `Entry` menu. Removing (⌫) and adding after the selection are built.
- A moved entry keeps its ID, color of its own, mode and breaks. A color that comes from the palette follows the group's place, as built, and the row's dot shows the new one at once.
- One move is one undo step.

#### Suggestions in the list (IN-5)

- An entry whose book isn't known shows up to three suggested books as the numbered buttons an ambiguous name already has, under the sentence `No book called "Иоана". Did you mean:`. A digit on the selected row, or a click, rewrites the entry with that book's name and reads it again; nothing is chosen without that.
- With no suggestion the row shows the sentence alone, and ↩ opens it for editing with the builder.

#### The builder with IN-3

- Once the parser reads whole chapters and ranges across chapters, the builder follows the text into them: a chapter typed without a verse lights the whole verse grid and the line above reads `Псалом 22`; a range that runs into the next chapter shows that chapter's grid with the range's end, and a click on a verse of another chapter while a first verse is set makes the range across.

#### The theme sheet (TH-3, TH-4)

- **Job:** point the app at another theme, once, and never think about it again.
- **Opening it:** `Theme…` in the inspector (the row shows the theme's name and the presets in use), the `Edit Mapping…` button of the problem bar, or the app menu.
- **What is on it,** top to bottom: the theme file (its name, `Choose…`: the one file the app reads, as today); a switch between `One Language` and `Two Languages`; the preset for that case (a pop-up of the presets made for this theme file: the built-in one where it fits, the saved ones, `New…`); then the mapping itself: the layout (a pop-up of the theme's layouts) and one pop-up per slot listing that layout's text boxes by name, font size and frame; beside them a picture of the layout with each mapped box outlined and named by its slot, drawn at the slide's proportions, and a sample slide drawn through the mapping with the real measurer.
- **A guessed mapping** is marked `Guessed from the theme. Check the boxes.` until something on it is changed or `Save` is pressed.
- **Saving:** `Save` keeps the changes to a saved preset; a built-in preset can't be changed, so there `Save As…` asks for a name. `Delete` removes a saved preset after asking; a preset in use by the list falls back to the built-in one.
- **States:** a file that isn't a theme (one sentence, the file's name); a layout with no text boxes; a mapping with a slot missing or a box used twice (the slot's row says so, `Save` is off); a preset whose theme file is gone (the sheet says which file it looked for and offers `Choose…`).
- **The sheet changes nothing in ProPresenter's folders:** the theme is read from a copy, as everywhere.
- Closing the sheet replans the list with the chosen presets. Choosing a preset for the list is one undo step; choosing the theme file is not undone, as today. Editing, saving and deleting presets are the store's and aren't undone.

#### The Translations sheet (SRC-4, SRC-5)

- **Job:** see which translations the app can use, add one from a file, and say how a translation numbers its verses, without leaving the list. The readers behind it are in [references and verses](references-and-verses.md#more-sources-src-4-src-5).
- **Opening it:** the `Translations…` row in the inspector's `Translations` section, under the language pickers, and `Translations…` in the app menu. It is a sheet over the window, built like the Export sheet ([DESIGN.md](../../DESIGN.md), Sheet).
- **What is on it,** top to bottom:
  - the heading `Translations`;
  - a list in three sections, `Bundled`, `ProPresenter` and `Imported`. Each row: the name, the abbreviation and the language (`Синодальный перевод`, `Синод.`, `ru`), and the numbering: plain text for a bundled translation, a pop-up (`Synodal (rsc)`, `English (eng)`) for the others. A row that can't be used shows the warning mark and its sentence instead of the numbering (`"New Russian Translation" is in ProPresenter's newer Bible format, which the app doesn't read yet`). Once a source has been loaded (chosen for the list), its notes are under its row in the secondary color (`Genesis 2:13 and 1 Kings 4:31 are given twice in the file and are left out`); the listing reads no verses, so a Bible never loaded shows none;
  - under `ProPresenter`, the folders it looked in, as the home-relative paths (`~/Library/Application Support/RenewedVision/RVBibles/v2`), and `No Bibles are installed in ProPresenter on this Mac.` when there are none;
  - under `Imported`, `Import…`, and `Remove…` on each imported row;
  - one row of buttons: `Done` (↩, ⎋ too) at the trailing edge.
- **Importing:** `Import…` opens the standard open panel for one file or folder (a translation file, a `.zip` or a folder of USFM files), as a sheet on the sheet. A file that can be read turns the sheet into the import step: what it holds (`66 books, 1,189 chapters, 31,102 verses`) and a form in columns with `ID`, `Name`, `Abbreviation`, `Language` and `Numbering`, filled with the draft's proposal; then `Cancel` and `Add` (↩, off while a field breaks its rule, and the line at the leading edge says which). `Add` keeps the translation and goes back to the list with its row selected. A file that can't be read is one sentence under `Import…` (`"notes.zip" holds no USFM files`); the USFM reader's error names the file and the line.
- **Removing:** `Remove…` asks `Remove "Translation"?` (`Its file is deleted from the app's folder.`, `Remove`, `Cancel`). It is off, with the help `The list uses this translation`, for a translation chosen for language 1 or 2 or as the list's numbering.
- **States:** no Bible installed in ProPresenter; an installed Bible that can't be read (each cause of the readers' table, with its sentence); a Bible listed as available that failed when it was loaded (now unavailable, with the sentence the problem bar shows); a loaded Bible with notes; nothing imported (`Imported` shows only `Import…`); an import refused; a draft whose ID is already used (`Add` off); the app's folder refused (inside ProPresenter's folders: the store's sentence at the top, and `Import…` off); the listing still running (a small spinner and `Looking for ProPresenter's Bibles…`).
- **Changes:** a numbering chosen on the sheet replans at once when the list uses that translation. Importing, removing and choosing a numbering are the store's and aren't undone, like editing presets. Closing the sheet keeps the list's choices; a translation imported there is offered in the pickers at once.
- **What it never does:** write, move or delete anything in ProPresenter's folders (an installed Bible is read through a copy in the cache, which goes when the read ends); keep an installed Bible's text, in the app's folder or anywhere else; install a translation into ProPresenter; open a network connection (SRC-6).

#### What holds for every screen

- **The design system:** every screen is built from the components and rules in [DESIGN.md](../../DESIGN.md), and adds to it what it introduces.
- **Confirming the list (IN-6):** an entry that was read as meant needs nothing; leaving it is confirming it. An entry that needs attention is fixed or removed in the list, or left out on purpose: the Export sheet names every entry it would leave out, and saving asks for a tick next to them. So no file is written from a list nobody looked at.
- **Plain keys belong to the pane that has the focus.** Space, ⌫, the arrows and the digits act on the list or the preview only while that pane has the focus, never as menu shortcuts, so typing `Ин 3` in a field types.
- **Words:** every error explains itself in one plain sentence, written where the error is defined (the core's in the core, the format's in the format module). The command-line tool and the app both print those sentences, so the two never disagree.

### Command-line tool

`slides-cli` is built ([cli](../system/cli.md)): `make`, `--print-deck` and `fit-check`. It stays as the tool for regression runs and for checks on another Mac.

### Safety (PL-2)

Built: the command-line tool's part ([cli](../system/cli.md#safety-pl-2)), the app's theme copy ([app](../system/app.md#the-theme-copy-pl-2)) and the Export sheet's refusal of ProPresenter's folders, by the same `OutputLocation.check` ([app](../system/app.md#exporting-the-export-sheet)). Nothing of it is left to build.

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
