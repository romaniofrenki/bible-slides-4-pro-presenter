---
status: in-progress
---

# E12-T01: Undo and Redo buttons in the toolbar

Undo and redo are in reach without the Edit menu: two toolbar buttons that do what Edit ▸ `Undo` and `Redo` (⌘Z, ⇧⌘Z) already do.

Covers: —

## Acceptance

- [ ] The toolbar's leading group holds `Undo` and `Redo` after `Add Reference`, each with its name and an icon (`arrow.uturn.backward`, `arrow.uturn.forward`), as every toolbar button does ([DESIGN.md](../../../DESIGN.md#toolbar)).
- [ ] Each does what the Edit menu's item does to the list: the model's `undo()` and `redo()`, the same step the window's `UndoManager` would take, so the menu and the buttons never disagree.
- [ ] Each is on only while there is a step to take (`canUndo`, `canRedo`), and off while a sheet is open, like the toolbar's other actions.
- [ ] Tooltips: `Undo the last change (⌘Z)`, `Redo the change (⇧⌘Z)`.
- [ ] VoiceOver reads `Undo` and `Redo`.
- [ ] The toolbar still fits at the smallest window (1000 pt) with the issue count showing; the screenshot walk pictures it, light and dark, and the app check passes.
- [ ] [DESIGN.md](../../../DESIGN.md) and [the app's system doc](../../system/app.md#the-window) describe the two buttons.

## Sub-tickets

- [ ] The two buttons, their state and their tests.
- [ ] The pictures and the docs.

## Notes
