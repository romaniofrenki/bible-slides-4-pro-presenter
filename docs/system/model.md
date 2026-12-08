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
| Segments | Not marked | Each segment's runs marked with its index (`.segment`), so the layout can say where it starts ([layout](planning.md#the-layout-of-a-boxs-text)) |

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

A saved preset (TH-4) is the same type, with UUIDs filled in. Its JSON lists the boxes in slot order, and a missing UUID is `null`:

```json
{"name": "BibleVerses Regular",
 "layout": {"name": "BibleVerses Regular", "id": null},
 "boxes": [{"role": "verse", "language": 1, "name": "bibleVerse", "id": null},
           {"role": "reference", "language": 1, "name": "Reference", "id": null}]}
```

A slot listed twice is a decoding error.

## Any theme's boxes, the first guess and the check (TH-3)

All in `Sources/SlidesCore/Theme/`, plain values for the [theme sheet](app.md#the-theme-sheet-th-3) and the command-line tool.

**The listing** (`ThemeBoxes.swift`). `layout.textBoxes` gives the layout's boxes in order, each a `NamedBox`: the `Box` (UUID, name, frame, style with its font size, alignment and `shrinksTextToFit`) and its `displayName`. That is the box's own name, or `Text box N` when it has none or shares it with another box of the layout; N counts the layout's boxes from 1. A box literally named `Text box 2` can share its shown name with a numbered unnamed box; a mapping refers to boxes by UUID, so they stay apart.

**The first guess** (`MappingGuess.swift`). `theme.guessedMapping(languages:)` (1 or 2) gives a `MappingGuess`: a `SlotPreset` named after its layout with the layout's and each box's name and UUID, the `missing` slots in slot order, and `isComplete`. Nil when no layout has a box with an area.

- **The layout:** the first whose boxes carry the `Basic theme` names (those of `basicThemeSingle` or `basicThemeDouble`), each name on exactly one box; else the first with a box for every slot (2 for one language, 4 for two); else the first with the most boxes.
- **By names:** in that layout, when every name is there once, those boxes. So on `Basic theme` the guess is the built-in preset with its UUIDs.
- **By shape**, otherwise: the largest boxes by area are the verse boxes (on equal area the higher, then the one further left), in language order from the top. A verse box's reference box is the nearest box that isn't a verse box and whose top is at or below the verse box's middle (`minY >= midY`, the middle itself counts). Nearest is measured from the verse box's bottom centre to the box's top centre, so side-by-side verse boxes take the box under each. A box both verse boxes could take goes to the nearer one (on equal distance language 1, then the box further left); the other's reference slot stays empty.
- **Never guessed:** a box without an area (width or height 0), as a verse or a reference box, and in choosing the layout.
- `layout.guessedMapping(languages:)` is the same guess within one layout, for a layout the operator picks.

| Text boxes | One language | Two languages |
|---|---|---|
| 1 | verse only; reference 1 missing | verse 1 only; the other three missing |
| 2 (a large one, a small one under it) | complete | verse boxes 1 and 2; both references missing |
| 3 (two large, one small under the second) | the higher large box, and the other large one as its reference (it is nearer) | both verse boxes; the reference goes to the nearer, the other is missing |
| 5 (a title on top, then verse, reference, verse, reference) | the largest and the nearest under it | complete; the title is left out |

**The check** (`MappingCheck.swift`). `preset.check(in: theme, languages:)` (1 or 2) gives a `MappingCheck`: its `problems`, its `notes` and `isUsable` (no problems). Slots of other languages are ignored. Boxes are found as `resolve(in:)` finds them, by UUID and then by name, so a mapping that checks clean resolves to the boxes it was checked with. Problems, each a `MappingProblem` with its `sentence(themeFile:)` (an `ExplainedError`), in this order: the layout, each slot in slot order, then the boxes used twice:

| Problem | When | Sentence |
|---|---|---|
| `unresolved(SlotPresetError)` | the layout, or a box, can't be found (not there, or its name on more than one) | the resolving error's own: `the theme file "Theme" can't be used: it has no layout named "Gone"` |
| `missing(Slot)` | a language served has no verse or no reference box | `the mapping has no box for the reference of language 1` |
| `otherLayout(Slot)` | the slot's UUID is a box of another layout, and not of the mapping's; checked before any name, so a same-named box of the mapping's layout never stands in for it | `the box for the reference of language 1 is in another layout: a mapping's boxes must all be in one layout` |
| `usedTwice(box:, [Slot])` | one box for several slots; the box by its shown name | `the box "Body" is used more than once: for the verse of language 1 and the reference of language 1` |

With the layout unresolved, only the missing slots are checked besides. A note (`MappingNote`, with its `sentence`) is about a verse box that works but won't let its reference box follow the text ([OUT-18](planning.md#the-reference-box-follows-the-text-out-18)): `notTopAligned(Slot)` (`the verse box of language 1 isn't top-aligned, so the reference box won't follow the text`) and `shrinksText(Slot)` (`… shrinks its text, so …`), in slot order, not top-aligned first.

## The presets store (`PresetStore`, TH-4)

`Sources/SlidesCore/Theme/PresetStore.swift`. Foundation only, so the app and the command-line tool share it.

**`StoredPreset`** wraps one `SlotPreset`: its own `id` (a `UUID`), a `name`, the `themeFile` it was made for, `languages` (1 or 2), the `preset`, and `isBuiltIn`, which is never written. The theme file is written relative to the home folder (`~/Documents/…`) so the file can be carried to the Mac mini; a file outside the home folder keeps its path. `StoredPreset.builtIns` are `basicThemeSingle` and `basicThemeDouble` with fixed IDs (`0E070007-0000-4000-8000-0000000000B1` and `…B2`), named as the presets and belonging to `StoredPreset.basicThemeFile`, `~/Documents/ProPresenter/Themes/Basic theme/Theme`.

**The file.** `PresetStore(folder:home:)` keeps `presets.json` in the folder it is given: the app's `~/Library/Application Support/Bible Slides/`; tests and the screenshot walk give a temporary one. `init` refuses a folder inside ProPresenter's folders through `OutputLocation.check` (`OutputLocation.Refusal`), before anything is created; the folder itself is created on the first change, and each write checks it again (a refusal is `PresetStoreError.refused` with the refusal's sentence). The file is pretty-printed with sorted keys and unescaped slashes:

```json
{
  "formatVersion" : 1,
  "presets" : [
    {
      "id" : "…",
      "languages" : 1,
      "name" : "RU only",
      "preset" : { "boxes" : [ … ], "layout" : { … }, "name" : "RU only" },
      "themeFile" : "~/Documents/ProPresenter/Themes/Second/Theme"
    }
  ]
}
```

`preset` is the `SlotPreset`'s own JSON ([above](#preset-json)), unchanged.

**Reading.** Every call reads the file afresh. `load()` gives the built-ins first, then the saved presets in the file's order, and at most one sentence; it never throws:

| The file | Presets | Sentence |
|---|---|---|
| missing | the built-ins | none |
| not JSON, or another shape | the built-ins | `the saved presets in "presets.json" can't be read; only the built-in presets are offered` |
| `formatVersion` above 1 | the built-ins | `the saved presets in "presets.json" are from a newer version of the app; only the built-in presets are offered` |
| some entries can't be read (a bad ID, `languages` not 1 or 2, a missing key, an ID used before or a built-in's) | the built-ins and the others | `1 saved preset in "presets.json" can't be read and is left out`, `2 saved presets … are left out` |

`presets(for: themeFile, languages:)` gives the presets made for that file, the built-ins included, comparing paths as `OutputLocation` does: `~` expanded against the store's `home`, `.`, `..` and links resolved, letter case ignored.

**Changing.** `add(_:name:themeFile:languages:)` returns the new `StoredPreset`; `rename(_:to:)`, `replace(_:with:)` and `delete(_:)` take its ID. Each reads the file, changes it and writes it whole, atomically, so a failed write leaves the old file as it was. A file that couldn't be read wholly is first copied to `presets (unreadable).json`, unless a copy is there already: the first breakage is never lost. A file from a newer version is never changed. Names are trimmed and must be unique, in any letter case, among the presets for the same theme file and language count, the built-ins included. Two stores changing the file at once lose one change; a process keeps one store. Each refusal is a `PresetStoreError` with its `sentence(themeFile:)`:

| Error | Sentence |
|---|---|
| `builtIn(name)` | `the preset "BibleVerses Regular" is built in and can't be changed or removed` |
| `notFound(id)` | `the preset is no longer saved` |
| `nameInUse(name)` | `a preset named "RU only" already exists for this theme` |
| `emptyName` | `a preset needs a name` |
| `unsupportedLanguages(n)` | `a preset serves 1 or 2 languages, not 3` |
| `newerFormat` | `the saved presets are from a newer version of the app, so they can't be changed here` |
| `writeFailed(reason)` | `the presets can't be saved: <the system's reason>` |
| `refused(sentence)` | the `OutputLocation` refusal's sentence |

## Decisions

| What | Why |
|---|---|
| The deck holds `BoxText` (runs), not attributed strings or RTF | The deck stays a plain value that tests compare and the command-line tool prints; one styler turns it into the string that is written, measured and drawn |
| Two styler results, written and drawn | ProPresenter stores one thing and draws another (number size, capitalization); with both in one place the measurer and the preview can't drift apart |
| A box's text is a list of verse segments, each with its unit ID | Manual splitting needs verse boundaries inside a joined slide even when numbers are off; adding the ID later would reshape every user of the type |
| The check finds boxes as `resolve(in:)` does, but a UUID of another layout's box is a problem before any name | A clean check must mean the mapping resolves to those boxes; falling back to a same-named box would use a box the operator didn't pick |
| A stored preset wraps a `SlotPreset` instead of extending it | `SlotPreset`'s JSON stays the shape ProPresenter's own mapping has; the store's ID, theme file and language count are the store's business |
| Presets store name and UUID, and resolve by UUID first | It is what ProPresenter's own mapping stores; names alone can't tell apart unnamed or same-named boxes, and changing a saved preset's shape later would break the saved ones |
| Saved presets live in one file in the app's own folder, with the theme file each was made for | A preset is small and personal to this Mac; one readable file is easy to back up and to carry to the Mac mini |
| The app guesses a mapping by names, then by shape, and says it is a guess | Most themes follow the same shape as `Basic theme`; a wrong guess costs one look, an empty sheet costs four choices |
| No reading of ProPresenter's own remembered mapping | It sits in a preferences file with passwords in plain text |
| The store reads the file on every call and keeps nothing | One file, a few presets: no cache to go stale between the app's sheet and the command-line tool |

## Tests

In `Tests/SlidesCoreTests/`:

- `SlotPresetTests`, on themes built from plain values: both built-in presets, UUID over name, a stale UUID, missing and ambiguous layouts and boxes, the error order, unnamed boxes, the slot order, and the JSON shape and round-trip.
- `StylerTests`: the joined string and its superscripts, the RTF against the research note's example, right alignment, the empty string's RTF, segments without numbers, a line break and non-Latin text through an RTF round trip, the drawn number size, all caps, title and start case keeping the typed letters, an empty segment adding no space, kerning and line height in both strings, a missing font, a segment's `part` changing neither string.
- `BoxTextTests`: emptiness, `BoxText(plain:)` and a segment's `part` defaulting to nil.
- `ThemeBoxesTests`, `MappingGuessTests`, `MappingCheckTests`, on themes built from plain values: the shown names (unnamed and same-named boxes numbered); the guess by names on the `Basic theme` look-alike (the built-in presets with UUIDs, names winning over an earlier layout, names that half fit falling back to shape), the layout's choice, 1, 2, 3 and 5 boxes, the ties (equal area by top then left, a reference box exactly at the middle counting, just above it not), side-by-side verse boxes, boxes without area, unnamed and same-named boxes told apart by UUID; the check's problems and their order and sentences, a stale UUID falling back to the name, a box of another layout whose name is also in the mapping's, the notes, the built-in presets clean.
- `PresetStoreTests`, in a made-up home folder in a temporary folder: the built-ins, a round trip through another store, the file's shape, a preset's JSON equal to its own encoding and one written by the code before the store read unchanged, presets per theme file and language count (through a link, in other letter case, outside the home folder), rename, replace and delete, names in use, the built-ins unchangeable, each broken file, a newer file never changed, the first unreadable copy kept, a failed write leaving the old file, and a folder inside ProPresenter's folders refused (also through a link, and on a later write) with nothing created.
- `DeckSlideTests`: `unitIDs` once each, from the box with the most units (ties to the smaller ID), a slide without verses, the defaults of `fit` and `issues`, the plan input's defaults.
