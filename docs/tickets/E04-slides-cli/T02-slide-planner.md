---
status: todo
depends_on: [E04-T01, E03-T04]
---

# E04-T02: The slide planner

Decide which verses of a passage share a slide, and give each slide its texts, label, fit results and issues.

Covers: SPL-1, SPL-2, OUT-7, OUT-8, OUT-10

## Acceptance

- [ ] `SlidePlanner.plan(_:input:boxes:measurer:)` goes from a passage to `DeckSlide`s with no state and no side effects. Tests use the fake measurer and passages built in the test.
- [ ] `onePerVerse` puts each verse unit on its own slide (SPL-1). `joinIfFits` is greedy: the next unit joins when, with it added, every verse box fits and no reference box that fits without it overflows; reference boxes count only in reference mode `slide` (SPL-2). A verse too long for its box stays alone on its slide, flagged; a reference too long for its box is flagged and doesn't stop joins.
- [ ] Overrides by verse unit ID are applied on top of the mode: `newSlide`, `joinPrevious`, `alone`. A forced join that doesn't fit is kept and flagged `overflow` on the box that overflows. A single verse too long for an empty box is flagged the same way.
- [ ] A verse box holds one segment per verse with its unit ID, and its number when numbers are shown (OUT-10); with numbers off there are none; a Psalm's title has none.
- [ ] The reference box holds the reference text of the slide's units (`slide`, the default) or of the whole passage (`passage`) (OUT-8). The label is the slide's reference text in language 1 (OUT-7).
- [ ] `DeckBox` gains its `Fit` and `DeckSlide` its issues, both with empty defaults, so the writer, the validator and their tests are untouched. Each slide carries a `Fit` per box and its issues, each naming its box: `overflow`, `tight`, and `noCounterpart` where a unit has no verse in one of the languages. A slide's unit IDs are read from its segments; every segment, in every language, carries its unit's ID.
- [ ] With a two-translation passage, each language's verse and reference boxes are filled and all of them count for the fit. A passage with a language that `boxes` has no slots for gives a typed error.
- [ ] The oracle's `Break on New Verse`-off passages, replanned with `joinIfFits`, never put on a slide a verse that the measurer says doesn't fit (checked where the oracle is present; skips with a reason otherwise).
- [ ] `docs/system/` describes the planner.

## Sub-tickets

- [ ] `SlidePlanInput`, the modes and overrides; `Fit` per box and issues on `DeckSlide`.
- [ ] One per verse and join if it fits, with overrides and issues.
- [ ] Box texts, reference modes and labels.
- [ ] The `system/` doc and the scope's `where` column.

## Notes
