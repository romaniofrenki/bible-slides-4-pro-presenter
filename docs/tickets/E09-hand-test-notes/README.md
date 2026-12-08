# E09: Hand-test notes

What the user's first hand test of the app asked for: adding, editing and deleting entries within reach, one meaning of "issue", and a mode that fills every slide.

- **Phase:** [5](../../designs/README.md#phase-5-hand-test-notes).
- **Designs:** [hand-test notes](../../designs/hand-test-notes.md).
- **Depends on:** E08.

| Ticket | Goal | Covers | Status |
|---|---|---|---|
| [E09-T01](T01-add-button.md) | A visible `Add` button by the add field, doing what ↩ does (extends IN-8) | — | in-review |
| [E09-T02](T02-edit-and-delete.md) | Edit and delete within reach: double-click, `Edit Reference` and `Delete` in the row's context menu and the `Entry` menu, ⌫ after a click (extends IN-6, IN-8) | — | in-review |
| [E09-T03](T03-issues.md) | Issues are what's counted and visited: the count, `Next Issue` and `Before you save` agree (extends PRV-2, IN-6) | — | in-review |
| [E09-T04](T04-fill-slides.md) | The fill mode: every slide filled, a verse broken at the last word that fits, in one or two languages | SPL-8 | todo |
| [E09-T05](T05-typed-in-picker.md) | The typed-in picker moves from the inspector to the add field's bar (extends IN-9) | — | in-review |

The order is T01, T02, T03, T04, T05. T01 and T02 change the Review pane and its menus, so they are merged one after the other. T03 changes the model's count, the toolbar and the Export sheet; it comes before T04, whose slides carry the mark `split` on most slides, which T03 stops counting. T04's planner part could be built beside the others. T04 is risky (the planner): it is reviewed alone, and its plan is reviewed before it is built. T05 only moves a control, in the bar T01 changed; it can be built any time after T01.

## Exit gate

- **Tests:** `swift test` green on `main`.
- **Format, fit and app:** every earlier gate passes once more on `main`.
- **UI:** the epic gate's UI pass over the changed screens (the add field, the row's menus, the toolbar, the Export sheet, the pickers, the add field's typed-in line) finds nothing left to fix.
