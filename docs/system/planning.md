# Planning slides

How `SlidesCore` decides what fits on a slide. Built so far: the measurer, which says whether a box's text fits its box the way ProPresenter wraps it (SPL-6). The planner that uses it is still a [design](../designs/slide-splitting.md).

## Fit and the measurer (`Sources/SlidesCore/Typesetting/`)

**`Fit`** is how one box's text sits in its box: `height` (points), `lines`, `fits` (ProPresenter would show all of it) and `tight` (it fits only just, so the slide is worth a look in ProPresenter, PRV-2). A plain value, `Equatable` and `Sendable`.

**`Measurer`** is the seam: `measure(_ text: BoxText, in box: Box) throws(StylerError) -> Fit`. It takes a box's content and the box, never an attributed string, so only the [styler](model.md#box-text-and-the-styler-sourcesslidescoretypesetting) decides how the text is drawn. Two adapters:

| Adapter | Where | What it does |
|---|---|---|
| `TextKitMeasurer` | `SlidesCore` | Lays out the styler's drawn string with TextKit, by the model below. The app's measurer |
| `FakeMeasurer` | `TestSupport` | No fonts, for tests of what uses a measurer. A segment's length is its text's characters plus its number's digits; segments are joined by one space; lines are the length over `charactersPerLine`, rounded up; the height is the line count; it fits at `linesPerBox` lines or fewer; never tight. `perBoxName` gives some boxes other limits; a limit below 1 counts as 1 |

## The TextKit model

`TextKitMeasurer` lays out `Styler.drawnString(for:style:)` with TextKit 1, a new `NSTextStorage`, `NSLayoutManager` and `NSTextContainer` for every call:

- **Width:** the container is the box's width less its left and right margins, less `model.widthMargin` (**2 pt**), with `lineFragmentPadding` 0 and no height limit. A container with no room left is set to 1 pt (one letter a line): TextKit reads a zero width as no wrapping at all. A word wider than the container is broken between letters, as TextKit does.
- **Height and lines:** the height is the layout's used rect; the lines are its line fragments. At 90 pt HelveticaNeue a line is 107.5 pt, at 75 pt 89.1 pt. A text ending in a line break has an empty last line, which counts in both the height and the lines (TextKit's extra line fragment, 0.48 pt taller than a set line at 90 pt).
- **Fits:** the height is at most the box's height less its top and bottom margins. There is no height margin: the decisions are whole line counts, so a margin in points couldn't fix a wrap error. A box that shrinks its text (`shrinksTextToFit`) always fits and is never tight.
- **Tight:** it fits, but laid out again with `model.tightMargin` (**4 pt**) less width it wouldn't.
- **Verse numbers** are measured as the styler draws them: 0.58 × the font size, no baseline raise.
- **Empty text** is 0 lines, 0 pt, fits, not tight. **A font that isn't installed** throws the styler's `StylerError.fontNotFound`, even for empty text: no fallback font, no fit.

Both margins are values of `TextKitMeasurer.Model`, so data from another Mac can change them without touching what uses the measurer.

### Why these numbers

All come from ProPresenter's own splits ([round 2](../research/2026-12-07-fit-oracle-round-2.md)):

| Value | Why |
|---|---|
| Numbers at 0.58 × | 0.53–0.58 matches all 19 split points at width − 2 pt (0.55–0.60 at the box width). 0.58 is the top, safe edge: higher splits early, and the unsafe edge is 0.05 below. Don't move it to "mid-window" |
| Width margin 2 pt | At the exact box width one point had less than 0.5 pt of headroom before the model would keep a word ProPresenter moved on. The margin moves errors to the side of splitting early |
| Tight margin 4 pt | A fit that rests on the last 4 pt is worth checking by eye. Over ProPresenter's boxes this fires once (`Psalms 119:100-120` slide 3, 12 digits of verse numbers) |
| No height margin | Every height error seen came from the as-is superscript model; with line counts deciding, the slack is 31 / 76 pt at 90 pt and 12 / 77 pt at 75 pt |

## Decisions

| What | Why |
|---|---|
| The measurer takes a box's content and the box, not an attributed string | Only the styler knows how ProPresenter draws text; a caller can't hand the measurer a string styled another way |
| Verse numbers at 0.58 ×, width margin 2 pt, no height margin, a `tight` flag | 0 mismatches over 19 ProPresenter splits; S2's fallback, since its gate (30+ points, 75 pt, the Mac mini) isn't met ([round 2](../research/2026-12-07-fit-oracle-round-2.md#recommendation-the-fallback)) |
| TextKit objects built per call | No shared state, so measuring is safe from any thread; a passage needs tens of short measurements. A cache comes when a profile asks for one |
| A container with no room is 1 pt, not 0 | TextKit lays out a zero-width container as one unwrapped line, which would call a box with no room "fits" |

## Tests

In `Tests/SlidesCoreTests/`:

- `FakeMeasurerTests`: empty text, lines by characters, numbers counted as characters, per-box limits.
- `TextKitMeasurerTests`, on made-up words in the fixture theme's two verse boxes (built in the test): 6 lines fit at 90 pt in `bibleVerse` and 7 don't, 5 fit at 75 pt in `bibleVerse_main` and 6 don't; TextKit's line heights; wrapping; numbers measured small (fewer lines than the written string); each margin side on its own, counted once; a trailing line break as an empty line; a shrinking box; empty text; a missing font; a word wider than the box; tight at the edge and not with room; a custom model.
- `OracleFitTests` (`Oracle fit`), where the oracle folder is on the machine (`ORACLE_DIR` or the main checkout's `local/oracle`; it skips naming E04-T01 elsewhere). It reads ProPresenter's boxes with `OracleBoxes` (`TestSupport`, shared with the writer's `Oracle RTF` test): the oracle files plus round 1's [boxes.json](../../spikes/fit/boxes.json), less our own generator's two groups and sequences repeated by a later save. Where slide n+1 starts mid-verse, slide n must fit and slide n plus that slide's first word must not; a split point whose next slide has no first word fails the test; every other verse box must fit, apart from `Esther 8:9`, which ProPresenter lets overflow: its boxes must be there and must not fit. The one tight box must be `Psalms 119:100-120` slide 3. Without boxes.json (round 1's `Числа 7:12-14` point) the test asks for 18 points instead of 19. Today: 19 split points (90 pt: RU 11, EN 8), 157 boxes, 0 mismatches, 0 false overflows, 1 tight. Failures print files, groups, slides and box names, never words.
