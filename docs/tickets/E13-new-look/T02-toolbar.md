---
status: done
pr: 92
depends_on: [E13-T01]
---

# E13-T02: The toolbar's capsule groups

The toolbar's actions sit in rounded capsule groups as in the mockup: `New List | Add Reference`, `Undo | Redo`, the amber issue capsule `1 issue | Next Issue`, `Inspector`, and the prominent `Export…` ([design](../../designs/new-look.md#the-window)).

Covers: —

## Acceptance

- [x] The groups, their order and their places are the design's; the issue capsule shows only while there is an issue, tinted amber with the mark.
- [x] Every button keeps its icon and name, help, on and off state, menu item and shortcut, and VoiceOver label.
- [x] No control is drawn by hand: the system's toolbar grouping, a `ControlGroup` or one small reusable style.
- [x] At 1000 × 700 the count and `Next Issue` still fit (`toolbar.issues` in `15-review-states-smallest`).
- [x] `swift test` and `Scripts/check-app.sh` pass; the app doc's toolbar paragraph says how it is built.

## Sub-tickets

- [x] The groups and the issue capsule.
- [x] The pictures checked at both sizes; the app doc.

## Notes

- **The groups are the system's.** One `ToolbarItemGroup` per capsule and a fixed `ToolbarSpacer` between two groups (macOS 26 and later, where the system draws toolbar items on shared capsules). Before macOS 26 the spacers are left out and each button keeps its own bezel, as before E13: the groups sit side by side without a shared capsule. `Export…` is `.borderedProminent`, the one capsule in the accent color. `Inspector` became a button-style toggle, so the toolbar shows it on while the column is open, as the mockup does; its menu item and ⌥⌘I are unchanged.
- **The issue capsule** is the one small style of our own: the mark, the count, a 1 pt amber rule and a borderless `Next Issue` on a 28 pt capsule of `amberFill` with an `amberEdge` edge, the words in `amber`. The item hides the system's shared capsule behind it (`sharedBackgroundVisibility(.hidden)`, macOS 26 and later), and keeps 8 pt from its neighbours when it can't be centered. `80-new-look` now must name `toolbar.issues` too (test and `check-app.sh`).
- **Departure from the design, for the user to decide: no window title in the toolbar.** The design asks for `Bible Slides` at the toolbar's leading edge, as the mockup shows it; the built toolbar doesn't show it. Tried with `.unified(showsTitle: true)`: the system puts the title after the `.navigation` groups (after `Redo`), not before them, and at 1000 × 700 its width sends `Export…` into the toolbar's overflow menu (`»`). So the title stays hidden, as before E13 (the Window menu still names the window). The user may accept this, or ask for the title after `Redo` at the cost of `Export…` overflowing at the smallest size.
- **The trailing flexible space** is the system's `ToolbarSpacer(.flexible)` from macOS 26 (an item of our own would get a capsule of its own there), and the `Spacer` item before it.
- **`Next Issue`'s icon** changed from `arrow.down.circle` to `arrow.down`, the mockup's arrow: inside the capsule the circle read as a second control.
- **Overflow at the smallest size.** At 1000 × 700, inspector closed or open, every item fits; the issue capsule moves left of center to sit after `Undo | Redo`. Were the toolbar too full, the system's overflow menu takes the trailing items (seen with the title shown); nothing is clipped.
- **What the walk's pictures can't show, and still differs from the mockup.** The pictures draw a window that is not key, without the window server's materials: each toolbar button comes out on its own faint bezel and dimmed, and `Export…` without its accent fill. So the shared capsules of the two leading groups and the blue `Export…` are seen only on screen; they are the system's drawing of documented API, not checked by a picture. In the pictures the issue capsule also shows a short 1 pt amber line just outside each of its rounded ends; it goes when the capsule's background goes, and stays with every other way of drawing the same capsule tried (a stroke, `strokeBorder`, one shape or two, a continuous capsule, the rule removed, the region marker removed, the foreground set per child), so it looks like how the picture draws a toolbar item with its own background; whether it shows on screen is unchecked. The mockup's capsules are 30 high with dividers between the buttons of a group; the system's are its own height, without dividers.
- **Untested here:** the look on screen (macOS 27 here) and on the Mac mini's macOS, whatever version it runs (before 26: no shared capsules); VoiceOver read-out by hand.
