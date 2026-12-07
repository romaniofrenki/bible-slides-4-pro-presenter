# Slide splitting

Decides which verses go on which slide, using a check of whether text fits in the layout's box that matches ProPresenter's line wrapping. This is what the app adds over ProPresenter: ProPresenter either cuts verses mid-sentence or gives every verse its own slide ([current workflow](../research/2026-12-07-current-workflow.md)).

The measurer (SPL-6), the planner with one per verse (SPL-1), join if it fits (SPL-2), break overrides and splitting a verse too long for an empty box (SPL-5) are built: [planning](../system/planning.md). This design keeps what is still open.

Covers: SPL-3, SPL-4, SPL-7.

## Design

### One-line verses (SPL-3)

A third `SplitMode`, `joinOneLiners`, next to `onePerVerse` and `joinIfFits`.

- **A one-line unit** measures as one line, alone, in the verse box of every language that has a verse for it (its number counted, as on the slide). A language with no verse for the unit doesn't count against it.
- **The rule:** a unit joins the slide before it exactly when it is a one-line unit, every unit already on that slide is one, and the join rule of `joinIfFits` holds for the slide with it. So a unit that isn't one-line starts a new slide, and so does the unit after it; a one-line unit that only fails the fit starts a new slide that the next one-line units may join. Short verses gather, and a longer verse always stands alone. The last part of a verse cut into parts is not a one-line slide: nothing joins it in this mode.
- **Everything else is the planner's as built:** overrides apply on top (a forced join joins whatever the lines say), a verse too long for an empty box is still cut into parts, and the issues are the same.
- **Cost:** one more measurement per unit and language, made only in this mode.

### A mode per entry (SPL-7)

`ListEntry.mode` is built and the job uses it over the list's ([the job](../system/planning.md#the-job)). Still to build are the two ways to set it:

- **Command-line tool:** `--mode` takes the third mode's name, `lines`, and also an entry, `--mode 3=verse`; the entry form can be repeated, and an entry without one uses the list's. The report names the mode of an entry that has its own.
- **App:** the entry's row menu, and the same choice in the inspector's section for the selected entry ([app](app.md#the-selected-entry-spl-7)).

### Breaks by hand (SPL-4)

The overrides (`newSlide`, `joinPrevious`, `alone`, keyed by verse unit ID) are built, and the command-line tool sets `newSlide` with `--break`. Still to build:

- **In the model:** setting and clearing one unit's decision on an entry, and clearing all of an entry's, each one undoable step. Setting a decision replaces the one the unit had. The deck doesn't change: the preview finds a slide's entry by `entryID` and its units by `unitIDs`, and marks those the entry has a decision for.
- **The screen** is the preview ([app](app.md#breaks-by-hand-in-the-preview-prv-3)).
- **Command-line tool:** `--join <entry>=<verse>,…` and `--alone <entry>=<verse>,…`, read like `--break`.
- **What a break can't do:** cut inside a verse. A verse cut into parts by the planner (SPL-5) keeps its parts; a decision on it applies to the whole unit, as built.

### Fit check (SPL-6)

Built: the measurer, its model and the planner's `overflow` and `tight` issues ([planning](../system/planning.md)).

## Decisions

| What | Why |
|---|---|
| A one-line unit is measured alone, in every language that has it | The mode's promise is "short verses share a slide": a verse that wraps in either language isn't short on screen |
| A longer verse stands alone in `joinOneLiners`, also from the verse after it | Otherwise a long verse would open a slide that short ones then fill, which is `joinIfFits` again |

The planner's other decisions are in [planning](../system/planning.md#decisions).

## Open questions

- **Mac mini:** the 19 points are measured on the MacBook only. Rerun the `Oracle fit` test (`swift test` with `ORACLE_DIR` set to a copy of the oracle files) on the Mac mini; if it disagrees on the unsafe side, fall back to full-size verse numbers ([round 2](../research/2026-12-07-fit-oracle-round-2.md#coverage-against-the-s2-gate)).
- **75 pt:** no split point can come from ProPresenter, which never splits a verse in `Double Lang`. 75 pt rests on the 90 pt points plus fit-side checks.
- **More points with 3-digit verse numbers** in both languages: the 0.55–0.60 window is fitted on the same 19 points and its edges come from them.
