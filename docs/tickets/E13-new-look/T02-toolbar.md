---
status: todo
depends_on: [E13-T01]
---

# E13-T02: The toolbar's capsule groups

The toolbar's actions sit in rounded capsule groups as in the mockup: `New List | Add Reference`, `Undo | Redo`, the amber issue capsule `1 issue | Next Issue`, `Inspector`, and the prominent `Export…` ([design](../../designs/new-look.md#the-window)).

Covers: —

## Acceptance

- [ ] The groups, their order and their places are the design's; the issue capsule shows only while there is an issue, tinted amber with the mark.
- [ ] Every button keeps its icon and name, help, on and off state, menu item and shortcut, and VoiceOver label.
- [ ] No control is drawn by hand: the system's toolbar grouping, a `ControlGroup` or one small reusable style.
- [ ] At 1000 × 700 the count and `Next Issue` still fit (`toolbar.issues` in `15-review-states-smallest`).
- [ ] `swift test` and `Scripts/check-app.sh` pass; the app doc's toolbar paragraph says how it is built.

## Sub-tickets

- [ ] The groups and the issue capsule.
- [ ] The pictures checked at both sizes; the app doc.

## Notes
