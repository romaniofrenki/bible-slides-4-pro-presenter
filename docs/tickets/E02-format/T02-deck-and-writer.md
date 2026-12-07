---
status: todo
depends_on: [E02-T01, E01-T03]
---

# E02-T02: The deck model and the `.pro` writer

Give `SlidesCore` its `Deck` model, and let `ProPresenterFormat` write a deck and its theme as one `.pro` presentation, the way ProPresenter's Bible panel builds its slides.

Covers: OUT-1, OUT-2, OUT-11

## Acceptance

- [ ] A `Deck` holds groups (name, color, layout) of slides (label, and per box a `BoxText` with an optional frame). A `BoxText` is a list of segments (text, optional verse number, optional unit ID).
- [ ] `Styler.writtenString` joins the segments into one paragraph with a space between them (OUT-11), with each verse number as a superscript before its text. `Styler.drawnString` is the same string with the drawing-time rules applied: numbers at 0.58 × the font size and no superscript, and the box's capitalization.
- [ ] A box the slide doesn't mention is copied as the theme has it. A box with an empty `BoxText` is written as the RTF of an empty string, with the element's attributes left as the theme has them.
- [ ] Each written slide is a deep copy of its layout's slide with fresh UUIDs for the slide and every element, the text of each mapped box as RTF, and no `custom_attributes`. Everything else in the element equals the theme's (OUT-2).
- [ ] Each group is written with a new UUID, its name, its color and no `application_group_identifier`; groups and slides keep the deck's order; two groups with the same name stay separate groups.
- [ ] Each slide's cue carries the label, and the top level has the field set S1 proved.
- [ ] The RTF is written through `NSAttributedString` with the recipe of the [RTF note](../../research/2026-12-07-rtf-through-nsattributedstring.md), and reads back to the same string and attributes. A test that needs the oracle (`ORACLE_DIR`) rebuilds ProPresenter's own boxes through `BoxText` and the styler and gets its RTF byte for byte; it skips with a reason when the oracle is missing.
- [ ] The written bytes decode with the generated types with no unknown fields; a test that runs `protoc --decode` skips with a reason when `protoc` is missing.
- [ ] A box frame set in the deck replaces the copied element's bounds.
- [ ] `docs/system/` describes the deck model and the writer.

## Sub-tickets

- [ ] The `Deck` types, `BoxText` and the `Styler` in `SlidesCore`.
- [ ] The slide copy: layout → slide with fresh UUIDs, RTF and frames.
- [ ] Groups, cues, labels, colors and the top-level fields.
- [ ] The `system/` doc and the scope's `where` column.

## Notes
