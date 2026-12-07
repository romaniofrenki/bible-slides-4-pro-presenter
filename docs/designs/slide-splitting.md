# Slide splitting

Decides which verses go on which slide, using a check of whether text fits in the layout's box that matches ProPresenter's line wrapping. This is what the app adds over ProPresenter: ProPresenter either cuts verses mid-sentence or gives every verse its own slide ([current workflow](../research/2026-12-07-current-workflow.md)).

The measurer (SPL-6) and the planner with one per verse (SPL-1), join if it fits (SPL-2) and break overrides are built: [planning](../system/planning.md). This design keeps what is still open.

Covers: SPL-3, SPL-4, SPL-5, SPL-7.

## Design

### More modes in the planner

The planner takes each unit's default break from `SplitMode`, applies the overrides on top, builds and measures each slide and flags its issues ([planning](../system/planning.md#the-slide-planner-sourcesslidescoreplanning)). Still to add there:

- the mode `joinOneLiners` (SPL-3);
- splitting a verse too long for an empty box (SPL-5); until then such a verse stays alone on its slide, flagged `overflow`.

### Manual breaks (SPL-4)

The overrides (`newSlide`, `joinPrevious`, `alone`, keyed by verse unit ID) are built. The manual mode is only another source of them: the command-line tool accepts breaks from Phase 1, so the path is tested long before the screen for it exists (PRV-3). Still to build: the screen.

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

Built: the measurer, its model and the planner's `overflow` and `tight` issues ([planning](../system/planning.md)).

### Per-reference mode (SPL-7)

Each entry of the list can carry its own splitting mode; if it has none, it uses the list's default ([the job](presentation-output.md#the-job)).

## Decisions

None open; the planner's are in [planning](../system/planning.md#decisions).

## Open questions

- **Mac mini:** the 19 points are measured on the MacBook only. Rerun the `Oracle fit` test (`swift test` with `ORACLE_DIR` set to a copy of the oracle files) on the Mac mini; if it disagrees on the unsafe side, fall back to full-size verse numbers ([round 2](../research/2026-12-07-fit-oracle-round-2.md#coverage-against-the-s2-gate)).
- **75 pt:** no split point can come from ProPresenter, which never splits a verse in `Double Lang`. 75 pt rests on the 90 pt points plus fit-side checks.
- **More points with 3-digit verse numbers** in both languages: the 0.55–0.60 window is fitted on the same 19 points and its edges come from them.
