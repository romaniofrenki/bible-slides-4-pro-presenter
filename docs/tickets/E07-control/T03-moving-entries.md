---
status: done
depends_on: [E06-T03]
---

# E07-T03: Moving entries in the list

Put the entries in the order of the service.

Covers: IN-8

## Acceptance

- [x] Rows are moved by dragging and with ⌥⌘↑ / ⌥⌘↓, as the [design](../../system/app.md#moving-entries-in-8) says; both are in the `Entry` menu, off at the list's ends.
- [x] A moved entry keeps its ID, its own color, its mode and its breaks; a palette color follows the group's place and the row's dot shows it at once. The preview's groups follow the list's order.
- [x] One move is one undo step. Removing and adding after the selection, which are built, still work after moves, and the selection stays on the moved entry.
- [x] Moving is the state model's and tested there, with a list of one entry, a move to the same place, and a move during a replan.
- [x] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes. (No review of this ticket alone; the epic gate's UI pass covers it.)
- [x] `docs/system/` describes moving entries.

## Sub-tickets

- [x] The model's move and its undo.
- [x] Dragging and the keys.
- [x] The UI review (the epic gate's UI pass covers it); the `system/` doc and the scope's `where` column.

## Notes

- The UI review of this ticket alone was not made; the epic gate's UI pass covers it. The picture is `40-review-moved` in the screenshot walk.
- The `Entry` menu holds `Move Up` and `Move Down` above the entry's `Splitting` and `Clear Breaks`; the row's context menu doesn't (the design names only the `Entry` menu).
- A dragged row becomes the selection, as the keys' moved entry stays selected; a block of several rows (the list selects one, so only the system could hand one over) keeps the selection when it holds it.
- Not driven by any test here: a real drag of a row, VoiceOver's reorder actions and ⌥⌘↑ / ⌥⌘↓ pressed in the running app. The model's actions they call are tested.
