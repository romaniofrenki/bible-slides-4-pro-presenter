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

Only the first part shows the verse number; the parts are marked 1/2 and 2/2 and are flagged for the preview (PRV-2). In two-language mode, each language is split on its own, and both get the same number of parts. ProPresenter sets no precedent here: in two-language mode it never splits a verse, it leaves both boxes overflowing ([round 2](../research/2026-12-07-fit-oracle-round-2.md#one-verse-too-long-for-the-two-language-layout)).

### Fit check (SPL-6)

"Fits" means ProPresenter would show all of the text. The theme's boxes never shrink text (`Scaling: None`). So when the text is taller than the box, ProPresenter cuts off the overflow, hides it, and marks the box with a yellow warning rectangle. A slide fits when no box on it would overflow.

`Measurer.fits(string, box) -> {height, lines, fits, tight}` is implemented with TextKit:

- the container width is the box width minus its margins, minus a 2 pt safety margin, with `lineFragmentPadding = 0`;
- the text is the styled attributed string, set in the layout's font, size and paragraph style;
- verse numbers are measured at 0.58 × the font size with no baseline raise. Over ProPresenter's 19 split points (RU and EN, 90 pt), 0.55–0.60 matches all of them at the box width, and 0.53–0.58 with the 2 pt margin. 0.58 is the top edge of the second window: the most conservative value that still matches, since a higher value splits early (the safe side) and the unsafe edge is 0.05 below. Don't raise it as if it were mid-window; full-size numbers wrap one line early on 4, and the AppKit superscript as-is gets every one wrong ([round 1](../research/2026-12-07-import-and-fit-tests.md), [round 2](../research/2026-12-07-fit-oracle-round-2.md));
- a box is `tight` when it fits at the margin but not with 4 pt less width. The slide is then flagged for the preview (PRV-2), so you check it in ProPresenter.

The width margin moves errors toward splitting early: at exact box width, one point had less than 0.5 pt of headroom before the model would keep a word ProPresenter moved on.

Results are cached by text and box. There is no height margin: the decisions are whole line counts (at 90 pt there are 31 pt of slack below and 76 pt above), so a margin in points couldn't fix a wrap error.

### Per-reference mode (SPL-7)

Each `Reference` can carry its own `SlidePlanInput`; if it has none, it uses the list's default.

## Decisions

| What | Why |
|---|---|
| Overrides keyed by verse, not by slide | They survive changes of mode, theme and translation |
| Verse numbers measured at 0.58 × size, no raise; width margin 2 pt; no height margin; `tight` flag | 0 mismatches over 19 ProPresenter splits. 0.58 is the top, safe edge of the 0.53–0.58 window at −2 pt (0.55–0.60 at the box width). S2's fallback, since the gate is not met ([round 2](../research/2026-12-07-fit-oracle-round-2.md#recommendation-the-fallback)) |
| A forced overflow is kept and flagged | You decide what to do; the app doesn't silently override your choice |

## Open questions

- **Mac mini:** the 19 points are measured on the MacBook only. Rerun `oracle_compare.swift` on the Mac mini with the same files; if it disagrees on the unsafe side, fall back to full-size verse numbers ([round 2](../research/2026-12-07-fit-oracle-round-2.md#coverage-against-the-s2-gate)).
- **75 pt:** no split point can come from ProPresenter, which never splits a verse in `Double Lang`. 75 pt rests on the 90 pt points plus fit-side checks.
- **More points with 3-digit verse numbers** in both languages: the 0.55–0.60 window is fitted on the same 19 points and its edges come from them.
