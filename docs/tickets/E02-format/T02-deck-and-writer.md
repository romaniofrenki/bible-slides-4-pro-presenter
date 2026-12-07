---
status: done
depends_on: [E02-T01, E01-T03]
pr: 12
---

# E02-T02: The deck model and the `.pro` writer

Give `SlidesCore` its `Deck` model, and let `ProPresenterFormat` write a deck and its theme as one `.pro` presentation, the way ProPresenter's Bible panel builds its slides.

Covers: OUT-1, OUT-2, OUT-11

## Acceptance

- [x] A `Deck` holds groups (name, color, layout) of slides (label, and per box a `BoxText` with an optional frame). A `BoxText` is a list of segments (text, optional verse number, optional unit ID).
- [x] `Styler.writtenString` joins the segments into one paragraph with a space between them (OUT-11), with each verse number as a superscript before its text. `Styler.drawnString` is the same string with the drawing-time rules applied: numbers at 0.58 × the font size and no superscript, and the box's capitalization.
- [x] A box the slide doesn't mention is copied as the theme has it. A box with an empty `BoxText` is written as the RTF of an empty string, with the element's attributes left as the theme has them.
- [x] Each written slide is a deep copy of its layout's slide with fresh UUIDs for the slide and every element, the text of each mapped box as RTF, and no `custom_attributes`. Everything else in the element equals the theme's (OUT-2).
- [x] Each group is written with a new UUID, its name, its color and no `application_group_identifier`; groups and slides keep the deck's order; two groups with the same name stay separate groups.
- [x] Each slide's cue carries the label, and the top level has the field set S1 proved.
- [x] The RTF is written through `NSAttributedString` with the recipe of the [RTF note](../../research/2026-12-07-rtf-through-nsattributedstring.md), and reads back to the same string and attributes. A test that needs the oracle (`ORACLE_DIR`) rebuilds ProPresenter's own boxes through `BoxText` and the styler and gets its RTF byte for byte; it skips with a reason when the oracle is missing.
- [x] The written bytes decode with the generated types with no unknown fields; a test that runs `protoc --decode` skips with a reason when `protoc` is missing.
- [x] A box frame set in the deck replaces the copied element's bounds.
- [x] `docs/system/` describes the deck model and the writer.

## Sub-tickets

- [x] The `Deck` types, `BoxText` and the `Styler` in `SlidesCore`.
- [x] The slide copy: layout → slide with fresh UUIDs, RTF and frames.
- [x] Groups, cues, labels, colors and the top-level fields.
- [x] The `system/` doc and the scope's `where` column.

## Notes

- **Interface:** `ProPresentationFile.data(for:themeFile:makeUUID:)` (plain `throws`, the errors are `ProPresentationFileError`: `unknownLayout`, `unknownBox(_, layout:)`, `fontNotFound`). The validator step of the design is not part of this ticket: the bytes are returned unchecked, and the tests do the checking.
- **Cue field set:** taken from `spikes/pro-generator/make_test_pro.py` and checked against a cue ProPresenter's Bible panel made in the decoded reference file (field names only); a test pins it.
- **Only mentioned boxes lose `custom_attributes`.** A box the slide doesn't mention keeps the theme's placeholder and the custom attribute that goes with it.
- **Version stamp:** ProPresenter 21.2, build `352452646`, on the running macOS version; one internal place (`TargetVersion`), made public by the version check (PL-3).
- **Oracle:** 254 of 254 ProPresenter-written boxes rebuild byte for byte through `BoxText`, the styler and the writer on this Mac.
- **Approximations in the drawn string:** small caps are drawn as full-size capitals; title case and start case both raise the first letter of every word and leave the other letters as typed. Neither makes text narrower than ProPresenter draws it.
- **Unchecked:** whether ProPresenter writes line spacing and paragraph spacing into RTF the way Cocoa does (the styler sets them only when a box sets them; no `Basic theme` Bible box does). Kerning and line height multiple are confirmed from the theme's lyrics boxes.
- **Not read or written:** ligature style. ProPresenter writes `\CocoaLigature0` into RTF when a box sets it; no Bible box of the church theme does.
- **References between elements** (build order, builds, data links to another element) follow the new UUIDs in the copy; references outside the slide stay as they are. The real theme has such links only in non-Bible layouts.
- **Needs the user:** importing a written file into ProPresenter (the S1 check, repeated on this writer's output) has not been done.
