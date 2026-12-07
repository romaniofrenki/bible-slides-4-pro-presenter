# Planning slides

How `SlidesCore` decides what goes on each slide: the measurer says whether a box's text fits its box the way ProPresenter wraps it (SPL-6), and the planner decides which verses share a slide (SPL-1, SPL-2) and fills its boxes (OUT-7, OUT-8, OUT-10). The modes and pieces still to build (SPL-3, SPL-5, SPL-7, OUT-9, OUT-18) are in the [splitting](../designs/slide-splitting.md) and [output](../designs/presentation-output.md) designs.

## Fit and the measurer (`Sources/SlidesCore/Typesetting/`)

**`Fit`** is how one box's text sits in its box: `height` (points), `lines`, `fits` (ProPresenter would show all of it: the theme's boxes never shrink text, `Scaling: None`, so text taller than the box is cut off, hidden, and the box marked with a yellow warning rectangle) and `tight` (it fits only just, so the slide is worth a look in ProPresenter, PRV-2). A plain value, `Equatable` and `Sendable`.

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

## The slide planner (`Sources/SlidesCore/Planning/`)

`SlidePlanner.plan(_ passage:, input:, boxes:, measurer:) throws -> [DeckSlide]` turns one passage into the deck's own slides (`DeckSlide`, [model](model.md#deck-sourcesslidescoredeck)): the text of every box, the label, a `Fit` per box and the slide's issues. It has no state and no side effects; the same arguments always give equal slides.

### Its input

- **`passage`:** a `Passage` ([bible](bible.md)). Its translations are the slide's languages, in order: translation 1 fills the language-1 slots, translation 2 the language-2 slots, so one language and two are the same code.
- **`boxes`:** the layout's `Box` for each `Slot`. Both the verse and the reference slot of every language the passage has must be there, or the planner throws `SlidePlannerError.noBox(slot)`; a passage with a third translation throws `.tooManyTranslations(count)`, since a slide has two languages. Slots of a language the passage lacks are ignored.
- **`input`:** a `SlidePlanInput`, one per entry of the list:

| Field | Values | Default |
|---|---|---|
| `mode` (`SplitMode`) | `onePerVerse` (SPL-1), `joinIfFits` (SPL-2) | `joinIfFits` |
| `overrides` | per `VerseUnitID` a `BreakDecision`: `newSlide`, `joinPrevious` or `alone` (SPL-4) | none |
| `referenceMode` (`ReferenceMode`) | `slide`: the slide's own verses; `passage`: the whole passage on every slide (OUT-8) | `slide` |
| `showVerseNumbers` | OUT-10 | true |

- **`measurer`:** any `Measurer`; the app's is `TextKitMeasurer`, tests use the fake.

### Which units share a slide

A slide is a run of consecutive verse units. The planner walks the units in order; the first starts a slide, and each next one either joins the current slide or starts a new one:

1. **A break is forced** when the unit's override is `newSlide` or `alone`, or the unit before it is `alone`. So `alone` wins over a `joinPrevious` on the unit after it.
2. **Else a join is forced** when its override is `joinPrevious`, whether it fits or not.
3. **Else the mode decides.** `onePerVerse` breaks. `joinIfFits` joins exactly when, on the slide with the unit added, every verse box fits, in each language, and no reference box that fits without the unit stops fitting with it. In reference mode `passage` a reference box's text is the same on every slide, so it never stops a join; the rule needs no case for it.

An override is keyed by verse unit ID; one for a unit the passage doesn't have (left over after an edit) is ignored, and one on the first unit changes nothing. An empty passage gives no slides.

Two cases follow. A verse too long for an empty box stays alone on its slide, flagged `overflow`: nothing joins a verse box that already overflows. A reference too long for its box even with one verse is flagged `overflow` too, but doesn't stop joins, since no slide could make it fit; the mode never turns into one verse per slide without saying so.

**Example.** One language, a verse box that holds 20 characters (the fake measurer, 2 lines of 10), Proverbs 9:1-4 with verses of 5, 5, 8 and 15 letters, numbers on (each verse counts its number's digit, and one space separates verses). Verses 1 and 2 take 6 + 1 + 6 = 13 and share slide 1; with verse 3 it would be 23, so verse 3 starts slide 2; with verse 4 it would be 9 + 1 + 16 = 26, so verse 4 starts slide 3. The slides are labeled `Пр 9:1-2`, `Пр 9:3` and `Пр 9:4`, and with no issues. A `joinPrevious` override on verse 4 puts it on slide 2 anyway, and slide 2 gets an `overflow` issue naming the verse box.

### What a slide holds

For each language of the passage:

- **The verse box:** one `BoxText.Segment` per verse of each unit, in order: the verse's text as it is, its number when `showVerseNumbers` is on (a Psalm's title, verse 0, never has one), and the unit's ID. A unit with no verse in the language gets one empty segment that carries only its ID: it draws nothing (the styler adds no text and no space for it), and every verse box lists all of the slide's units in order. A language-2 segment carries its unit's ID too, not its own verse's location, so `DeckSlide.unitIDs` reads the slide's units from any verse box.
- **The reference box:** one plain segment, the passage's reference text in that language's book names (`passage.referenceText(forUnits:translation:)` for the slide's units in mode `slide`, `referenceText(translation:)` in mode `passage`). No text, which happens when the language has no verse on the slide, gives `BoxText.empty`.

The **label** is the slide's own reference text in language 1, whatever the reference mode (OUT-7). A slide whose units have no verse in language 1 (a list typed in language 2's numbering can give one) takes the first language that has a verse on it.

### Fit and issues

Every box of every slide is measured, and its `Fit` stored on its `DeckBox`. The slide's `issues` name their box, in the slots' order (language 1 before 2, the verse box before the reference box), and within a box `overflow`, `tight`, `noCounterpart`:

| Issue | When |
|---|---|
| `overflow` | the box's text doesn't fit: ProPresenter would cut it off |
| `tight` | the box's fit is tight (`Fit.tight`), worth a look in ProPresenter (PRV-2) |
| `noCounterpart` | on a language's verse box, once per slide, when a unit of the slide has no verse in that language (SRC-9); the other language's verse still counts for the fit |

## Decisions

| What | Why |
|---|---|
| The measurer takes a box's content and the box, not an attributed string | Only the styler knows how ProPresenter draws text; a caller can't hand the measurer a string styled another way |
| Verse numbers at 0.58 ×, width margin 2 pt, no height margin, a `tight` flag | 0 mismatches over 19 ProPresenter splits; S2's fallback, since its gate (30+ points, 75 pt, the Mac mini) isn't met ([round 2](../research/2026-12-07-fit-oracle-round-2.md#recommendation-the-fallback)) |
| TextKit objects built per call | No shared state, so measuring is safe from any thread; a passage needs tens of short measurements. A cache comes when a profile asks for one |
| A container with no room is 1 pt, not 0 | TextKit lays out a zero-width container as one unwrapped line, which would call a box with no room "fits" |
| Default reference mode `slide` | A joined slide shows exactly the verses on it |
| The planner returns deck slides, not a type of its own | A planned slide and a deck slide would hold the same things; one type means the preview shows exactly what is written |
| Overrides keyed by verse unit, not by slide | They survive changes of mode, theme and translation |
| A forced overflow is kept and flagged | You decide what to do; the app doesn't silently override your choice |
| A slide's units are read from its segments | Every segment carries its unit's ID in every language, so a second list could only drift from them |

## Tests

In `Tests/SlidesCoreTests/`:

- `FakeMeasurerTests`: empty text, lines by characters, numbers counted as characters, per-box limits.
- `TextKitMeasurerTests`, on made-up words in the fixture theme's two verse boxes (built in the test): 6 lines fit at 90 pt in `bibleVerse` and 7 don't, 5 fit at 75 pt in `bibleVerse_main` and 6 don't; TextKit's line heights; wrapping; numbers measured small (fewer lines than the written string); each margin side on its own, counted once; a trailing line break as an empty line; a shrinking box; empty text; a missing font; a word wider than the box; tight at the edge and not with room; a custom model.
- `OracleFitTests` (`Oracle fit`), where the oracle folder is on the machine (`ORACLE_DIR` or the main checkout's `local/oracle`; it skips naming E04-T01 elsewhere). It reads ProPresenter's boxes with `OracleBoxes` (`TestSupport`, shared with the writer's `Oracle RTF` test): the oracle files plus round 1's [boxes.json](../../spikes/fit/boxes.json), less our own generator's two groups and sequences repeated by a later save. Where slide n+1 starts mid-verse, slide n must fit and slide n plus that slide's first word must not; a split point whose next slide has no first word fails the test; every other verse box must fit, apart from `Esther 8:9`, which ProPresenter lets overflow: its boxes must be there and must not fit. The one tight box must be `Psalms 119:100-120` slide 3. Without boxes.json (round 1's `Числа 7:12-14` point) the test asks for 18 points instead of 19. Today: 19 split points (90 pt: RU 11, EN 8), 157 boxes, 0 mismatches, 0 false overflows, 1 tight. Failures print files, groups, slides and box names, never words.
- `DeckSlideTests`: see [model](model.md#tests).
- `SlidePlannerTests`, with the fake measurer and passages built in the test from made-up texts (runs of one letter, never verse text): one per verse; join if it fits, greedy with exact runs; a verse too long for an empty box alone and flagged, and the next verse not joining it; a reference box that overflows alone flagged without stopping joins; a reference box that would start to overflow stopping a join, in either language; reference mode `passage` ignoring it; every override, `alone` over `joinPrevious`, a stale override, an override on the first unit; segments with numbers and unit IDs, numbers off, a title without a number; reference texts per mode; the label in language 1; the label from language 2 when language 1 has no verse on the slide; every box's `Fit` and the issues in the slots' order (`tight` through a test measurer that flags it); two languages both counting for the fit; a unit without a counterpart as an empty segment; two neighbouring units that each exist in one language only, in passage order; no candidate slide built when an override or `onePerVerse` decides (a counting measurer); missing slots and a third translation as typed errors; an empty passage; planning twice. Every plan in the file is also checked to hold each unit of its passage once, in order.
- `SlidePlannerRealTests` (`Slide planner, real fonts`), with `TextKitMeasurer`: twelve made-up verses of about 80 characters in the fixture theme's 90 pt `bibleVerse` box (built in the test) fill each slide until the next verse wouldn't fit, at most 6 lines, never overflowing. Where the oracle folder is on the machine (it skips naming E04-T02 elsewhere), ProPresenter's `Break on New Verse`-off passages (single-language `bibleVerse` boxes at 90 pt, every slide labeled alike, split mid-verse) are rebuilt as whole verses, replanned with `joinIfFits` in a box of the same size, and checked: some slides hold more than one verse, none of those overflows, and no verse is lost or repeated. Today: 4 sequences, 54 verses, 27 slides, 18 of them with more than one verse, 1 single-verse slide that overflows. It prints counts only.

`OracleBoxes` (`TestSupport`) gives both oracle tests the measuring `Box` of a ProPresenter box (`OracleBox.box`) and its boxes grouped into sequences per file, group and box name (`OracleBoxes.sequences(_:named:)`).
