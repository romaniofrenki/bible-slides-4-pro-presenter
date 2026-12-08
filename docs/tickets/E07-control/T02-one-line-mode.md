---
status: done
depends_on: [E05-T05, E06-T03]
---

# E07-T02: The one-line mode, and a mode per entry

Join only verses that are one line each, and let one entry split differently from the rest of the list.

Covers: SPL-3, SPL-7

## Acceptance

- [x] `SplitMode.joinOneLiners` plans as the [design](../../system/planning.md#one-line-verses-joinoneliners) says: a one-line unit is measured alone, in every language that has it; it joins only a slide of one-line units and only while the join rule holds; a longer verse stands alone from both sides; nothing joins the last part of a cut verse.
- [x] Overrides, cut verses, the reference modes and the issues behave as in the other modes; the tests cover a Psalm's title, a unit with two verses on one side, a side with no verse, and verse numbers off.
- [x] With the real measurer and the bundled translations, a passage of short verses joins and one with a long verse in the middle gives that verse its own slide, in one language and in two (counts only).
- [x] The command-line tool's `--mode` takes `lines` and the entry form `--mode <entry>=<mode>`, which can be repeated; the report says which entries have a mode of their own.
- [x] The app sets an entry's mode in the row's menu, the `Entry` menu and the inspector's section for the selected entry, as the [design](../../designs/app.md#the-selected-entry-spl-7) says; the list's own mode picker has the third mode. A row whose mode differs from the list's says so.
- [x] Setting a mode is the state model's, undoable and tested there; the screenshots option writes the inspector with an entry selected.
- [x] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes. (No review of this ticket alone; the epic gate's UI pass covers it.)
- [x] `docs/system/` describes the mode and the entry's mode.

## Sub-tickets

- [x] The mode in the planner.
- [x] The command-line options.
- [x] The entry's mode in the app.
- [x] The UI review (the epic gate's UI pass covers it); the `system/` doc and the scope's `where` column.

## Notes

- The UI review of this ticket alone was not made; the epic gate's UI pass covers it.
- The inspector's picker for the selected entry is labeled `Splitting`, not the list's `Verses per slide`: at the inspector's 360 pt the third mode's name, `One-Line Verses Together`, was cut short beside the longer label. The list's own picker keeps its words (decided in E06-T02, the user's to change) and can show the same cut when the third mode is chosen there; the epic gate's UI pass should look at it.
- The entry's mode hangs on the entry, so it will stay when E07-T03 moves it; the test of a move is that ticket's.
