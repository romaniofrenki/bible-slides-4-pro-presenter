---
status: in-review
depends_on: [E01-T02]
---

# E02-T01: The theme model and the theme reader

Give `SlidesCore` its `Theme` model (layouts, boxes, box styles, slots, slot mappings, the `Basic theme` preset), and let `ProPresenterFormat` read a theme file into it.

Covers: TH-1, TH-2

## Acceptance

- [x] `SlidesCore` compiles without SwiftProtobuf; `ProPresenterFormat` is the only target that imports `ProPresenterSchema`.
- [x] Reading a theme file gives its layouts by name, and for each text box: name, UUID, frame, margins, font name and size, alignment, vertical alignment, paragraph style, capitalization and scale behavior (TH-2).
- [x] The two `Basic theme` presets map the slots of `BibleVerses Regular` (`bibleVerse`, `Reference`) and `BibleVerses Double Lang` (`bibleVerse_main`, `reference_main`, `bibleVerse_de`, `reference_de`) (TH-1). A preset resolves by UUID first, then by name. A missing layout or box, or a name that matches more than one with no UUID to decide, gives a typed error that names it. A preset survives encoding and decoding.
- [x] Tests run on a theme fixture built in code with the box values from the [format note](../../research/2026-12-07-pro-file-format.md#text-boxes-in-basic-themetheme-212-16-theme-slides). One more test reads the real `Basic theme` file, read-only, and skips with a reason when it's missing.
- [x] A file that isn't a theme gives a typed error, not a crash.
- [x] `docs/system/` describes the theme model and the reader.

## Sub-tickets

- [x] The `Theme` types, the slots and the preset in `SlidesCore`.
- [x] `ProThemeFile` in `ProPresenterFormat`, with the in-code fixture and the real-file test.
- [x] The `system/` doc and the scope's `where` column.

## Notes

- `BoxStyle` also carries `defaultTabInterval` (84 in `Basic theme`): the RTF writer needs it for `\deftab` ([recipe](../../research/2026-12-07-rtf-through-nsattributedstring.md#the-recipe)). Every other value the recipe takes from the theme box (font name and size, solid fill, alignment) is in `BoxStyle` too.
- A file counts as not a theme when it doesn't decode, has unknown top-level fields, or has no slides. The unknown-field rule catches a presentation that happens to decode; it would also reject a theme from a newer ProPresenter that adds a top-level field. The schema is pinned to one version ([0005](../../decisions/0005-domain-model-and-one-format-module.md)), so that is accepted for now.
- `ALIGNMENT_NATURAL` reads as left; a text fill that isn't solid reads as white. No real theme box has either, so both are untested against ProPresenter.
- The real-file test ran on the development Mac and passed. It skips where the file is missing.
- The fixture (`ProPresenterFixtures`) reproduces the theme's numbers with made-up ids and our own placeholder words. It is the one other source target that imports `ProPresenterSchema`; only tests depend on it.
