---
status: todo
depends_on: [E06-T05, E06-T03]
---

# E07-T01: Breaks by hand in the preview

Start a new slide at a verse, join it back, or give it a slide of its own, on the slides themselves.

Covers: SPL-4, PRV-3

## Acceptance

- [ ] The model sets and clears one verse unit's decision on an entry and clears all of an entry's, as the [design](../../designs/slide-splitting.md#breaks-by-hand-spl-4) says: each is one undo step, a new decision replaces the old one, and the decisions stay with the entry through a fix of its text.
- [ ] The core's text layout gives, for each segment of a box's text, its range and where it starts on its line; a test holds that against the line rectangles.
- [ ] The large slide view marks the place between two verses, in the verse box of the first language that has both, and works as the [design](../../designs/app.md#breaks-by-hand-in-the-preview-prv-3) says: a click on a mark starts a new slide there; the join handle between two slides of a group in the grid pulls the next slide's first verse back, and isn't shown between the parts of a cut verse; a verse's context menu has all four choices.
- [ ] The keys work as the design says while the large view has the focus and never while a field is edited: ↑ ↓ move the verse cursor, also across slides; `B`, `J`, `A` and ⌫; `J` is off unless the verse is its slide's first. The `Slide` menu has the four actions with ⌥⌘B, ⌥⌘J, ⌥⌘A, ⌥⌘⌫, and a line under the slide names the plain keys.
- [ ] A verse with a decision shows a pin, dimmed when the decision changes nothing; the thumbnail and the entry's row count them; `Clear Breaks` removes an entry's decisions.
- [ ] A verse cut into parts shows no marks between its parts, and the view says why. A forced join that doesn't fit is made and flagged `overflow`.
- [ ] The command-line tool takes `--join <entry>=<verse>,…` and `--alone <entry>=<verse>,…`, read like `--break`.
- [ ] Every action is the state model's and is tested there; the screenshots option writes the large view with marks, a pinned verse and the join handle.
- [ ] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes.
- [ ] `docs/system/` describes breaks by hand.

## Sub-tickets

- [ ] The model's actions and the layout's segment places.
- [ ] The large view's marks, mouse and keys; the grid's join handle.
- [ ] The command-line options.
- [ ] The UI review; the `system/` doc and the scope's `where` column.

## Notes
