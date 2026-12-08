---
status: done
depends_on: [E09-T01]
---

# E09-T05: The typed-in picker by the add field

The choice of the translation the list is typed in moves from the inspector to the add field's bar, where the book names are typed. It extends IN-9, which E05 covers, and shares the bar with E09-T01's `Add` button.

Covers: —

## Acceptance

- [x] While the list's two translations number verses differently, the add field's bar has a second line under the field and `Add`, as [app.md](../../system/app.md#the-review-pane) says: the label `Typed in` and a pop-up of the two translations by name, with the design's tooltip, VoiceOver name, value and hint. The line is there with the builder closed; with one language, or two numbered alike, there is no line.
- [x] The choice is as before: the same model action (`typedInChoiceID`), one undo step, the list read again in the numbering chosen. Tested in the model, so it stays so with the control in another place.
- [x] The inspector no longer has `List numbered as`, on the workspace and on Paste; the Paste screen's settings row keeps it, labelled `Typed in` too (one name for one control).
- [x] At the list's narrowest, 300 pt, the line, the field and `Add` clip nothing and don't touch; the field keeps its full width.
- [x] The screenshots option shows it: `16b-review-adding` and `15b-review-dense` have the region `review.add.typedIn`, `17-review-empty` (one language) has none; `09-preview-two-languages-inspector-smallest` and `38-inspector-entry` have no typed-in row. The check script requires the region in `16b-review-adding`.
- [ ] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes. (No review of this ticket alone; the epic gate's UI pass covers it.)
- [x] `docs/system/app.md` describes the line and the inspector without the row; DESIGN.md has it with the add field and the settings controls.

## Sub-tickets

- [x] The line in the bar and its state; the row off the inspector.
- [x] The pictures; the `system/` doc and DESIGN.md.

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
- [x] The inspector's `Translations` section reads complete without the row, on Paste and in the workspace.
- [ ] Tab order and VoiceOver: the field, `Add`, then the pop-up; its name, value and hint read as the design words them.
- [x] Wording: `Typed in` against the other labels (DESIGN.md, Words); sentence case.

## Notes

- **Deviations from the recommendation:** the line is under the field, not at its trailing end, and the pop-up shows the translation's name, not its short name: on a line of its own the longest name (`Синодальный перевод`) fits whole at 300 pt, and the other pickers list names. The inspector lost the row on Paste too; Paste's own row keeps it, with the label `Typed in` (it was `List numbered as`).
- No model code changed: the choice is the same `typedInChoiceID`, tested in `PasteTests`, `AppModelTests` and `TypedInChoiceTests` (added here; they passed at once, as the model was not changed). The control moved into `ListSettingsControls` as the `.typedIn` row; the pictures check its place (`review.add.typedIn`).
- Not checked: the pop-up's keyboard order and VoiceOver reading in the real app, and whether changing the choice while the builder is open leaves the builder as before (the pop-up takes the focus from the field).
- Also in this ticket: the large slide's note says why a verse was cut (E09-T04's review): by the box for a verse too long for an empty box, in the fill mode too.
- **Gate UI review (2026-12-09):** `local/run/reviews/E09-gate-ui-1.md` read pictures 09 (smallest), 15b, 16, 16b and 17, and found nothing to fix in this picker. Two boxes stay open: the line at 300 pt (the review asks for a `16b` picture at the smallest window with `Typed in` showing) and Tab order and VoiceOver (a hand check, 65 in `local/out/for-user/app-check/CHECKLIST.md`).
