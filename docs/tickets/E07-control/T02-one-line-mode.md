---
status: todo
depends_on: [E05-T05, E06-T03]
---

# E07-T02: The one-line mode, and a mode per entry

Join only verses that are one line each, and let one entry split differently from the rest of the list.

Covers: SPL-3, SPL-7

## Acceptance

- [ ] `SplitMode.joinOneLiners` plans as the [design](../../designs/slide-splitting.md#one-line-verses-spl-3) says: a one-line unit is measured alone, in every language that has it; it joins only a slide of one-line units and only while the join rule holds; a longer verse stands alone from both sides; nothing joins the last part of a cut verse.
- [ ] Overrides, cut verses, the reference modes and the issues behave as in the other modes; the tests cover a Psalm's title, a unit with two verses on one side, a side with no verse, and verse numbers off.
- [ ] With the real measurer and the bundled translations, a passage of short verses joins and one with a long verse in the middle gives that verse its own slide, in one language and in two (counts only).
- [ ] The command-line tool's `--mode` takes `lines` and the entry form `--mode <entry>=<mode>`, which can be repeated; the report says which entries have a mode of their own.
- [ ] The app sets an entry's mode in the row's menu, the `Entry` menu and the inspector's section for the selected entry, as the [design](../../designs/app.md#the-selected-entry-spl-7) says; the list's own mode picker has the third mode. A row whose mode differs from the list's says so.
- [ ] Setting a mode is the state model's, undoable and tested there; the screenshots option writes the inspector with an entry selected.
- [ ] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes.
- [ ] `docs/system/` describes the mode and the entry's mode.

## Sub-tickets

- [ ] The mode in the planner.
- [ ] The command-line options.
- [ ] The entry's mode in the app.
- [ ] The UI review; the `system/` doc and the scope's `where` column.

## Notes
