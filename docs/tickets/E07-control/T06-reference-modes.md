---
status: todo
depends_on: [E05-T05]
---

# E07-T06: The reference on the last slide only, or none

Two more ways to show the reference.

Covers: OUT-9

## Acceptance

- [ ] `ReferenceMode` has `last` and `none`, planned as the [design](../../designs/presentation-output.md#text-on-a-slide) says: in `last` the group's last slide holds the whole passage's reference in each language's own names and numbers, also in a language with no verse on that slide, and every other reference box is empty; in `none` all are empty.
- [ ] An empty reference box never stops a join, is never flagged and doesn't move; labels and group names are unchanged; the last slide of a group whose last verse is cut into parts is its last part's slide.
- [ ] The written file has empty reference elements where the deck has them and passes the validator.
- [ ] The command-line tool's `--reference` takes `last` and `none`; the inspector's picker has the four values.
- [ ] `docs/system/` describes the two modes.

## Sub-tickets

- [ ] The modes in the planner.
- [ ] The command-line option and the inspector.
- [ ] The `system/` doc and the scope's `where` column.

## Notes
