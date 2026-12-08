---
status: todo
depends_on: [E09-T01]
---

# E09-T05: The typed-in picker by the add field

The choice of the translation the list is typed in moves from the inspector to the add field's bar, where the book names are typed. It extends IN-9, which E05 covers, and shares the bar with E09-T01's `Add` button.

Covers: —

## Acceptance

- [ ] While the list's two translations number verses differently, the add field's bar has a second line under the field and `Add`, as the [design](../../designs/hand-test-notes.md#the-typed-in-picker-in-9) says: the label `Typed in` and a pop-up of the two translations by name, with the design's tooltip, VoiceOver name, value and hint. The line is there with the builder closed; with one language, or two numbered alike, there is no line.
- [ ] The choice is as before: the same model action (`typedInChoiceID`), one undo step, the list read again in the numbering chosen. Tested in the model, so it stays so with the control in another place.
- [ ] The inspector no longer has `List numbered as`, on the workspace and on Paste; the Paste screen's settings row keeps it.
- [ ] At the list's narrowest, 300 pt, the line, the field and `Add` clip nothing and don't touch; the field keeps its full width.
- [ ] The screenshots option shows it: `16b-review-adding` and `15b-review-dense` have the region `review.add.typedIn`, `17-review-empty` (one language) has none; `09-preview-two-languages-inspector-smallest` and `38-inspector-entry` have no typed-in row. The check script requires the region in `16b-review-adding`.
- [ ] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes. (No review of this ticket alone; the epic gate's UI pass covers it.)
- [ ] `docs/system/app.md` describes the line and the inspector without the row; DESIGN.md has it with the add field and the settings controls.

## Sub-tickets

- [ ] The line in the bar and its state; the row off the inspector.
- [ ] The pictures, the UI review; the `system/` doc and DESIGN.md.

## Pictures

| Picture | Change |
|---|---|
| `16b-review-adding` | changed: the add field with text, the `Typed in` line under it |
| `15b-review-dense` | changed: the same line, the add field blank |
| `17-review-empty` | unchanged in content (one language: no line); retaken |
| `09-preview-two-languages-inspector-smallest` | changed: the inspector's `Translations` section without `List numbered as` |
| `02b-paste-two-languages` | unchanged: Paste keeps the row |

## UI review

- [ ] The line at 300 pt in light and dark: label and pop-up whole, aligned with the field's leading edge, no crowding of `Add`.
- [ ] The inspector's `Translations` section reads complete without the row, on Paste and in the workspace.
- [ ] Tab order and VoiceOver: the field, `Add`, then the pop-up; its name, value and hint read as the design words them.
- [ ] Wording: `Typed in` against the other labels (DESIGN.md, Words); sentence case.

## Notes
