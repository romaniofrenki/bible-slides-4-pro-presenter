---
status: in-review
---

# E09-T01: The Add button

A visible `Add` button by the add field, so adding doesn't depend on knowing ↩. It extends IN-8, which E07-T03 covers.

Covers: —

## Acceptance

- [x] The add field has the `Add` button at its trailing end, as the [design](../../designs/hand-test-notes.md#the-add-button-in-8) says: the default button while the field has text, off while it is blank, with the design's tooltip and VoiceOver name and hint.
- [x] A click does exactly what ↩ does (`commitAdd`): the same entries in the same place, the last one selected, the caret kept in the field, one undo step, the same announcement. Tested in the model.
- [x] One ↩ in the add field adds once; ↩ in a row's field reads that edit and adds nothing. Checked by hand-built key events, and said in the Notes.
- [x] The button is off while a sheet is open (`isShowingSheet`), as adding is.
- [x] The screenshots option's `16b-review-adding` shows the button on, and `17-review-empty` shows it off; both in light and dark where the walk has dark.
- [ ] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes. (No review of this ticket alone; the epic gate's UI pass covers it.)
- [x] `docs/system/app.md` describes the button; DESIGN.md has it with the add field.

## Sub-tickets

- [x] The button and its state.
- [ ] The pictures, the UI review; the `system/` doc and DESIGN.md.

## Notes

- `addFromField()` is what ↩ in the add field does (`commitAdd`, then the field kept on the same book); the button calls it. Checked by hand-built key events ([app](../../system/app.md#the-review-pane)): one ↩ in the add field adds once with the button on; ↩ in a row's field reads the edit and adds nothing, with text in the add field.
