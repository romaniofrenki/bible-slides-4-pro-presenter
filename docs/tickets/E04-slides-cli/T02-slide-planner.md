---
status: todo
depends_on: [E04-T01, E03-T04]
---

# E04-T02: The slide planner

Decide which verses of a passage share a slide, and give each slide its texts, label, fit results and issues.

Covers: SPL-1, SPL-2, OUT-7, OUT-8, OUT-10

## Acceptance

- [ ] `SlidePlanner.plan(_:input:boxes:measurer:)` is a pure function from a passage to `DeckSlide`s. Tests use the fake measurer and passages built in the test.
- [ ] `onePerVerse` puts each verse unit on its own slide (SPL-1). `joinIfFits` adds the next unit only while every box of the slide still fits, the reference box included when its text depends on the slide (SPL-2).
- [ ] Overrides by verse unit ID are applied on top of the mode: `newSlide`, `joinPrevious`, `alone`. A forced join that doesn't fit is kept and flagged `overflow` on the box that overflows. A single verse too long for an empty box is flagged the same way.
- [ ] A verse box holds one segment per verse with its unit ID, and its number when numbers are shown (OUT-10); with numbers off there are none; a Psalm's title has none.
- [ ] The reference box holds the reference text of the slide's units (`slide`, the default) or of the whole passage (`passage`) (OUT-8). The label is the slide's reference text in language 1 (OUT-7).
- [ ] Each slide carries its unit IDs, a `Fit` per box, and its issues: `overflow`, `tight`, and `noCounterpart` where a unit has no verse in one of the languages.
- [ ] With a two-translation passage, each language's verse and reference boxes are filled and all of them count for the fit.
- [ ] The oracle's `Break on New Verse`-off passages, replanned with `joinIfFits`, never put on a slide a verse that the measurer says doesn't fit (checked where the oracle is present; skips with a reason otherwise).
- [ ] `docs/system/` describes the planner.

## Sub-tickets

- [ ] `SlidePlanInput`, the modes and overrides; the new fields of `DeckSlide`.
- [ ] One per verse and join if it fits, with overrides and issues.
- [ ] Box texts, reference modes and labels.
- [ ] The `system/` doc and the scope's `where` column.

## Notes
