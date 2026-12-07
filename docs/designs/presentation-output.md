# Presentation output

This design writes the planned slides as one `.pro` presentation. Each slide is a copy of a layout from the church's theme. Each reference becomes a group with its own color. The deck model, the styler, the writer, the validator, the version check, the job, the two-language path (OUT-4) and the reference box that follows the text (OUT-18) are built: [model](../system/model.md#deck-sourcesslidescoredeck) and [format](../system/format.md#writing-a-presentation-propresentationfile), [planning](../system/planning.md#the-job) and [the reference box](../system/planning.md#the-reference-box-follows-the-text-out-18). This design keeps what is still open. The file format is described in [format](../research/2026-12-07-pro-file-format.md); the output path is set by [0002](../decisions/0002-output-is-a-pro-file.md).

Covers: OUT-6, OUT-9, OUT-12, OUT-13, TH-3, TH-4, PL-3.

## Design

### Theme and slots (TH-3, TH-4)

Reading a theme, the slots, `SlotPreset`, `SlotMapping` and the two `Basic theme` presets (TH-1, TH-2) are built: [model](../system/model.md) and [format](../system/format.md). Still to build:

- **Any theme (TH-3).** The app reads a theme file you choose (from a copy, as always) and lists its layouts with their text boxes: each box's name, or `Text box 3` for an unnamed one, with its font size and frame. For one language and for two you pick a layout and say which box is which slot: verse and reference, per language. The screen is in [app](app.md#the-theme-sheet-th-3-th-4).
- **A first guess.** A new mapping is filled in before you touch it. The layout is the first whose boxes are named as `Basic theme` names them, else the first with enough text boxes. Its boxes are taken by name where the names fit, else by shape: the largest text boxes by area are the verse boxes, in language order from the top (ties by top, then left), and a verse box's reference box is the nearest text box that isn't a verse box and whose top is at or below the verse box's middle. Where the shape gives no reference box, that slot stays empty and the guess says it is incomplete. A guessed mapping says that it is a guess.
- **What a mapping must have:** a verse box and a reference box for each language it serves, all different boxes of one layout. A mapping that lacks one can't be used, and the sheet says which slot is missing. A verse box that isn't top-aligned, or that shrinks its text, works, with a note: the reference box won't follow the text ([planning](../system/planning.md#the-reference-box-follows-the-text-out-18)).
- **Presets (TH-4).** A mapping is saved under a name (`RU only`, `RU + EN`) as a `SlotPreset` with its UUIDs filled in. `SlotPreset` keeps its shape; the app's store wraps each one with an ID of its own and the theme file it was made for, written relative to the home folder so the file can be carried to the Mac mini. The store is one JSON file in the app's own folder (`~/Library/Application Support/Bible Slides/presets.json`; never inside ProPresenter's folders, and tests and the screenshot run are given another folder). The two built-in presets belong to `Basic theme` and can't be changed or removed.
- **One theme, two presets.** The theme file stays the one file the app reads, chosen as today. Presets are offered for that theme file only. The list's settings hold the ID of the preset for one language and of the one for two; the job already takes both presets (`Job.Resources`). An ID that isn't in the store (another Mac, a deleted preset, an undo back to one), or whose preset was made for another theme file, falls back to the built-in preset, and the inspector shows which preset is really in use. On a theme the built-in preset doesn't fit, that is the problem bar's error, with `Edit Mapping…`.
- **Command-line tool:** `--preset <file>` reads one saved mapping from a JSON file for the run, for regression runs over another theme.
- **A preset that no longer fits:** the theme was edited in ProPresenter and a box is gone or renamed. Resolving is by UUID first and then by name, as built, and what can't be resolved is the typed error the app already shows in its problem bar, now with `Edit Mapping…` next to it.
- **Not built:** pre-filling from the mapping ProPresenter itself remembers. It is kept in a preferences file that also holds passwords, and the app stays away from that file.

### Model and interfaces

Built: the theme model, the deck model (`Deck`, `BoxText`) and the styler ([model](../system/model.md)), the theme reader, the writer with its validator, and `ProPresenterVersion` ([format](../system/format.md)).

The planner fills the deck's slides, a verse without a counterpart in one language leaving that box empty ([planning](../system/planning.md#the-slide-planner-sourcesslidescoreplanning)). Still to add: the two reference modes of OUT-9 ([below](#text-on-a-slide)).

### Writing the file

The writer is built ([format](../system/format.md#writing-a-presentation-propresentationfile)). Still open:

- **Version:** the app shows `ProPresenterVersion.target` and warns when `ProPresenterVersion.check()` is not `.matches` (PL-3); the check is built ([format](../system/format.md#the-propresenter-version-propresenterversion)).

### Text on a slide

Verse numbers (OUT-10), the reference modes `slide` and `passage` (OUT-8) and the label (OUT-7) are built: [planning](../system/planning.md#what-a-slide-holds). Still to build:

- **Reference box (OUT-9):** two more values of `ReferenceMode`:
  - `last`: the reference box of the group's last slide holds the whole passage's reference, each language in its own book names and numbers; every other slide's reference boxes are `BoxText.empty`;
  - `none`: every reference box is empty.

  An empty reference box never stops a join and is never flagged; the label and the group's name are what they were (OUT-7, OUT-5). In `last`, the last slide shows the whole reference in every language, also in one that has no verse on that slide, and that language's box stays in its place. In `last`, the join rule treats the last slide's reference like the mode `passage` does: its text doesn't depend on the slide's verses. A reference box that is empty doesn't move (OUT-18). The command-line tool's `--reference` takes `last` and `none`; the inspector's picker gets the two values.
- **Later:** the translation name in the reference box (OUT-13).

### The job

The job, its list entries, the palette and the groups it builds are built ([planning](../system/planning.md#the-job)). Still to build:

- **Saving a job:** the list, its entries and their settings kept between sessions.

### Colors (OUT-6)

Colors cycle through the app's own palette of eight distinct colors, or an entry takes its own; both are built ([planning](../system/planning.md#the-deck-it-builds)). Still to build:

- **Command-line tool:** an optional color per entry, as an option (`--color 2=#3A7BD5`).
- **App:** a color picker per group.

### Checking and exporting

- **Validator:** built; the writer returns only bytes it passes ([format](../system/format.md#checking-a-presentation-issuesinthemefile)).
- **Export:** the file is saved to a folder you choose (default `~/Documents/BibleSlides/`).

### Delivery to ProPresenter

Every option starts from the same `.pro` file. They differ only in how the file gets into a library and a playlist.

| Option | Steps for you | What the app needs | Risk |
|---|---|---|---|
| A. Import dialog | `File ▸ Import ▸ File…`, pick the file. The dialog already asks for a library and, optionally, a playlist | Nothing | None |
| B. Drag into ProPresenter | Drag the saved file from the app window into the library or playlist | Nothing (the app offers the saved file for dragging) | None; ProPresenter has to accept the drop (unverified) |
| C. Write into a library folder | None, if ProPresenter picks the file up while it runs | Write access to `~/Documents/ProPresenter/Libraries/<library>/` | ProPresenter keeps an index (`LibraryData`); whether it notices new files is unverified, and a bad write touches the church's library |
| D. C + API playlist | None: the presentation appears in the library and in the chosen playlist | C, plus `PUT /v1/playlist/{id}` on the local API, which must be enabled, has no password and replaces the whole playlist | All of C's risk, plus the API's |

- **What A or B already covers.** The import dialog already puts the file into a chosen playlist. So the API alone saves no step: D only pays off if C works.
- **Chosen:** B, dragging the file from the app into ProPresenter; A always works as a fallback. C and D are not built (OUT-14, OUT-15).
- **ProPresenter 22 likely rules out C.** It reportedly keeps the library in a SQLite workspace store and ignores files changed in `Libraries/`, while importing the same file still works ([libraries](../research/2026-12-07-pro-libraries.md)). We run 21.2, but C would break when the church updates.

## Decisions

| What | Why |
|---|---|
| Presets store name and UUID, and resolve by UUID first | It is what ProPresenter's own mapping stores; names alone can't tell apart unnamed or same-named boxes, and changing a saved preset's shape later would break the saved ones |
| Saved presets live in one file in the app's own folder, with the theme file each was made for | A preset is small and personal to this Mac; one readable file is easy to back up and to carry to the Mac mini |
| The app guesses a mapping by names, then by shape, and says it is a guess | Most themes follow the same shape as `Basic theme`; a wrong guess costs one look, an empty sheet costs four choices |
| No reading of ProPresenter's own remembered mapping | It sits in a preferences file with passwords in plain text |
| A palette of our own, eight distinct colors | Adjacent groups must be told apart at a glance; ProPresenter's settings are never copied into the repo |

## Open questions

None.
