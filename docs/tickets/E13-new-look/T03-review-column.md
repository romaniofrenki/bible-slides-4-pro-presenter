---
status: todo
depends_on: [E13-T01]
---

# E13-T03: The Review list as a library column

The Review list reads as ProPresenter's library column: a heading with the count, rows with the group's color square, the reference as typed, how it was read and the slide count, the issue row in amber, and a rounded add field ([design](../../designs/new-look.md#the-window)).

Covers: IN-6 (its look).

## Acceptance

- [ ] The model gives the heading's count (`5 references`, `1 reference`, none for an empty list), each row's first line (the reference as typed) and second (as read, nil when the same text), and `Issue` for a row that needs attention, each with a view-free test.
- [ ] A row is the design's: the color square (or the warning mark, or nothing), the two lines, the trailing count or `Issue`; the issue row tinted amber with an amber edge. Marks, pins, candidates and editing in place work as before.
- [ ] The add field is a capsule with `+` and `Add a reference`; `Add` and `Typed in` as before, unclipped at 1000 × 700 (`16c`).
- [ ] VoiceOver reads a row as before, with the new lines.
- [ ] `swift test` and `Scripts/check-app.sh` pass; the app doc's Review list and Review pane say what changed.

## Sub-tickets

- [ ] The model's words and their tests.
- [ ] The row, the heading and the add field.

## Notes
