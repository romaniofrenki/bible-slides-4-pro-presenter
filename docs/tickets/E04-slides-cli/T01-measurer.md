---
status: done
depends_on: [E02-T02]
pr: 17
---

# E04-T01: The measurer

Say whether a box's text fits its box the way ProPresenter would wrap it, and prove it on ProPresenter's own split points.

Covers: SPL-6

## Acceptance

- [x] `Measurer.measure(_:in:)` gives a `Fit`: height, line count, fits, tight. `TextKitMeasurer` measures the styler's drawn string with the model of the [design](../../designs/slide-splitting.md#fit-check-spl-6): the box's width less its margins and a 2 pt safety margin, no line fragment padding, no height margin; tight when it fits but not with 4 pt less width. The two margins are values of its model.
- [x] A box that shrinks its text always fits. An empty text fits with no lines. A font that isn't installed gives the styler's typed error, not a wrong measurement.
- [x] At 90 pt in the `bibleVerse` box of the fixture theme, 6 lines fit and 7 don't; at 75 pt in `bibleVerse_main`, 5 fit and 6 don't. The tests build their texts from made-up words.
- [x] Where the oracle is on the machine: for each of ProPresenter's split points, the slide before the split fits, and the same slide with the next slide's first word added doesn't; every other ProPresenter slide fits, apart from the one verse ProPresenter itself lets overflow. 0 mismatches over at least 19 points. The test skips with a reason that names this ticket when the oracle is missing.
- [x] A fake measurer for tests gives a `Fit` from characters per line and lines per box, with no fonts involved.
- [x] `docs/system/` describes the measurer and its model.

## Sub-tickets

- [x] `Fit`, `Measurer`, the fake.
- [x] `TextKitMeasurer` and its model.
- [x] The oracle test; the oracle-reading helper shared with the writer's test.
- [x] The `system/` doc and the scope's `where` column.

## Notes

- **Built:** [planning](../../system/planning.md). `Measurer.measure` throws `StylerError` (typed throws). `FakeMeasurer` lives in `TestSupport`, which now depends on `SlidesCore`.
- **Oracle, on the MacBook:** 19 split points (90 pt: RU 11, EN 8), 157 verse boxes, 0 mismatches, 0 false overflows; `Esther 8:9` overflows as in ProPresenter; 1 tight box (`Psalms 119:100-120` slide 3), as round 2 found. The writer's `Oracle RTF` test still checks 254 boxes, now through the shared `OracleBoxes`.
- **Round 1's point** (`Числа 7:12-14`) is only in the committed [boxes.json](../../../spikes/fit/boxes.json), so the fit test reads that file too. If that file is ever removed, the test asks for 18 points instead of 19: the 19th lives only there.
- **Checked by mutation:** with the container 1 pt wider than the model's, the test fails on exactly the point round 2 names (#10, unsafe side).
- **A container with no room** is laid out 1 pt wide: TextKit reads a zero width as one unwrapped line.
- **A trailing line break** is an empty last line, counted in `lines` and `height`; TextKit makes it 0.48 pt taller than a set line at 90 pt.
- **Untested here:** the Mac mini (the design's open question). No 75 pt split point exists (ProPresenter never splits a verse in `Double Lang`); 75 pt is checked on the fit side only.
