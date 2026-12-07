---
status: todo
depends_on: [E02-T02]
---

# E04-T01: The measurer

Say whether a box's text fits its box the way ProPresenter would wrap it, and prove it on ProPresenter's own split points.

Covers: SPL-6

## Acceptance

- [ ] `Measurer.measure(_:in:)` gives a `Fit`: height, line count, fits, tight. `TextKitMeasurer` measures the styler's drawn string with the model of the [design](../../designs/slide-splitting.md#fit-check-spl-6): the box's width less its margins and a 2 pt safety margin, no line fragment padding, no height margin; tight when it fits but not with 4 pt less width. The two margins are values of its model.
- [ ] A box that shrinks its text always fits. An empty text fits with no lines. A font that isn't installed gives the styler's typed error, not a wrong measurement.
- [ ] At 90 pt in the `bibleVerse` box of the fixture theme, 6 lines fit and 7 don't; at 75 pt in `bibleVerse_main`, 5 fit and 6 don't. The tests build their texts from made-up words.
- [ ] Where the oracle is on the machine: for each of ProPresenter's split points, the slide before the split fits, and the same slide with the next slide's first word added doesn't; every other ProPresenter slide fits, apart from the one verse ProPresenter itself lets overflow. 0 mismatches over at least 19 points. The test skips with a reason that names this ticket when the oracle is missing.
- [ ] A fake measurer for tests gives a `Fit` from characters per line and lines per box, with no fonts involved.
- [ ] `docs/system/` describes the measurer and its model.

## Sub-tickets

- [ ] `Fit`, `Measurer`, the fake.
- [ ] `TextKitMeasurer` and its model.
- [ ] The oracle test; the oracle-reading helper shared with the writer's test.
- [ ] The `system/` doc and the scope's `where` column.

## Notes
