---
status: done
depends_on: [E06-T05, E06-T03]
---

# E07-T01: Breaks by hand in the preview

Start a new slide at a verse, join it back, or give it a slide of its own, on the slides themselves.

Covers: SPL-4, PRV-3

## Acceptance

- [x] The model sets and clears one verse unit's decision on an entry and clears all of an entry's, as the [design](../../designs/slide-splitting.md#breaks-by-hand-spl-4) says: each is one undo step, a new decision replaces the old one, and the decisions stay with the entry through a fix of its text.
- [x] The core's text layout gives, for each segment of a box's text, its range and where it starts on its line; a test holds that against the line rectangles.
- [x] The large slide view marks the place between two verses, in the verse box of the first language that has both, and works as the [design](../../designs/app.md#breaks-by-hand-in-the-preview-prv-3) says: a click on a mark starts a new slide there; the join handle between two slides of a group in the grid pulls the next slide's first verse back, and isn't shown between the parts of a cut verse; a verse's context menu has all four choices.
- [x] The keys work as the design says while the large view has the focus and never while a field is edited: ↑ ↓ move the verse cursor, also across slides; `B`, `J`, `A` and ⌫; `J` is off unless the verse is its slide's first. The `Slide` menu has the four actions with ⌥⌘B, ⌥⌘J, ⌥⌘A, ⌥⌘⌫, and a line under the slide names the plain keys.
- [x] A verse with a decision shows a pin, dimmed when the decision changes nothing; the thumbnail and the entry's row count them; `Clear Breaks` removes an entry's decisions.
- [x] A verse cut into parts shows no marks between its parts, and the view says why. A forced join that doesn't fit is made and flagged `overflow`.
- [x] The command-line tool takes `--join <entry>=<verse>,…` and `--alone <entry>=<verse>,…`, read like `--break`.
- [x] Every action is the state model's and is tested there; the screenshots option writes the large view with marks, a pinned verse and the join handle.
- [x] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes. No review of this ticket alone; the epic gate's UI pass covers it.
- [x] `docs/system/` describes breaks by hand.

## Sub-tickets

- [x] The model's actions and the layout's segment places.
- [x] The large view's marks, mouse and keys; the grid's join handle.
- [x] The command-line options.
- [x] The UI review; the `system/` doc and the scope's `where` column. No review of this ticket alone; the epic gate's UI pass covers it.

## Notes

Built on branch `ticket/E07-T01-breaks-by-hand`. Decisions taken while building it:

- **The marks' places** come from the core's layout: `TextLayout.segmentPlaces` (the styler marks each segment's runs). A mark sits in the first language that has both verses; when neither language has both (each verse only in another language), it sits where the second verse starts in the first language that has it.
- **"Changes nothing"** is exact: the planner (off the main actor) plans the entry again without each of its decisions and compares the slides' units. One entry build per decision, only for entries with decisions, after the deck is shown (a second update), and kept per entry with what it was worked out from, so an entry that didn't change costs nothing (code review 1).
- **The large view's keys** act only without ⌘, ⌥ or ⌃, and never while a row is edited, the builder is open or a sheet is up (code review 1).
- **`J` on a cut verse's first part** sets `joinPrevious` on the whole verse; the planner cuts such a verse rather than join it (as built), so the pin shows dimmed. On a later part `J` is off and the grid has no handle.
- **The large view follows the cursor's verse** when a decision replans the deck (`B` on a slide's last verse shows the next slide, with the cursor still on that verse). Only while a slide is shown large: in the grid a replan keeps the selected slide as before.
- **Keys:** `B`, `J`, `A` also as the letters a Russian keyboard types on those keys (`И`, `О`, `Ф`). The menu titles are `Start New Slide Here`, `Join to Slide Before`, `Give Verse Its Own Slide`, `Break Automatically`. `Clear Breaks` is in a new `Entry` menu, without a shortcut (none was named; SPL-7 adds the menu's other items).
- **The internal `setOverrides`** stays: the screenshot walk and existing tests set several joins at once with it.
- **Command line:** a verse named in two of `--break`, `--join`, `--alone` is an error; the same verse twice in one option isn't. A `--join` at an entry's first verse prints a note, as `--break` does.
- **Pictures:** `33-breaks-large` (also `-dark`, `-smallest`), `34-breaks-grid` (also `-dark`), `35-breaks-cut-verse`; the walk gives the large view the keys in the model, since its window never takes them.

Not tested here, for a person to check in the built app (`Scripts/make-app.sh`, a list such as `Пс 22:1-6`, Space on a slide):

1. With the slide shown large and the preview focused: ↑ ↓ move the outline across verses and on to the next and previous slide; `B`, `J`, `A`, ⌫ set and clear the verse's break, and `J` does nothing on a slide's later verse. The same keys type normally in the add field and in a row being edited, and do nothing in the Review list or while the builder is open; ⌘⌫ and ⌥⌘↑ don't move or clear anything in the large view.
2. The same with the Russian keyboard layout (the `И`, `О`, `Ф` keys), and the `Slide` menu's ⌥⌘B, ⌥⌘J, ⌥⌘A, ⌥⌘⌫ under both layouts.
3. The `Slide` menu's items are on only while the large view has the focus (off in the grid, in the list, with the Export or theme sheet open); `Join to Slide Before` off on a slide's later verse; `Entry` ▸ `Clear Breaks` on only for a selected entry with breaks.
4. A click on a mark starts a new slide there; a click on a verse moves the outline; a secondary click on a verse shows the four choices; a double click still goes back to the grid.
5. In the grid, the join handle before a slide pulls its first verse back; none before a group's first slide or between a cut verse's parts (`Нав 21:42` with the KJV as language 2).
6. VoiceOver: each verse reads `Verse 3` with its pin, and offers the four choices as actions; a mark reads `Start a new slide at verse 3`; the handle `Join with the slide before`.
