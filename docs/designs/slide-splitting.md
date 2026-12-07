# Slide splitting

Decides which verses go on which slide, using a check of whether text fits in the layout's box that matches ProPresenter's line wrapping. This is what the app adds over ProPresenter: ProPresenter either cuts verses mid-sentence or gives every verse its own slide ([current workflow](../research/2026-12-07-current-workflow.md)).

Covers: SPL-1, SPL-2, SPL-3, SPL-4, SPL-5, SPL-6, SPL-7.

## Design

### Model and interfaces

Two modules of `SlidesCore` do the work ([modules](app.md#modules)): the measurer says whether a text fits a box, and the planner decides which verses share a slide.

| Interface | What it does |
|---|---|
| `Measurer.measure(_ text: BoxText, in box: Box) throws(StylerError)` (protocol, built: [planning](../system/planning.md)) | The `Fit` of that text in that box: its height, its line count, whether it fits, and whether the fit is tight. Adapters: `TextKitMeasurer`, and `FakeMeasurer` for tests |
| `SlidePlanner.plan(_ passage:, input:, boxes:, measurer:) throws` | The slides of one passage, as `DeckSlide`s: the text of every mapped box, the label, each box's `Fit`, and the slide's issues. It has no state and no side effects; it throws only what the measurer throws, or when the passage has a language that `boxes` has no slots for |

- **`boxes`** is the layout's box for each slot, from the resolved `SlotMapping`. The planner fills the verse slot and the reference slot of every language the passage has, so one language and two are the same code.
- **`SlidePlanInput`:** the splitting mode, the break overrides keyed by verse unit ID, the reference mode, whether verse numbers are shown, and whether the reference box follows the text (OUT-18). It belongs to one entry of the list ([the job](presentation-output.md#the-job)), so two entries with the same reference never share overrides.
- **The planner's result is the deck's own slide type.** A `DeckSlide` carries what the writer needs (label, text per box) and what the preview and manual splitting need (a `Fit` per box, issues). There is no separate planned-slide type to translate from.
- **Which verses a slide holds** is read from its segments: every segment carries the ID of its verse unit, in every language (a language-2 segment carries the unit's ID, not its own verse's location), and the part it is when a verse is split (SPL-5). The slide stores no second list of units.
- **Where they sit:** the `Fit` on each `DeckBox`, the issues on the `DeckSlide`. Both have empty defaults, so the writer and the validator, which ignore them, are untouched.
- **Issues** are per slide and name the box: `overflow` (the text doesn't fit; ProPresenter would cut it off), `tight` (it fits only just), `noCounterpart` (a verse without a counterpart in the other language, SRC-9), `split` (the slide holds a part of a verse that was cut, SPL-5).

### Planner

`SlidePlanner.plan` works in four steps, every time:

1. **Takes the default** break decision for each verse unit from the mode:
   - `onePerVerse` (SPL-1);
   - `joinIfFits` (SPL-2);
   - `joinOneLiners` (SPL-3).
2. **Applies `overrides`** on top. These are keyed by verse unit ID: `newSlide`, `joinPrevious` or `alone` (SPL-4).
3. **Builds the slides** and measures every box on each one. A verse box gets one segment per verse, with its number when numbers are shown; a Psalm's title never gets a number. A reference box gets the passage's reference text for the slide's units or for the whole passage, by the reference mode. The label is the slide's reference text in language 1 (OUT-7).
4. **Flags problems.** A forced join that overflows is kept and flagged `overflow`; it never fails silently. A single verse too long for an empty box is flagged the same way until SPL-5 splits it.

So the manual mode is only another source of overrides. The command-line tool accepts breaks from Phase 1, so the path is tested long before the screen for it exists (PRV-3).

### Join if it fits (SPL-2)

The planner goes through the units in order and is greedy. The next unit joins the current slide when, with it added:

- every verse box fits, in each language; and
- no reference box that fits without it overflows with it. Reference boxes count only when their text changes with the slide (reference mode `slide`, OUT-8).

Otherwise the unit starts a new slide. Verses are never cut, except by SPL-5.

Two cases follow from the rule. A verse too long for its box stays alone on its slide, flagged `overflow`: nothing joins a verse box that already overflows. A reference too long for its box even with one verse is flagged `overflow` too, but doesn't stop joins, since joining can't make it fit: it never turns the mode into one verse per slide without saying so.

### One-line verses (SPL-3)

A verse counts as one line if it measures as one line in every verse box. Runs of one-line verses join up to the fit limit; a longer verse always gets its own slide.

### A verse too long for an empty box (SPL-5)

A verse unit whose text doesn't fit an empty verse box, in any language, is split into parts, and each part gets a slide.

- **Where it is cut:** at the last word that still fits. Words are what spaces separate; a single word too wide for the box stays whole on its own part and is flagged `overflow`.
- **How many parts:** each language is cut on its own, and the unit gets as many parts as the language that needs most. A language that needs fewer is cut into that many parts with the same number of words in each, give or take one, so every slide of the verse has text in both languages. If one of those parts doesn't fit, that language keeps its own cuts and its last parts stay empty.
- **What a part is:** a segment that carries the unit's ID and which part it is (2 of 3). A verse's number is shown where the verse begins, so a later part of the same verse has none. A unit that holds several verses of a translation is cut as one run of words; a part can end one verse and begin the next, which then shows its number there.
- **Its slides:** every part's slide is labeled with the verse (`Числа 7:13`), as ProPresenter labels a verse it cuts. Its reference box follows the reference mode like any slide's: the verse in mode `slide`, the whole passage in mode `passage`. Each such slide gets the issue `split`, which the preview marks (PRV-2).
- **Next to other verses:** nothing joins a slide that holds a first or middle part. The last part's slide is an ordinary slide: the next unit joins it when the join rule allows.
- **Overrides:** the breaks between the parts are the planner's. An override applies to the unit as a whole: `joinPrevious` on the next unit joins the last part's slide; `newSlide` and `alone` on a split verse act on its first and last part. `joinPrevious` on the split verse itself has no effect: a verse that doesn't fit an empty box starts on a slide of its own.

ProPresenter sets no precedent here: in two-language mode it never splits a verse, it leaves both boxes overflowing ([round 2](../research/2026-12-07-fit-oracle-round-2.md#one-verse-too-long-for-the-two-language-layout)).

### Fit check (SPL-6)

Built: the measurer and its model, checked against ProPresenter's own splits ([planning](../system/planning.md)). "Fits" means ProPresenter would show all of the text: the theme's boxes never shrink text (`Scaling: None`), so text taller than the box is cut off, hidden, and the box marked with a yellow warning rectangle. A slide fits when no box on it would overflow.

Still to build here: the planner turns a box's `Fit` into the slide's issues, `overflow` when it doesn't fit and `tight` when it fits only just, so the preview flags the slide for a check in ProPresenter (PRV-2).

### Per-reference mode (SPL-7)

Each entry of the list can carry its own splitting mode; if it has none, it uses the list's default ([the job](presentation-output.md#the-job)).

## Decisions

| What | Why |
|---|---|
| Overrides keyed by verse, not by slide | They survive changes of mode, theme and translation |
| A forced overflow is kept and flagged | You decide what to do; the app doesn't silently override your choice |
| The planner returns deck slides, not a type of its own | A planned slide and a deck slide would hold the same things; one type means the preview shows exactly what is written |

## Open questions

- **Mac mini:** the 19 points are measured on the MacBook only. Rerun the `Oracle fit` test (`swift test` with `ORACLE_DIR` set to a copy of the oracle files) on the Mac mini; if it disagrees on the unsafe side, fall back to full-size verse numbers ([round 2](../research/2026-12-07-fit-oracle-round-2.md#coverage-against-the-s2-gate)).
- **75 pt:** no split point can come from ProPresenter, which never splits a verse in `Double Lang`. 75 pt rests on the 90 pt points plus fit-side checks.
- **More points with 3-digit verse numbers** in both languages: the 0.55–0.60 window is fitted on the same 19 points and its edges come from them.
