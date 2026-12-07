---
status: done
depends_on: [E05-T05]
---

# E07-T06: The reference on the last slide only, or none

Two more ways to show the reference.

Covers: OUT-9

## Acceptance

- [x] `ReferenceMode` has `last` and `none`, planned as [planning](../../system/planning.md#what-a-slide-holds) says: in `last` the group's last slide holds the whole passage's reference in each language's own names and numbers, also in a language with no verse on that slide, and every other reference box is empty; in `none` all are empty.
- [x] An empty reference box never stops a join, is never flagged and doesn't move; labels and group names are unchanged; the last slide of a group whose last verse is cut into parts is its last part's slide.
- [x] The written file has empty reference elements where the deck has them and passes the validator.
- [x] The command-line tool's `--reference` takes `last` and `none`; the inspector's picker has the four values.
- [x] `docs/system/` describes the two modes.

## Sub-tickets

- [x] The modes in the planner.
- [x] The command-line option and the inspector.
- [x] The `system/` doc and the scope's `where` column.

## Notes

- `DeckSlideTests` pinned `ReferenceMode.allCases` as `[.slide, .passage]`; with the user's go-ahead it now names the four values.
- An empty reference box is still measured, like every box: empty text always fits and is never tight, so it is never flagged; it never moves (OUT-18).
- The command-line tool's parser takes any `ReferenceMode` raw value, so it accepted `last` and `none` as soon as the planner had them; only the usage and the error for an unknown value had to name them.
- The picker's longest choice is still `This Slide's Verses`, so the inspector's width is unchanged.
