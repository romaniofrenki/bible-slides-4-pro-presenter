# Slide splitting

Decides which verses go on which slide, using a check of whether text fits in the layout's box that matches ProPresenter's line wrapping. This is what the app adds over ProPresenter: ProPresenter either cuts verses mid-sentence or gives every verse its own slide ([current workflow](../research/2026-12-07-current-workflow.md)).

Covers: SPL-1, SPL-2, SPL-3, SPL-4, SPL-5, SPL-6, SPL-7.

## Design

### Model and interfaces

Two modules of `SlidesCore` do the work ([modules](app.md#modules)): the measurer says whether a text fits a box, and the planner decides which verses share a slide.

| Interface | What it does |
|---|---|
| `Measurer.measure(_ text: BoxText, in box: Box) throws` (protocol) | The `Fit` of that text in that box: its height, its line count, whether it fits, and whether the fit is tight. It throws when the box's font isn't installed. Adapters: `TextKitMeasurer`, and a fake for tests that counts characters per line |
| `SlidePlanner.plan(_ passage:, input:, boxes:, measurer:) throws` | The slides of one passage, as `DeckSlide`s: the text of every mapped box, the label, each box's `Fit`, and the slide's issues. It has no state and no side effects; it throws only what the measurer throws, or when the passage has a language that `boxes` has no slots for |

- **`boxes`** is the layout's box for each slot, from the resolved `SlotMapping`. The planner fills the verse slot and the reference slot of every language the passage has, so one language and two are the same code.
- **`SlidePlanInput`:** the splitting mode, the break overrides keyed by verse unit ID, the reference mode, and whether verse numbers are shown. It belongs to one entry of the list ([the job](presentation-output.md#the-job)), so two entries with the same reference never share overrides.
- **The planner's result is the deck's own slide type.** A `DeckSlide` carries what the writer needs (label, text per box) and what the preview and manual splitting need (a `Fit` per box, issues). There is no separate planned-slide type to translate from.
- **Which verses a slide holds** is read from its segments: every segment carries the ID of its verse unit, in every language (a language-2 segment carries the unit's ID, not its own verse's location), and the part it is when a verse is split (SPL-5). The slide stores no second list of units.
- **Where they sit:** the `Fit` on each `DeckBox`, the issues on the `DeckSlide`. Both have empty defaults, so the writer and the validator, which ignore them, are untouched.
- **Issues** are per slide and name the box: `overflow` (the text doesn't fit; ProPresenter would cut it off), `tight` (it fits only just), `noCounterpart` (a verse without a counterpart in the other language, SRC-9).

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

The verse is split at the last word that still fits, and the rest continues on the next slide (and the next, if needed).

Only the first part shows the verse number. Each part is a segment that says which part it is (2 of 3) and is flagged for the preview (PRV-2); the last part can share its slide with the next verse when that fits. Every part's slide is labeled with the verse (`Числа 7:13`), as ProPresenter labels a verse it cuts, and its reference text is the verse's. The breaks between the parts are the planner's: an override applies to a unit as a whole, so `joinPrevious` on the next unit joins the last part's slide, and `newSlide` or `alone` on a split verse apply to its first and last part. In two-language mode, each language is split on its own, and both get the same number of parts. ProPresenter sets no precedent here: in two-language mode it never splits a verse, it leaves both boxes overflowing ([round 2](../research/2026-12-07-fit-oracle-round-2.md#one-verse-too-long-for-the-two-language-layout)).

### Fit check (SPL-6)

"Fits" means ProPresenter would show all of the text. The theme's boxes never shrink text (`Scaling: None`). So when the text is taller than the box, ProPresenter cuts off the overflow, hides it, and marks the box with a yellow warning rectangle. A slide fits when no box on it would overflow.

`TextKitMeasurer` lays out the styler's drawn string ([output](presentation-output.md#model-and-interfaces)) with TextKit:

- the container width is the box width minus its margins, minus a 2 pt safety margin, with `lineFragmentPadding = 0`;
- the text is the box's `BoxText` as the styler draws it, in the box's font, size and paragraph style;
- a box that shrinks its text to fit always fits;
- verse numbers are measured at 0.58 × the font size with no baseline raise. Over ProPresenter's 19 split points (RU and EN, 90 pt), 0.55–0.60 matches all of them at the box width, and 0.53–0.58 with the 2 pt margin. 0.58 is the top edge of the second window: the most conservative value that still matches, since a higher value splits early (the safe side) and the unsafe edge is 0.05 below. Don't raise it as if it were mid-window; full-size numbers wrap one line early on 4, and the AppKit superscript as-is gets every one wrong ([round 1](../research/2026-12-07-import-and-fit-tests.md), [round 2](../research/2026-12-07-fit-oracle-round-2.md));
- a box is `tight` when it fits at the margin but not with 4 pt less width. The slide is then flagged for the preview (PRV-2), so you check it in ProPresenter.

The width margin moves errors toward splitting early: at exact box width, one point had less than 0.5 pt of headroom before the model would keep a word ProPresenter moved on.

The width margin and the tight margin are values of the measurer's model, so data from the Mac mini can change them without touching the planner. There is no height margin: the decisions are whole line counts (at 90 pt there are 31 pt of slack below and 76 pt above), so a margin in points couldn't fix a wrap error.

### Per-reference mode (SPL-7)

Each entry of the list can carry its own splitting mode; if it has none, it uses the list's default ([the job](presentation-output.md#the-job)).

## Decisions

| What | Why |
|---|---|
| Overrides keyed by verse, not by slide | They survive changes of mode, theme and translation |
| Verse numbers measured at 0.58 × size, no raise; width margin 2 pt; no height margin; `tight` flag | 0 mismatches over 19 ProPresenter splits. 0.58 is the top, safe edge of the 0.53–0.58 window at −2 pt (0.55–0.60 at the box width). S2's fallback, since the gate is not met ([round 2](../research/2026-12-07-fit-oracle-round-2.md#recommendation-the-fallback)) |
| A forced overflow is kept and flagged | You decide what to do; the app doesn't silently override your choice |
| The planner returns deck slides, not a type of its own | A planned slide and a deck slide would hold the same things; one type means the preview shows exactly what is written |
| The measurer takes a box's content and the box, not an attributed string | Only the styler knows how ProPresenter draws text; a caller can't hand the measurer a string styled another way |
| No cache of fit results yet | A passage needs tens of measurements of short strings; a cache is added when a profile asks for it |

## Open questions

- **Mac mini:** the 19 points are measured on the MacBook only. Rerun `oracle_compare.swift` on the Mac mini with the same files; if it disagrees on the unsafe side, fall back to full-size verse numbers ([round 2](../research/2026-12-07-fit-oracle-round-2.md#coverage-against-the-s2-gate)).
- **75 pt:** no split point can come from ProPresenter, which never splits a verse in `Double Lang`. 75 pt rests on the 90 pt points plus fit-side checks.
- **More points with 3-digit verse numbers** in both languages: the 0.55–0.60 window is fitted on the same 19 points and its edges come from them.
