# Presentation output

This design writes the planned slides as one `.pro` presentation. Each slide is a copy of a layout from the church's theme. Each reference becomes a group with its own color. The deck model, the styler and the writer are built: [model](../system/model.md#deck-sourcesslidescoredeck) and [format](../system/format.md#writing-a-presentation-propresentationfile). This design keeps what is still open. The file format is described in [format](../research/2026-12-07-pro-file-format.md); the output path is set by [0002](../decisions/0002-output-is-a-pro-file.md).

Covers: IN-7, OUT-3 to OUT-10, OUT-12, OUT-13, OUT-18, TH-3, TH-4, PL-3.

## Design

### Theme and slots (TH-3, TH-4)

Reading a theme, the slots and the two `Basic theme` presets (TH-1, TH-2) are built: [model](../system/model.md) and [format](../system/format.md). Still to build:

- choose any theme and map its boxes in a screen (TH-3);
- save mappings as presets (TH-4): a saved preset is a `SlotPreset` with UUIDs filled in;
- pre-fill from the mapping ProPresenter itself remembers.

### Model and interfaces

Built: the theme model, the deck model (`Deck`, `BoxText`) and the styler ([model](../system/model.md)), the theme reader and the writer ([format](../system/format.md)). Still to build in the format module:

| Entry point | What it does |
|---|---|
| `ProPresentationFile.data(for: Deck, themeFile:)` | Built without the check. Still to add: check the bytes with the validator, and throw the issues instead of returning a bad file. `issues(in: Data, themeFile:)` runs the same check on any bytes |
| `ProPresenterVersion.target`, `.installed()` | The one version the files are stamped with (today an internal constant of the writer), and the version of the ProPresenter found on this Mac (or none). Comparing the two is the warning of PL-3 |

`ProPresenterVersion.installed(in:)` finds ProPresenter by its bundle identifier, because the app's folder name says nothing (it is still `ProPresenter 14.20.03.app`); it takes the folders to search, so tests point it at made-up bundles.

The planner fills the deck's slides: it puts each text in its box, and leaves a box empty with `BoxText.empty` for `last` and `none` (OUT-9) and for a verse without a counterpart in language 2.

### Writing the file

The writer is built ([format](../system/format.md#writing-a-presentation-propresentationfile)). Still open:

- **Groups from references:** one group per reference, named after the reference in language 1 (OUT-5), with its color (OUT-6). The groups follow the order of the list, and repeated references get their own groups (IN-7); the writer already keeps same-named groups apart.
- **Version:** the app shows the target version and warns when the installed ProPresenter differs (PL-3).

### Text on a slide

- **Verse numbers (OUT-10):** each verse starts with its number as a raised superscript, just as ProPresenter shows them. A setting turns them off. A slide that holds a second part of a split verse does not repeat the number.
- **Reference box (OUT-8, OUT-9):** offers four modes:
  - `slide` (default): only the verses on this slide (`Притчи 9:1-2`);
  - `passage`: the whole reference on every slide; ProPresenter's `Passage Each`;
  - later: `last`, the whole reference on the last slide only;
  - later: `none`.

  Each language uses its own book names (SRC-7).
- **Label (OUT-7):** the verses on the slide, in language 1 (`Притчи 9:1-2`).
- **Later:** the translation name in the reference box (OUT-13).

### Reference box follows the text (OUT-18)

The planner has both boxes and the measured height of the verse text on every slide, so it is the planner that sets the frame.
- **Moving the box:** the reference box's frame moves up to the verse box's top + text height + the gap the layout has between the two boxes. It never moves below its position in the layout. A verse box whose text is not top-aligned keeps its reference box where it is.
- **Where the change lives:** in the `Deck`, as an optional frame per box; the writer already writes it into the copied element's bounds. The preview draws it the same way.
- **Two languages:** only each language's reference box moves; the verse blocks stay where the layout puts them.

### The job

`Job` is the list as the user works on it, and the one call that turns it into a deck. The command-line tool and the app both use it; neither repeats the wiring.

- **`ListEntry`:** one entry of the list: an ID that never changes, its text, and what belongs to this entry alone: its splitting mode if it has one (SPL-7), its break overrides (SPL-4) and its color (OUT-6). Reordering, deleting or correcting an entry (IN-6, IN-8) keeps the ID and whatever hangs on it. A job made from pasted text gives every entry of the list its own `ListEntry`, with the entry's text as it would stand on a line of its own: an entry that took its book from the one before it gets that entry's book name, as typed, in front (`Ин 3:16; 4:1` gives `Ин 3:16` and `Ин 4:1`). The parser hands this text out with each entry.
- **`Job`:** the presentation's name, the entries in order, and the list's settings (default splitting mode, reference mode, verse numbers).
- **`job.build(with:)`** takes what the job needs from outside (the verse sources and the one the list is typed in, the theme, the slot preset for one language and the one for two, the measurer, the palette; the presets default to the two built in for `Basic theme`) and gives the deck and a result per entry ID: planned (with its passage), not read (with the parser's outcome), or failed (with the passage's error). An entry that isn't planned is left out of the deck and never stops the others. Replanning after one change is the same call; it is fast enough that nothing is cached.
- **The deck it builds** has one group per planned entry, in the list's order, so a repeated reference gets its own group (IN-7). A group carries its entry's ID, so the preview knows which entry a click belongs to. It is named with the passage's reference text in language 1 (OUT-5), and takes the entry's color or else the next color of the palette (OUT-6).
- **The preset** follows the number of translations: one translation uses the preset for one language, two use the one for two.
- **Setting a break by verse:** breaks are stored by verse unit ID, which exists only once the passage is built. `passage.unitID(chapter:verse:)` finds the unit of a verse in the numbering the list is typed in, so the command-line tool builds once, turns its `--break` verses into unit IDs, and builds again; the preview has the IDs already.

### Colors (OUT-6)

- **Default:** colors cycle through a palette, ProPresenter's own group colors in order.
- **Command-line tool:** an optional color per entry, as an option (`--color 2=#3A7BD5`).
- **App:** a color picker per group.

### Checking and exporting

- **Validator.** Before the file is saved, the validator:
  1. decodes the output again;
  2. compares each cue's wrapper (cue, action, label, slide) with the set of fields of a cue that ProPresenter's Bible panel produced, and each slide's elements with the layout they were copied from in the theme file, so a theme other than `Basic theme` (TH-3) is checked against itself;
  3. checks that every UUID is unique and every RTF parses.
- **Export:** the file is saved to a folder you choose (default `~/Documents/BibleSlides/`).

### Delivery to ProPresenter

Every option starts from the same `.pro` file. They differ only in how the file gets into a library and a playlist.

| Option | Steps for you | What the app needs | Risk |
|---|---|---|---|
| A. Import dialog | `File ▸ Import ▸ File…`, pick the file. The dialog already asks for a library and, optionally, a playlist | Nothing | None |
| B. Drag into ProPresenter | Drag the file from the app window into the library or playlist | Nothing (a file promise in the app) | None; ProPresenter has to accept the drop (unverified) |
| C. Write into a library folder | None, if ProPresenter picks the file up while it runs | Write access to `~/Documents/ProPresenter/Libraries/<library>/` | ProPresenter keeps an index (`LibraryData`); whether it notices new files is unverified, and a bad write touches the church's library |
| D. C + API playlist | None: the presentation appears in the library and in the chosen playlist | C, plus `PUT /v1/playlist/{id}` on the local API, which must be enabled, has no password and replaces the whole playlist | All of C's risk, plus the API's |

- **What A or B already covers.** The import dialog already puts the file into a chosen playlist. So the API alone saves no step: D only pays off if C works.
- **Chosen:** B, dragging the file from the app into ProPresenter; A always works as a fallback. C and D are not built (OUT-14, OUT-15).
- **ProPresenter 22 likely rules out C.** It reportedly keeps the library in a SQLite workspace store and ignores files changed in `Libraries/`, while importing the same file still works ([libraries](../research/2026-12-07-pro-libraries.md)). We run 21.2, but C would break when the church updates.

## Decisions

| What | Why |
|---|---|
| Default reference mode `slide` | A joined slide shows exactly the verses on it |
| The writer validates and throws; there is no way to get unchecked bytes | A file that ProPresenter rejects or half-reads is the costliest failure, and no caller has a reason to skip the check |
| Presets store name and UUID, and resolve by UUID first | It is what ProPresenter's own mapping stores; names alone can't tell apart unnamed or same-named boxes, and changing a saved preset's shape later would break the saved ones |

## Open questions

None.
