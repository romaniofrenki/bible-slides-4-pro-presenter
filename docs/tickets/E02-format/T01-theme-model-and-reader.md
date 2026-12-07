---
status: todo
depends_on: [E01-T02]
---

# E02-T01: The theme model and the theme reader

Give `SlidesCore` its `Theme` model (layouts, boxes, box styles, slots, slot mappings, the `Basic theme` preset), and let `ProPresenterFormat` read a theme file into it.

Covers: TH-1, TH-2

## Acceptance

- [ ] `SlidesCore` compiles without SwiftProtobuf; `ProPresenterFormat` is the only target that imports `ProPresenterSchema`.
- [ ] Reading a theme file gives its layouts by name, and for each text box: name, UUID, frame, margins, font name and size, alignment, vertical alignment, paragraph style, capitalization and scale behavior (TH-2).
- [ ] The two `Basic theme` presets map the slots of `BibleVerses Regular` (`bibleVerse`, `Reference`) and `BibleVerses Double Lang` (`bibleVerse_main`, `reference_main`, `bibleVerse_de`, `reference_de`) (TH-1). A preset resolves by UUID first, then by name. A missing layout or box, or a name that matches more than one with no UUID to decide, gives a typed error that names it. A preset survives encoding and decoding.
- [ ] Tests run on a theme fixture built in code with the box values from the [format note](../../research/2026-12-07-pro-file-format.md#text-boxes-in-basic-themetheme-212-16-theme-slides). One more test reads the real `Basic theme` file, read-only, and skips with a reason when it's missing.
- [ ] A file that isn't a theme gives a typed error, not a crash.
- [ ] `docs/system/` describes the theme model and the reader.

## Sub-tickets

- [ ] The `Theme` types, the slots and the preset in `SlidesCore`.
- [ ] `ProThemeFile` in `ProPresenterFormat`, with the in-code fixture and the real-file test.
- [ ] The `system/` doc and the scope's `where` column.

## Notes
