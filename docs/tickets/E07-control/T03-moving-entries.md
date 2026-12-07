---
status: todo
depends_on: [E06-T03]
---

# E07-T03: Moving entries in the list

Put the entries in the order of the service.

Covers: IN-8

## Acceptance

- [ ] Rows are moved by dragging and with ⌥⌘↑ / ⌥⌘↓, as the [design](../../designs/app.md#moving-entries-in-8) says; both are in the `Entry` menu, off at the list's ends.
- [ ] A moved entry keeps its ID, its own color, its mode and its breaks; a palette color follows the group's place and the row's dot shows it at once. The preview's groups follow the list's order.
- [ ] One move is one undo step. Removing and adding after the selection, which are built, still work after moves, and the selection stays on the moved entry.
- [ ] Moving is the state model's and tested there, with a list of one entry, a move to the same place, and a move during a replan.
- [ ] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes.
- [ ] `docs/system/` describes moving entries.

## Sub-tickets

- [ ] The model's move and its undo.
- [ ] Dragging and the keys.
- [ ] The UI review; the `system/` doc and the scope's `where` column.

## Notes
