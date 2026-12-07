---
status: todo
depends_on: [E05-T04]
---

# E05-T05: The reference box follows the text

Move each reference box up by the lines its verse box leaves empty.

Covers: OUT-18

## Acceptance

- [ ] The planner sets the reference box's frame as the [design](../../designs/presentation-output.md#reference-box-follows-the-text-out-18) says: up by the verse box's empty lines times the line height, from the slide's own fit; a full box moves nothing; the box never moves below its place in the layout.
- [ ] A verse box that isn't top-aligned, or that shrinks its text, or that is empty, leaves its reference box in place.
- [ ] With two languages each reference box follows its own verse box.
- [ ] The setting is on by default and can be turned off for a list; the command-line tool has the option.
- [ ] The written file carries the moved frame in the reference element's bounds and still passes the validator; with the setting off, every frame is the layout's.
- [ ] With the real measurer and the fixture theme's `BibleVerses Regular` boxes: a three-line verse moves the reference up by three line heights (within half a point), a six-line verse by none.
- [ ] `docs/system/` describes the rule.

## Sub-tickets

- [ ] The frame rule in the planner, and the setting.
- [ ] The command-line option; the written file.
- [ ] The `system/` doc and the scope's `where` column.

## Notes
