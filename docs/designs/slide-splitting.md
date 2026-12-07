# Slide splitting

Decides which verses go on which slide, using a check of whether text fits in the layout's box that matches ProPresenter's line wrapping. This is what the app adds over ProPresenter: ProPresenter either cuts verses mid-sentence or gives every verse its own slide ([current workflow](../research/2026-12-07-current-workflow.md)).

Covers: SPL-1, SPL-2, SPL-3, SPL-4, SPL-5, SPL-6, SPL-7.

## Design

### Planner

`plan(passage, input, mapping, measurer) -> [PlannedSlide]` is a pure function. Every time, it:

1. **Takes the default** break decision for each verse from the mode:
   - `onePerVerse` (SPL-1);
   - `joinIfFits` (SPL-2);
   - `joinOneLiners` (SPL-3).
2. **Applies `overrides`** on top. These are keyed by `VerseUnit.id`: `newSlide`, `joinPrevious` or `alone` (SPL-4).
3. **Builds the slides** and measures every box on each one.
4. **Flags problems.** A forced join that overflows is kept and flagged `overflow`; it never fails silently.

So the manual mode is only another source of overrides. The command-line tool accepts `--break 3,5` from Phase 1, so the path is tested long before the screen for it exists (PRV-3).

### Join if it fits (SPL-2)

A verse joins the current slide only if the slide's text, with the new verse added, still fits:

- in the verse box;
- in the reference box, when the reference text depends on the verses (OUT-8);
- in two-language mode, in every box of both languages.

Otherwise the verse starts a new slide. Verses are never cut, except by SPL-5.

### One-line verses (SPL-3)

A verse counts as one line if it measures as one line in every verse box. Runs of one-line verses join up to the fit limit; a longer verse always gets its own slide.

### A verse too long for an empty box (SPL-5)

The verse is split at the last word that still fits, and the rest continues on the next slide (and the next, if needed).

Only the first part shows the verse number; the parts are marked 1/2 and 2/2 and are flagged for the preview (PRV-2). In two-language mode, each language is split on its own, and both get the same number of parts.

### Fit check (SPL-6)

"Fits" means ProPresenter would show all of the text. The theme's boxes never shrink text (`Scaling: None`). So when the text is taller than the box, ProPresenter cuts off the overflow, hides it, and marks the box with a yellow warning rectangle. A slide fits when no box on it would overflow.

`Measurer.fits(string, box) -> {height, lines, fits}` is implemented with TextKit:

- the container width is the box width minus its margins, with `lineFragmentPadding = 0`;
- the text is the styled attributed string, set in the layout's font, size and paragraph style;
- verse numbers are measured at 0.74 × the font size with no baseline raise. That matched all 11 of ProPresenter's split points; full-size numbers wrap one line early, and the AppKit superscript as-is gets every full slide wrong ([tests](../research/2026-12-07-import-and-fit-tests.md)). 0.74 is the largest value that matches, so any error leans toward splitting early.

Results are cached by text and box. There is no height margin: the decisions are whole line counts (at 90 pt there are 31 pt of slack below and 76 pt above), so a margin in points couldn't fix a wrap error.

### Per-reference mode (SPL-7)

Each `Reference` can carry its own `SlidePlanInput`; if it has none, it uses the list's default.

## Decisions

| What | Why |
|---|---|
| Overrides keyed by verse, not by slide | They survive changes of mode, theme and translation |
| Verse numbers measured at 0.74 × size, no raise; no height margin | 0 mismatches over 11 ProPresenter splits; errors lean toward splitting early |
| A forced overflow is kept and flagged | You decide what to do; the app doesn't silently override your choice |

## Open questions

- **More reference points:** the 11 points are all Russian at 90 pt on the MacBook. The gate still needs 75 pt, English, and the Mac mini ([tests](../research/2026-12-07-import-and-fit-tests.md)).
