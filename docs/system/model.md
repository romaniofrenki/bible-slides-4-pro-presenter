# Model

`SlidesCore` holds the app's own model: plain value types that never import `SwiftProtobuf` or the schema ([0005](../decisions/0005-domain-model-and-one-format-module.md)). The format module reads themes into it and writes decks out of it ([format](format.md)).

## Theme (`Sources/SlidesCore/Theme/`)

All types are public values, `Equatable` and `Sendable`.

| Type | What it is |
|---|---|
| `Theme` | The layouts of one theme file. `layout(id:)` finds one |
| `Layout` | One theme slide: `id` (the theme slide's UUID), `name`, `size` (the canvas, 1920×1080 in `Basic theme`) and its text `boxes`. `box(id:)` finds one |
| `Box` | One text box: `id` (the element's UUID), `name` (may be empty: older themes have unnamed boxes), `frame` (origin and size on the canvas, in points) and `style` |
| `BoxStyle` | Everything that decides how text sits in the box (TH-2): font name and size, text color (`RGBAColor`), alignment (left, center, right, justified), vertical alignment (top, middle, bottom), margins, line height multiple, line spacing, paragraph spacing before and after, kerning, default tab interval, capitalization (none, all caps, small caps, title case, start case), and `shrinksTextToFit` |
| `Slot` | A place for text: a role (`verse`, `reference`) in language 1 or 2. Slots sort language 1 first, and within a language the verse before the reference |
| `SlotPreset` | A name, a layout and a box per slot, each stored as an `Item`: a name and, when known, a UUID, the way ProPresenter stores its own mapping. `Codable` |
| `SlotMapping` | A preset resolved against one theme: the layout ID and a box ID per slot |

- **`shrinksTextToFit`** is true only when the box's scale behavior scales the font down (`SCALE_FONT_DOWN`, `SCALE_FONT_UP_DOWN`): ProPresenter then shrinks the text instead of letting it overflow. The fit check needs it. It is false for none, for adjusting the container height (the box grows) and for scaling up only.
- **`defaultTabInterval`** is not about layout; the RTF writer needs it to reproduce ProPresenter's `\deftab` ([RTF](../research/2026-12-07-rtf-through-nsattributedstring.md#the-recipe)).
- **Capitalization** changes the letters drawn, never the letters stored.

## Deck (`Sources/SlidesCore/Deck/`)

A presentation to write, as plain values (`Equatable`, `Sendable`) that tests compare and print. It refers to layouts and boxes only by ID, so the writer needs no slot mapping: whoever builds the deck has already put each text in its box.

| Type | What it is |
|---|---|
| `Deck` | A `name` and its `groups`, in order |
| `DeckGroup` | A `name`, an optional `color` (nil: a group without color), the `layoutID` every slide is copied from, its `slides` in order, and an optional `entryID` (default nil): the list entry it was built from ([the job](planning.md#the-job)), which the writer ignores. Two groups with the same name stay two groups |
| `Palette` | The colors groups take in turn; `Palette.standard` is the app's own eight ([the palette](planning.md#the-palette-sourcesslidescoredeckpaletteswift)) |
| `DeckSlide` | A `label` (the cue's label, OUT-7), `boxes`: per `Box.ID` a `DeckBox`, and `issues` (default none): `SlideIssue`s, each a `kind` (`overflow`, `tight`, `noCounterpart`, `split`) and the `boxID` it names; `sentence(in:languages:)` says it as `bibleVerse_de (language 2) no counterpart`, the box by `SlideIssue.boxName` (its name in the layout, with its language when the deck has two). `unitIDs` reads the slide's verse units from its segments |
| `DeckBox` | The box's `text` (`BoxText`), an optional `frame` that replaces the layout's (nil keeps the layout's frame; the planner sets it on a reference box that [follows the text](planning.md#the-reference-box-follows-the-text-out-18), OUT-18), and an optional `fit` (default nil), the box's `Fit` as the planner measured it |

A box the slide doesn't mention keeps the theme's content, placeholder included. A box with `BoxText.empty` is an empty box. The two are different on purpose.

The [planner](planning.md#the-slide-planner-sourcesslidescoreplanning) builds the slides, fits and issues included. The writer and the validator ignore `fit` and `issues`; their defaults keep every slide built without them as it was.

**`unitIDs`** are the unit IDs of the slide's segments, each once, in order; a verse cut into parts (SPL-5) is on each of its part slides, so over a group's slides it repeats on consecutive slides. The planner gives every verse box a segment for every unit of the slide (an empty one where the language has no verse), so they are read from one box: the one with the most segments that carry an ID, on a tie the smaller `Box.ID`. The slide stores no second list of units.

## Box text and the styler (`Sources/SlidesCore/Typesetting/`)

**`BoxText`** is what is in one box, as `segments`. A `Segment` is one verse, or one part of a verse: its `text`, an optional `verseNumber` to show (OUT-10), an optional `unitID` (`VerseUnitID`: translation, book, chapter, verse), which the writer ignores and manual splitting will use to find verse boundaries, and an optional `part` (`index` of `count`) when its verse was cut into parts ([planning](planning.md#a-verse-too-long-for-an-empty-box)), which the styler and the writer ignore. A reference is one segment without number or ID: `BoxText(plain:)`. `BoxText.empty` has no segments; `isEmpty` is true when there are no segments or only empty texts without numbers. How the text looks comes from the box's `BoxStyle`.

**`Styler`** is the one place that turns a `BoxText` and a `BoxStyle` into attributed strings. Both results join the segments into one paragraph (OUT-11): each segment's number directly before its text, one space between segments, the space ending the earlier segment's run. A segment with neither text nor number adds nothing, not even a space. An empty `BoxText` gives the empty string.

| | `writtenString(for:style:)` | `drawnString(for:style:)` |
|---|---|---|
| What it is | The string as ProPresenter stores it; the writer turns it into RTF | The string as ProPresenter draws it; measuring and the preview use it |
| Verse numbers | Full size, `NSSuperScript` 1 | `verseNumberScale` (0.58) × the font size, no superscript; runs marked for drawing raised ([layout](planning.md#the-layout-of-a-boxs-text)) |
| Letters | As stored | The box's capitalization applied |

- **Base attributes (both):** the box's font, its color as sRGB, and a paragraph style with the box's alignment (`.left` for left), no tab stops, the box's default tab interval and tightening factor 0. That is the recipe that reproduces ProPresenter's RTF byte for byte ([RTF](../research/2026-12-07-rtf-through-nsattributedstring.md#the-recipe)).
- **Only when the box sets them (both):** kerning (≠ 0), line height multiple (≠ 1), line spacing and paragraph spacing before and after (≠ 0). The `Basic theme` Bible boxes set none, so their RTF is the recipe's.
- **Capitalization (drawn only):** all caps is exact. Small caps are drawn as full-size capitals. Title case and start case both raise the first letter of every word, small words too, and leave the other letters as typed (`the LORD is` → `The LORD Is`). These approximations never make text narrower than ProPresenter draws it, so a fit check errs on the safe side.
- **A font that isn't installed** throws `StylerError.fontNotFound(name)` from both. There is no fallback font: the fit would be measured with the wrong one.

The measurer, which measures the drawn string, is in [planning](planning.md).

## Slot presets (TH-1)

Two presets are built in for `Basic theme`. They carry names only:

| Preset | Layout | verse 1 | reference 1 | verse 2 | reference 2 |
|---|---|---|---|---|---|
| `basicThemeSingle` | `BibleVerses Regular` | `bibleVerse` | `Reference` | | |
| `basicThemeDouble` | `BibleVerses Double Lang` | `bibleVerse_main` | `reference_main` | `bibleVerse_de` | `reference_de` |

`preset.resolve(in: theme)` finds the layout, then each box in that layout:

1. An item whose UUID is in the theme gives that layout or box.
2. Otherwise the item's exact name decides. A UUID the theme doesn't have falls back to the name.
3. No match throws `layoutNotFound` or `boxNotFound`; more than one match throws `ambiguousLayout` or `ambiguousBox`. Never "first wins". Each error names the layout, and a box error also names the slot and the box.

Slots are resolved in slot order, so the same preset always reports the same error: when both boxes are missing, the verse box.

## Preset JSON

A saved preset (TH-4) will be the same type, with UUIDs filled in. Its JSON lists the boxes in slot order, and a missing UUID is `null`:

```json
{"name": "BibleVerses Regular",
 "layout": {"name": "BibleVerses Regular", "id": null},
 "boxes": [{"role": "verse", "language": 1, "name": "bibleVerse", "id": null},
           {"role": "reference", "language": 1, "name": "Reference", "id": null}]}
```

A slot listed twice is a decoding error.

## Decisions

| What | Why |
|---|---|
| The deck holds `BoxText` (runs), not attributed strings or RTF | The deck stays a plain value that tests compare and the command-line tool prints; one styler turns it into the string that is written, measured and drawn |
| Two styler results, written and drawn | ProPresenter stores one thing and draws another (number size, capitalization); with both in one place the measurer and the preview can't drift apart |
| A box's text is a list of verse segments, each with its unit ID | Manual splitting needs verse boundaries inside a joined slide even when numbers are off; adding the ID later would reshape every user of the type |

## Tests

In `Tests/SlidesCoreTests/`:

- `SlotPresetTests`, on themes built from plain values: both built-in presets, UUID over name, a stale UUID, missing and ambiguous layouts and boxes, the error order, unnamed boxes, the slot order, and the JSON shape and round-trip.
- `StylerTests`: the joined string and its superscripts, the RTF against the research note's example, right alignment, the empty string's RTF, segments without numbers, a line break and non-Latin text through an RTF round trip, the drawn number size, all caps, title and start case keeping the typed letters, an empty segment adding no space, kerning and line height in both strings, a missing font, a segment's `part` changing neither string.
- `BoxTextTests`: emptiness, `BoxText(plain:)` and a segment's `part` defaulting to nil.
- `DeckSlideTests`: `unitIDs` once each, from the box with the most units (ties to the smaller ID), a slide without verses, the defaults of `fit` and `issues`, the plan input's defaults.
