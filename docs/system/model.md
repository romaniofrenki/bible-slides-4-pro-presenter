# Model

`SlidesCore` holds the app's own model: plain value types that never import `SwiftProtobuf` or the schema ([0005](../decisions/0005-domain-model-and-one-format-module.md)). The format module reads files into it ([format](format.md)).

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

## Tests

`Tests/SlidesCoreTests/SlotPresetTests.swift`, on themes built from plain values: both built-in presets, UUID over name, a stale UUID, missing and ambiguous layouts and boxes, the error order, unnamed boxes, the slot order, and the JSON shape and round-trip.
