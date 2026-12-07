# Slide splitting

Decides which verses go on which slide, using a check of whether text fits in the layout's box that matches ProPresenter's line wrapping. This is what the app adds over ProPresenter: ProPresenter either cuts verses mid-sentence or gives every verse its own slide ([current workflow](../research/2026-12-07-current-workflow.md)).

The measurer (SPL-6), the planner with one per verse (SPL-1), join if it fits (SPL-2), break overrides and splitting a verse too long for an empty box (SPL-5) are built: [planning](../system/planning.md). This design keeps what is still open.

Covers: SPL-3, SPL-4, SPL-7.

## Design

### More modes in the planner

The planner takes each unit's default break from `SplitMode`, applies the overrides on top, builds and measures each slide and flags its issues ([planning](../system/planning.md#the-slide-planner-sourcesslidescoreplanning)). Still to add there:

- the mode `joinOneLiners` (SPL-3).

### Manual breaks (SPL-4)

The overrides (`newSlide`, `joinPrevious`, `alone`, keyed by verse unit ID) are built. The manual mode is only another source of them: the command-line tool accepts breaks from Phase 1, so the path is tested long before the screen for it exists (PRV-3). Still to build: the screen.

### One-line verses (SPL-3)

A verse counts as one line if it measures as one line in every verse box. Runs of one-line verses join up to the fit limit; a longer verse always gets its own slide.

### Fit check (SPL-6)

Built: the measurer, its model and the planner's `overflow` and `tight` issues ([planning](../system/planning.md)).

### Per-reference mode (SPL-7)

Each entry of the list can carry its own splitting mode; if it has none, it uses the list's default ([the job](../system/planning.md#the-job)).

## Decisions

None open; the planner's are in [planning](../system/planning.md#decisions).

## Open questions

- **Mac mini:** the 19 points are measured on the MacBook only. Rerun the `Oracle fit` test (`swift test` with `ORACLE_DIR` set to a copy of the oracle files) on the Mac mini; if it disagrees on the unsafe side, fall back to full-size verse numbers ([round 2](../research/2026-12-07-fit-oracle-round-2.md#coverage-against-the-s2-gate)).
- **75 pt:** no split point can come from ProPresenter, which never splits a verse in `Double Lang`. 75 pt rests on the 90 pt points plus fit-side checks.
- **More points with 3-digit verse numbers** in both languages: the 0.55–0.60 window is fitted on the same 19 points and its edges come from them.
