# Presentation output

This design writes the planned slides as one `.pro` presentation. Each slide is a copy of a layout from the church's theme. Each reference becomes a group with its own color. The file format is described in [format](../research/2026-12-07-pro-file-format.md); the output path is set by [0002](../decisions/0002-output-is-a-pro-file.md).

Covers: IN-7, OUT-2 to OUT-13, OUT-18, TH-1 to TH-4, PL-3.

## Design

### Theme and slots (TH-1 to TH-4)

- **Reading the theme:** the app reads a copy of the theme file (`rv.data.Template.Document`) and lists its layouts and their text boxes.
- **Slot mapping:** a mapping links each slot (verse or reference, in language 1 or 2) to a box UUID and name.
- **First version (TH-1):** a fixed preset for `Basic theme`:
  - `BibleVerses Regular`: `bibleVerse`, `Reference`;
  - `BibleVerses Double Lang`: `bibleVerse_main`, `reference_main`, `bibleVerse_de`, `reference_de`.
- **Box metrics (TH-2):** size, margins, font, paragraph style and capitalization are read from the theme, not configured by hand.
- **Later:**
  - choose any theme and map its boxes in a screen (TH-3);
  - save mappings as presets (TH-4);
  - pre-fill from the mapping ProPresenter itself remembers.

### Model and interfaces

The format module has three entry points, and the core gives it two models to work with: the `Theme` it reads into, and the `Deck` it writes from. Module layout: [app](app.md#modules).

**The theme model** (`SlidesCore/Theme`, plain values):

- **`Theme`:** the layouts of one theme file. **`Layout`:** an ID (the theme slide's UUID), a name, the canvas size and its text boxes. **`Box`:** an ID (the element's UUID), a name (may be empty: older themes have unnamed boxes), a frame and a `BoxStyle`.
- **`BoxStyle`:** everything that decides how text sits in the box (TH-2): font name and size, text color, alignment, vertical alignment, margins, line height multiple, line and paragraph spacing, kerning, capitalization, and whether the box shrinks text to fit.
- **`Slot`:** a role (`verse` or `reference`) for language 1 or language 2.
- **`SlotPreset`:** a name, a layout name, and a box name per slot. It is `Codable`, so a saved preset (TH-4) is the same type as the two built in for `Basic theme` (TH-1). `preset.resolve(in: theme)` gives a **`SlotMapping`** (a layout ID and a box ID per slot), or an error that names the missing layout or box.

**The deck model** (`SlidesCore/Deck`, plain values that can be compared and printed):

- **`BoxText`:** the content of one box as runs: verse number or text. It says what is in the box; the box's `BoxStyle` says how it looks.
- **`Deck`:** a name and its `DeckGroup`s. **`DeckGroup`:** a name, an optional color, a layout ID and its `DeckSlide`s. **`DeckSlide`:** a label, and per box ID a `BoxText` with an optional frame (OUT-18). Planning data (verse IDs, issues) joins the slide when the planner is built.

**The styler** (`SlidesCore/Typesetting`): `Styler.attributedString(for: BoxText, style: BoxStyle)` builds the one attributed string for a box. The writer turns it into RTF, the measurer measures it, and the preview draws it, so the three can't disagree. Anything that is only ProPresenter's way of drawing (verse numbers drawn smaller than written) is applied by the measurer and the preview on top of this string, never baked into it.

**The format module** (`ProPresenterFormat`):

| Entry point | What it does |
|---|---|
| `ProThemeFile(contentsOf:)`, `.theme` | Decodes a theme file and gives the `Theme`. It keeps the decoded file, because the writer copies layout slides from it |
| `ProPresentationFile.data(for: Deck, themeFile:)` | Writes the deck as `.pro` bytes, checks them with the validator, and throws the issues instead of returning a bad file. `issues(in: Data, themeFile:)` runs the same check on any bytes |
| `ProPresenterVersion.target`, `.installed()` | The one version the files are stamped with, and the version of the ProPresenter found on this Mac (or none). Comparing the two is the warning of PL-3 |

A deck refers to layouts and boxes only by ID, so the writer needs no slot mapping: the composer has already put each text in its box. A box of the layout that the deck gives no text for is copied as the theme has it.

### Writing the file

The app writes the file the same way ProPresenter's Bible panel does: it copies the layout and changes only what it must. For each planned slide:

1. **Copy the layout.** Deep-copy the layout's `base_slide` and give the slide and every element a fresh UUID.
2. **Set the text.** Fill each slot's `rtf_data` with the RTF of the styled string, and drop `custom_attributes`.
3. **Build the cue.** Wrap the slide in a cue with one slide action, and set its label (OUT-7).

For each reference, it builds one cue group with:
- a new UUID;
- the name of the reference in language 1 (OUT-5);
- its color (OUT-6);
- no `application_group_identifier`, so groups with the same name stay independent (to be confirmed by spike S1).

The groups follow the order of the list, and repeated references get their own groups (IN-7).

Finally, `application_info` is stamped with the one target version: the ProPresenter installed on the development Mac (21.2 now). The app shows that version, and warns when the installed ProPresenter differs (PL-3).

### Text on a slide

- **Verse numbers (OUT-10):** each verse starts with its number as a raised superscript, just as ProPresenter shows them. A setting turns them off. A slide that holds a second part of a split verse does not repeat the number.
- **Joined verses (OUT-11):** one paragraph, with the verses separated by a space.
- **Reference box (OUT-8, OUT-9):** offers four modes:
  - `slide` (default): only the verses on this slide (`Притчи 9:1-2`);
  - `passage`: the whole reference on every slide; ProPresenter's `Passage Each`;
  - later: `last`, the whole reference on the last slide only;
  - later: `none`.

  Each language uses its own book names (SRC-7).
- **Label (OUT-7):** the verses on the slide, in language 1 (`Притчи 9:1-2`).
- **Later:** the translation name in the reference box (OUT-13).

### Reference box follows the text (OUT-18)

The measurer already knows the height of the verse text on every slide.
- **Moving the box:** the writer moves the reference box's frame up to the verse box's top + text height + the gap the layout has between the two boxes. It never moves it below its position in the layout.
- **Where the change lives:** in the `Deck`, as an optional frame per box. The `.pro` adapter writes the frame into the cloned element's bounds, and the preview draws it the same way.
- **Two languages:** only each language's reference box moves; the verse blocks stay where the layout puts them.

### Colors (OUT-6)

- **Default:** colors cycle through a palette, ProPresenter's own group colors in order.
- **Command-line tool:** an optional color per line.
- **App:** a color picker per group.

### Checking and exporting

- **Validator.** Before the file is saved, the validator:
  1. decodes the output again;
  2. compares each cue's set of fields with a reference cue that ProPresenter's Bible panel produced;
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

### Library

swift-protobuf, with Swift types generated from the community `.proto` files (MIT). Unknown fields are kept, so files survive new ProPresenter versions. This choice depends on the [library research](../research/2026-12-07-pro-libraries.md) and on your approval of the package.

## Decisions

| What | Why |
|---|---|
| Copy the layout rather than build slides from scratch | It matches ProPresenter's own Bible slides field for field, and keeps any styling the theme has |
| No `application_group_identifier` on groups | ProPresenter's global groups link by that field; leaving it out keeps same-named groups independent |
| Default reference mode `slide` | A joined slide shows exactly the verses on it |
| The deck holds `BoxText` (runs), not attributed strings or RTF | The deck stays a plain value that tests compare and the command-line tool prints; one styler turns it into the string that is written, measured and drawn |
| `ProThemeFile` keeps the decoded theme; `Theme` carries no format data | The writer must copy layout slides field for field, and the core must not hold bytes it can't read ([0005](../decisions/0005-domain-model-and-one-format-module.md)) |
| The writer validates and throws; there is no way to get unchecked bytes | A file that ProPresenter rejects or half-reads is the costliest failure, and no caller has a reason to skip the check |
| Presets are layout and box names, resolved against a theme | Names are what ProPresenter's own mapping stores and what survives a theme being exported again; box UUIDs stay inside the resolved mapping |

## Open questions

None.
