# Presentation output

This design writes the planned slides as one `.pro` presentation. Each slide is a copy of a layout from the church's theme. Each reference becomes a group with its own color. The deck model, the styler, the writer, the validator, the version check, the job, the two-language path (OUT-4) and the reference box that follows the text (OUT-18) are built: [model](../system/model.md#deck-sourcesslidescoredeck) and [format](../system/format.md#writing-a-presentation-propresentationfile), [planning](../system/planning.md#the-job) and [the reference box](../system/planning.md#the-reference-box-follows-the-text-out-18). This design keeps what is still open. The file format is described in [format](../research/2026-12-07-pro-file-format.md); the output path is set by [0002](../decisions/0002-output-is-a-pro-file.md).

Covers: OUT-6, OUT-12, OUT-13, TH-3.

## Design

### Theme and slots (TH-3)

Built: reading a theme, the slots, `SlotPreset`, `SlotMapping` and the two `Basic theme` presets (TH-1, TH-2), the listing of a theme's boxes, the first guess, the check of a mapping and the presets store (TH-4) ([model](../system/model.md#any-themes-boxes-the-first-guess-and-the-check-th-3), [format](../system/format.md)); the model's preset choice, with its fall-back and `offersMapping` ([app](../system/app.md#the-presets-in-use-th-4)); the command-line tool's `--preset` ([cli](../system/cli.md#a-saved-mapping---preset)). Still to build, the theme sheet (TH-3, [app](app.md#the-theme-sheet-th-3-th-4)):

- **Any theme.** The app reads a theme file you choose and shows `layout.textBoxes` per layout: each box's shown name with its font size and frame. For one language and for two you pick a layout and say which box is which slot: verse and reference, per language.
- **The first guess** fills a new mapping (`theme.guessedMapping(languages:)`, or `layout.guessedMapping` when you pick another layout), and the sheet says that it is a guess, and incomplete when slots are missing.
- **The check** (`check(in:languages:)`): a mapping with problems can't be used, and the sheet says which slot, with the problem's sentence; a note is shown, not an error.
- **Saving:** a mapping is saved under a name (`RU only`, `RU + EN`) in the store, renamed, replaced or deleted there; the built-in presets can't be changed.
- **The inspector** shows which preset is really in use (`presetInUse(languages:)`, with `fellBack`).
- **`Edit Mapping…`** in the problem bar, wherever `problemNotice.offersMapping` is true: on a theme the built-in preset doesn't fit, or a saved preset that no longer fits (the theme was edited in ProPresenter and a box is gone or renamed).
- **Not built:** pre-filling from the mapping ProPresenter itself remembers. It is kept in a preferences file that also holds passwords, and the app stays away from that file.

### Model and interfaces

Built: the theme model, the deck model (`Deck`, `BoxText`) and the styler ([model](../system/model.md)), the theme reader, the writer with its validator, and `ProPresenterVersion` ([format](../system/format.md)).

The planner fills the deck's slides, a verse without a counterpart in one language leaving that box empty ([planning](../system/planning.md#the-slide-planner-sourcesslidescoreplanning)).

### Writing the file

The writer is built ([format](../system/format.md#writing-a-presentation-propresentationfile)), and the version it writes for, with the app's version line and its warning (PL-3: [format](../system/format.md#the-propresenter-version-propresenterversion), [app](../system/app.md#exporting-the-export-sheet)). Nothing of it is left to build.

### Text on a slide

Verse numbers (OUT-10), the reference modes `slide`, `passage` (OUT-8), `last` and `none` (OUT-9) and the label (OUT-7) are built: [planning](../system/planning.md#what-a-slide-holds). Still to build:

- **The translation name (OUT-13).** One list setting, `showTranslationName`, next to `showVerseNumbers` in the `Job`'s settings and in `SlidePlanInput`; off by default. When it is on, each language's reference box text ends with a space and that translation's abbreviation in parentheses: `Иоанна 3:16 (Синод.)`, `John 3:16 (KJV)`, `От Иоанна 3:16 (RST)`.
  - **The abbreviation** is `TranslationInfo.shortName`, which every translation already has, so no field is added. The bundled Synodal's is `Синод.` and the KJV's `KJV`; an installed Bible's is its file's `abbreviation` (`RST`, `KJ21`); an imported one's is what you confirmed on import ([references](references-and-verses.md#a-file-you-supply-src-5)).
  - **Where:** in every reference mode that shows a reference: `slide`, `passage`, and `last` on its last slide. `none` shows nothing, and a reference box with no text (no verse in that language) stays empty: never a name alone.
  - **Unchanged:** the slide labels (OUT-7), the group names and the review rows name the verses only.
  - **Measured like any reference:** the longer text is what the planner measures, so in mode `slide` it can stop a join by the rule that is built ([planning](../system/planning.md#which-units-share-a-slide)), and a reference that no longer fits is flagged `overflow`.
  - **App:** a `Translation name` switch in the inspector's `Slides` section, after `Verse numbers` (one more control of `ListSettingsControls`' `.slideText`), remembered as `showTranslationName`; a change replans and is one undo step.
  - **Command-line tool:** `--translation-name`. `--print-deck` prints the box text with the name, so a regression diff shows it.

### The job

The job, its list entries, the palette and the groups it builds are built ([planning](../system/planning.md#the-job)). Still to build:

- **Saving a job:** the list, its entries and their settings kept between sessions.

### Colors (OUT-6)

Colors cycle through the app's own palette of eight distinct colors, or an entry takes its own; both are built ([planning](../system/planning.md#the-deck-it-builds)). Still to build:

- **Command-line tool:** an optional color per entry, as an option (`--color 2=#3A7BD5`).
- **App:** a color picker per group.

### Checking and exporting

- **Validator:** built; the writer returns only bytes it passes ([format](../system/format.md#checking-a-presentation-issuesinthemefile)).
- **Export:** built: the Export sheet saves the file to a folder you choose ([app](../system/app.md#exporting-the-export-sheet)).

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
| The translation name is the abbreviation in parentheses after the reference, in the reference box only | It names the translation without a box of its own, in any theme; labels and group names name the verses, which is what the operator looks for |
| The abbreviation is the existing `shortName` | Every translation already carries one; a second field would say the same thing twice |

## Open questions

- **The Synodal's abbreviation on the slide:** `Синод.`, its `shortName` today. Another form (`СИНОД`) is one value in its recipe and a rebuild of its data file.
