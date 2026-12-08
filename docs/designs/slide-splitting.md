# Slide splitting

Decides which verses go on which slide, using a check of whether text fits in the layout's box that matches ProPresenter's line wrapping. This is what the app adds over ProPresenter: ProPresenter either cuts verses mid-sentence or gives every verse its own slide ([current workflow](../research/2026-12-07-current-workflow.md)).

The measurer (SPL-6), the planner with one per verse (SPL-1), join if it fits (SPL-2), break overrides and splitting a verse too long for an empty box (SPL-5) are built: [planning](../system/planning.md). So is a mode per entry (SPL-7), set from the command line ([cli](../system/cli.md)) and in the app ([app](../system/app.md#the-selected-entry-spl-7)). (SPL-3, joining only one-line verses, was removed by the user; SPL-8, filling slides, is built too.) This design keeps what is still open.

Covers: SPL-4.

## Design

### Breaks by hand (SPL-4)

Built: the overrides and the planner's rule ([planning](../system/planning.md#which-units-share-a-slide)), setting and clearing them in the app's preview ([app](../system/app.md#breaks-by-hand-prv-3)), and `--break`, `--join` and `--alone` in the command-line tool ([cli](../system/cli.md#slides-cli-make)). Nothing of it is left to build.

### Fit check (SPL-6)

Built: the measurer, its model and the planner's `overflow` and `tight` issues ([planning](../system/planning.md)).

## Decisions

The planner's decisions are in [planning](../system/planning.md#decisions).

## Open questions

- **Mac mini:** the 19 points are measured on the MacBook only. Rerun the `Oracle fit` test (`swift test` with `ORACLE_DIR` set to a copy of the oracle files) on the Mac mini; if it disagrees on the unsafe side, fall back to full-size verse numbers ([round 2](../research/2026-12-07-fit-oracle-round-2.md#coverage-against-the-s2-gate)).
- **75 pt:** no split point can come from ProPresenter, which never splits a verse in `Double Lang`. 75 pt rests on the 90 pt points plus fit-side checks.
- **More points with 3-digit verse numbers** in both languages: the 0.55–0.60 window is fitted on the same 19 points and its edges come from them.
