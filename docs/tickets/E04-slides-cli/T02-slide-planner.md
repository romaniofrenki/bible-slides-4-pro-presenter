---
status: in-review
depends_on: [E04-T01, E03-T04]
---

# E04-T02: The slide planner

Decide which verses of a passage share a slide, and give each slide its texts, label, fit results and issues.

Covers: SPL-1, SPL-2, OUT-7, OUT-8, OUT-10

## Acceptance

- [x] `SlidePlanner.plan(_:input:boxes:measurer:)` goes from a passage to `DeckSlide`s with no state and no side effects. Tests use the fake measurer and passages built in the test.
- [x] `onePerVerse` puts each verse unit on its own slide (SPL-1). `joinIfFits` is greedy: the next unit joins when, with it added, every verse box fits and no reference box that fits without it overflows; reference boxes count only in reference mode `slide` (SPL-2). A verse too long for its box stays alone on its slide, flagged; a reference too long for its box is flagged and doesn't stop joins.
- [x] Overrides by verse unit ID are applied on top of the mode: `newSlide`, `joinPrevious`, `alone`. A forced join that doesn't fit is kept and flagged `overflow` on the box that overflows. A single verse too long for an empty box is flagged the same way.
- [x] A verse box holds one segment per verse with its unit ID, and its number when numbers are shown (OUT-10); with numbers off there are none; a Psalm's title has none.
- [x] The reference box holds the reference text of the slide's units (`slide`, the default) or of the whole passage (`passage`) (OUT-8). The label is the slide's reference text in language 1 (OUT-7).
- [x] `DeckBox` gains its `Fit` and `DeckSlide` its issues, both with empty defaults, so the writer, the validator and their tests are untouched. Each slide carries a `Fit` per box and its issues, each naming its box: `overflow`, `tight`, and `noCounterpart` where a unit has no verse in one of the languages. A slide's unit IDs are read from its segments; every segment, in every language, carries its unit's ID.
- [x] With a two-translation passage, each language's verse and reference boxes are filled and all of them count for the fit. A passage with a language that `boxes` has no slots for gives a typed error.
- [x] The oracle's `Break on New Verse`-off passages, replanned with `joinIfFits`, never put on a slide a verse that the measurer says doesn't fit (checked where the oracle is present; skips with a reason otherwise).
- [x] `docs/system/` describes the planner.

## Sub-tickets

- [x] `SlidePlanInput`, the modes and overrides; `Fit` per box and issues on `DeckSlide`.
- [x] One per verse and join if it fits, with overrides and issues.
- [x] Box texts, reference modes and labels.
- [x] The `system/` doc and the scope's `where` column.

## Notes

- **Interface:** besides `noBox(Slot)`, `SlidePlannerError` has `tooManyTranslations(Int)`: a third translation has no `Slot.Language` to name in `noBox`.
- **Where things sit:** `SlideIssue` is in `Deck/` with `DeckSlide`, which holds it; the input types and the planner are in `Planning/`. `OracleBox.box` and `OracleBoxes.sequences(_:named:)` moved into `TestSupport`, shared by the fit test and the replanning test.
- **`DeckSlide.unitIDs`** reads the boxes in `Box.ID` order and puts a unit only one language has before the next unit it shares with the boxes read before. Two adjacent units that each exist in one language only can't be ordered from the segments alone; they come out in box order.
- **The oracle, replanned:** 4 `Break on New Verse`-off sequences, 54 verses, 27 slides; 1 single-verse slide overflows (a verse too long for the 90 pt box, which SPL-5 will split). No slide with two or more verses overflows.
- **Reference mode `passage`:** the rule skips reference boxes there, but no test can tell: the text is the same on every slide, so a reference box can't go from fitting to not.
- **Label:** the slide's reference text in language 1; a slide whose units all lack a language-1 verse gets an empty label. `PassageBuilder` doesn't make such units today (every unit is a verse of the typed-in translation), but a language 1 other than the typed-in one could.
- **Not checked here:** the replanning test on the Mac mini, and 75 pt (no oracle split points).
