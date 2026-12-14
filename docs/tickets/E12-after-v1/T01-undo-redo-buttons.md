---
status: done
pr: 85
---

# E12-T01: Undo and Redo buttons in the toolbar

Undo and redo are in reach without the Edit menu: two toolbar buttons that do what Edit ▸ `Undo` and `Redo` (⌘Z, ⇧⌘Z) already do.

Covers: —

## Acceptance

- [x] The toolbar's leading group holds `Undo` and `Redo` after `Add Reference`, each with its name and an icon (`arrow.uturn.backward`, `arrow.uturn.forward`), as every toolbar button does ([DESIGN.md](../../../DESIGN.md#toolbar)).
- [x] Each does what the Edit menu's item does to the list: the model's `undo()` and `redo()`, the same step the window's `UndoManager` would take, so the menu and the buttons never disagree.
- [x] Each is on only while there is a step to take (`canUndo`, `canRedo`), and off while a sheet is open, like the toolbar's other actions.
- [x] Tooltips: `Undo the last change (⌘Z)`, `Redo the change (⇧⌘Z)`.
- [x] VoiceOver reads `Undo` and `Redo`.
- [x] The toolbar still fits at the smallest window (1000 pt) with the issue count showing; the screenshot walk pictures it, light and dark, and the app check passes.
- [x] [DESIGN.md](../../../DESIGN.md) and [the app's system doc](../../system/app.md#the-window) describe the two buttons.

## Sub-tickets

- [x] The two buttons, their state and their tests.
- [x] The pictures and the docs.

## Notes

- **Through the window's undo manager, not the model's `undo()`.** The buttons call `undoFromToolbar()` and `redoFromToolbar()`, which call the window's `UndoManager` (`undo()`, `redo()`); it runs the step the model registered, which calls the model's `undo()` or `redo()` and registers the way back on the right stack. A direct call of the model's `undo()` would leave the manager's own step in place and register its redo as a new undo step, so the next Edit ▸ Undo would redo: the stacks would disagree. Without a window (tests) they call the model's own. A test interleaves the toolbar's steps with the manager's and checks both stacks.
- **A focused field's typing goes first**, as with ⌘Z: it is on the same manager, above the model's steps. The buttons' on and off follow the model's stack (`canUndoFromToolbar`, `canRedoFromToolbar`, which also turn them off while a sheet is open), so with typing to undo and no model step `Undo` is off while Edit ▸ Undo is on.
- **The fit at 1000 pt** is pictured by `15-review-states-smallest` and its dark twin, and checked: the count and `Next Issue` carry the region `toolbar.issues`, which the screenshot test and the app check require in both; a toolbar too full for them would move them out and the region would go.
- **Crowding at 1000 pt.** The count and `Next Issue` fit, but only just: they sit about 4 pt after `Redo` and about 38 pt right of the window's center (centered at 1280). A longer count leaves less. Not changed here; options for later: `Undo` and `Redo` as one `ControlGroup` pair (less padding), or a larger smallest width.
- **VoiceOver** reads each button's title (`Undo`, `Redo`), as with the other toolbar buttons; not listened to with VoiceOver running.
