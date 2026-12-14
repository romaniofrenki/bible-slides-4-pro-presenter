# Planning slides

How `SlidesCore` decides what goes on each slide: the measurer says whether a box's text fits its box the way ProPresenter wraps it (SPL-6), the planner decides which verses share a slide (SPL-1, SPL-2, SPL-8), cuts a verse too long for an empty box into parts (SPL-5), fills its boxes (OUT-7, OUT-8, OUT-9, OUT-10) and moves each reference box up under its verse text (OUT-18), and the [job](#the-job) holds the list and turns it into a deck, one group per entry (IN-7, OUT-3, OUT-5, OUT-6). The pieces still to build are in the [splitting](../designs/slide-splitting.md) and [output](../designs/presentation-output.md) designs.

## Fit and the measurer (`Sources/SlidesCore/Typesetting/`)

**`Fit`** is how one box's text sits in its box: `height` (points), `lines`, `fits` (ProPresenter would show all of it: the theme's boxes never shrink text, `Scaling: None`, so text taller than the box is cut off, hidden, and the box marked with a yellow warning rectangle) and `tight` (it fits only just, so the slide is worth a look in ProPresenter, PRV-2). A plain value, `Equatable` and `Sendable`.

**`Measurer`** is the seam: `measure(_ text: BoxText, in box: Box) throws(StylerError) -> Fit`. It takes a box's content and the box, never an attributed string, so only the [styler](model.md#box-text-and-the-styler-sourcesslidescoretypesetting) decides how the text is drawn. Two adapters:

| Adapter | Where | What it does |
|---|---|---|
| `TextKitMeasurer` | `SlidesCore` | Lays out the styler's drawn string with TextKit, by the model below. The app's measurer; its [layout](#the-layout-of-a-boxs-text) is what the preview draws |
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

### The layout of a box's text

`TextKitMeasurer.layout(_ text: BoxText, in box: Box) throws(StylerError) -> TextLayout` is that same layout, read out: `measure` returns the `Fit` of the very TextKit layout that `layout` reads (the `Measurer` seam keeps its one method). A `TextLayout` (`Sources/SlidesCore/Typesetting/TextLayout.swift`) is an immutable value: `fit`, `string` (the drawn string) and `lines`, one per line fragment (also TextKit's empty last line), each with its UTF-16 `range`, its `rect` and its `baseline` in the box (origin top left, y down). Lines below the box are there too, so an overflow can be shown. `segmentPlaces` says where each segment of the box's text is (PRV-3): one `SegmentPlace` per segment that draws something (an empty segment, a unit without a verse in the language, has none), in order, with its index in `BoxText.segments`, its UTF-16 `range` in the drawn string (its number, its text and the space after it; the ranges follow each other and cover the string), where it starts (the x of its first glyph, its number's when it has one, and its line's top) and its `line`. The styler marks each segment's runs in the drawn string with its index (`.segment`, like `.verseNumber` not a layout attribute), so a capitalization that changes the text's length (`ß` as `SS`) keeps the ranges right. The preview places the marks between verses by it and lays nothing out itself ([app](app.md#breaks-by-hand-prv-3)). The container sits at the box's left margin (for centered text `widthMargin` / 2 further in, for right-aligned all of it), and at the top margin, centered in or at the bottom of the room for a `middle` or `bottom` box, by the used height.

`draw(in:)` draws the laid-out glyphs, at their laid-out positions, into a context whose user space is the box's (y down; scale it to draw smaller): the preview never lays text out itself, so its lines break exactly where the fit check says. Verse numbers (the styler marks their runs) are drawn raised by TextKit's own raise of the written string's superscript in the box's style (42 pt at HelveticaNeue 90): only their y moves, no line or x position changes.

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
- **`input`:** a `SlidePlanInput`, one per entry of the list (the app sets and clears an entry's `overrides` by hand in the preview, [app](app.md#breaks-by-hand-prv-3); the command-line tool with `--break`, `--join` and `--alone`, [cli](cli.md#slides-cli-make)):

| Field | Values | Default |
|---|---|---|
| `mode` (`SplitMode`) | `onePerVerse` (SPL-1), `joinIfFits` (SPL-2), `fillSlides` (SPL-8, [below](#fill-slides-fillslides)). `sentence` names each in a few lowercase words, for the tool's report and the app: `one verse per slide`, `as many verses as fit`, `fill slides`. A list mode stored by an older version as `joinOneLiners` (SPL-3, removed by the user) is no case any more: the app reads it as `joinIfFits`, the tool refuses `--mode lines` | `joinIfFits` |
| `overrides` | per `VerseUnitID` a `BreakDecision`: `newSlide`, `joinPrevious` or `alone` (SPL-4) | none |
| `referenceMode` (`ReferenceMode`) | `slide`: the slide's own verses; `passage`: the whole passage on every slide (OUT-8); `last`: the whole passage on the passage's last slide only; `none`: no reference (OUT-9) ([what a slide holds](#what-a-slide-holds)) | `slide` |
| `showVerseNumbers` | OUT-10 | true |
| `showTranslationName` | each language's reference box text ends with its translation's short name in parentheses (OUT-13, [below](#what-a-slide-holds)) | false |
| `referenceFollowsText` | each reference box moves up under its verse text ([below](#the-reference-box-follows-the-text-out-18), OUT-18); off, every box keeps the layout's frame | true |

- **`measurer`:** any `Measurer`; the app's is `TextKitMeasurer`, tests use the fake.

### Which units share a slide

A slide is a run of consecutive verse units. The planner walks the units in order; the first starts a slide, and each next one either joins the current slide or starts a new one:

1. **A break is forced** when the unit's override is `newSlide` or `alone`, or the unit before it is `alone`. So `alone` wins over a `joinPrevious` on the unit after it.
2. **Else a join is forced** when its override is `joinPrevious`, whether it fits or not.
3. **Else the mode decides.** `onePerVerse` breaks. `joinIfFits` joins exactly when, on the slide with the unit added, every verse box fits, in each language, and, in reference mode `slide`, no reference box that fits without the unit stops fitting with it. Only in mode `slide` does the reference text depend on the slide's units; in `passage` and `last` it is the whole passage's or empty, and in `none` always empty, so in those modes a reference box never stops a join. `fillSlides` joins when `joinIfFits` would, and otherwise cuts the unit so that its first words fill this slide ([below](#fill-slides-fillslides)).

An override is keyed by verse unit ID; one for a unit the passage doesn't have (left over after an edit) is ignored, and one on the first unit changes nothing. An empty passage gives no slides.

Two cases follow. A verse too long for an empty box is cut into parts ([below](#a-verse-too-long-for-an-empty-box)); one that can't be cut, a single word too wide for the box, stays alone on its slide, flagged `overflow`: nothing joins a verse box that already overflows. A reference too long for its box even with one verse is flagged `overflow` too (in mode `last`, on the last slide only), but doesn't stop joins, since no slide could make it fit; the mode never turns into one verse per slide without saying so.

**Example.** One language, a verse box that holds 20 characters (the fake measurer, 2 lines of 10), Proverbs 9:1-4 with verses of 5, 5, 8 and 15 letters, numbers on (each verse counts its number's digit, and one space separates verses). Verses 1 and 2 take 6 + 1 + 6 = 13 and share slide 1; with verse 3 it would be 23, so verse 3 starts slide 2; with verse 4 it would be 9 + 1 + 16 = 26, so verse 4 starts slide 3. The slides are labeled `Пр 9:1-2`, `Пр 9:3` and `Пр 9:4`, and with no issues. A `joinPrevious` override on verse 4 puts it on slide 2 anyway, and slide 2 gets an `overflow` issue naming the verse box.

### Fill slides (`fillSlides`)

A fourth way to split, beside one verse per slide (SPL-1) and as many as fit (SPL-2): every slide is filled, and a verse that doesn't fit whole is broken at the last word that fits and continues on the next slide (SPL-8). The code is `SlidePlanner`'s `fill` with `VerseSplitter.fill` (the head) and the cut SPL-5 already has (the rest), in `Sources/SlidesCore/Planning/`.

| Mode | A verse that doesn't fit whole on the slide being filled |
|---|---|
| `joinIfFits` (SPL-2) | starts the next slide; the room left on this slide stays empty |
| Any mode, a verse too long for an empty box (SPL-5) | starts the next slide, and is cut there into parts, each on a slide of its own |
| `fillSlides` (SPL-8) | its first words fill this slide, up to the last word that fits; the rest continues on the next slide, and the next verse may join or fill that slide |

So in this mode a verse is broken even when it would fit an empty box, and only the last slide of a passage has room left on purpose. A verse that fits whole joins as in SPL-2. SPL-5 is the same rule on an empty slide: the rest is cut exactly as a verse too long for its own slide.

**One language.** When a unit doesn't join the open slide whole (and no override decided before the mode), it is cut there:

1. **The head** takes the unit's words in order while the slide's verse box, with the slide's earlier verses and the head as they will be written, fits; the unit's number is on the head. When fewer than 3 words fit there is no head: the unit starts the next slide, as in SPL-2. In reference mode `slide` the join rule for the reference box holds for the head too: when the reference box would stop fitting with the unit added, there is no head (in `passage` there is one).
2. **The rest** is the words after the head, at least 3 of them, without a number, planned as a unit that starts an empty slide: one slide when it fits, else cut into parts as SPL-5 cuts ([above](#a-verse-too-long-for-an-empty-box)). When the greedy head would leave fewer than 3, the head gives up words, down to 3, until the rest holds 3; when it can't, there is no head.
3. **The slide after:** the rest's last slide is open: the next unit joins it whole when it fits, or fills it by the same rule.

A word too wide for the box is never cut inside: it stays whole on a part of its own and is flagged `overflow`, as in SPL-5.

**No part ends on a word that binds to the next.** A head never ends on a short word that belongs with the word after it: a preposition, a conjunction or a particle ("И свет во" would leave "тьме светит" to start the next slide mid-phrase). Where the greedy head would, it gives up words one at a time until its last word doesn't bind, keeping the 3-word floor; when no head of 3 words or more is left, the unit isn't cut and starts the next slide whole. The same holds for the parts of a rest that is cut further: a part that a later part follows gives up its binding words at the end while it keeps 3 words; where it can't, that part keeps its greedy cut (the rest has to be cut somewhere). The words are a small table per translation language code, `VerseSplitter.bindingWords`:

| Code | Words |
|---|---|
| `ru` | в во без до из к ко на по о об обо от перед при про с со у через над под за и а но да или либо ни не же ли бы что чтобы как чрез дабы ибо пред предо если когда |
| `en` | a an the of to in on at by for from with and or but nor as that into unto upon if when so my thy his her our their your its |

A word binds when its language's list holds it, compared ignoring case and any punctuation before it (`«И` binds); a word with punctuation after it (`и,`, `of;`) doesn't. A language without a list (any code but `ru` and `en`) has no such rule. SPL-5's cut of a unit on an empty slide, in every mode, is unchanged.

**Two languages** follow SPL-5's rule: every slide holds the same units in both languages, a cut unit has as many parts in each, and the languages stay at the same point of the verse.

1. **The head:** in each language that has a verse for the unit, the words that fit greedily, as above. The language that can take the smallest share of its words (words that fit over the unit's words in that language) decides the share; each other language takes the same share of its own words, rounded down. So no language's head is longer than what fits there, and both show about the same part of the verse. Every language with a verse keeps at least 3 words in its head and in its rest, and no language's head ends on a word that binds to the next (in that language's list): the share goes down one word of the decider at a time until that holds in all of them, and when it can't, or the decider fits fewer than 3, there is no head in any language.
2. **The rest,** in each language the words after its head, is planned as SPL-5 plans a unit on an empty slide: one part when it fits in every language; else as many parts as the language that needs most, the others cut evenly by word count when each of those parts fits, else keeping their own cuts with empty parts at the end. Each cut, greedy or even, keeps clear of a binding word at a part's end as above.
3. **A language without a verse for the unit** has empty segments on its slides (`noCounterpart`) and never decides the share.

**The 3-word rule** was decided during the build, not by the user: the design first said one word. A head and a rest each hold at least 3 words in every language with a verse (`VerseSplitter.fewestWordsInAFillPart`). So a verse with fewer than 6 words in some language is never filled; it starts the next slide whole. SPL-5's cut on an empty slide has no minimum.

**The binding-word rule** was also decided during the build, to confirm with the user, with the words of its two lists: the E09 gate's UI review found heads ending on a preposition or a conjunction.

**Example, one language.** A verse box that holds 20 characters (the fake measurer, 2 lines of 10), numbers on, Proverbs 9:1-3 with verse 1 `a b c d e`, verse 2 `f g h i j k l m n`, verse 3 `o p q`. `joinIfFits` plans three slides: verse 1 (10), verse 2 (18), verse 3 (6). Fill slides: verse 2 doesn't join verse 1 whole (29), so its head is `f g h i` (`¹a b c d e ²f g h i`, 19; with `j`, 21); its rest `j k l m n` (9) opens slide 2, and verse 3 joins it (16). Two slides, labeled `Пр 9:1-2` and `Пр 9:2-3`.

**Example, two languages.** The same, with a second language of verse 1 `aa`, verse 2 `bb cc dd ee ff gg hh ii jj`, verse 3 `kk`, in a box of the same size. Language 1's head is 4 of verse 2's 9 words; language 2 could take 5 of 9, so language 1 decides, and language 2 takes 4: `¹aa ²bb cc dd ee` (16). Slide 2 holds `j k l m n ³o p q` over `ff gg hh ii jj ³kk`.

**What a slide holds.** As for SPL-5's parts: a part's segments carry the unit's ID and its `part` (the head is part 1 of N, the rest's parts 2 to N); a verse's number is on the part where it begins; `DeckSlide.unitIDs` lists a cut unit on each of its slides; each verse box holding a part has the issue `split` (not an issue in the app's count). A slide may end with a part (the head) as well as begin with one (the rest), two different units: `unitsInOrder` (the tests' order check) allows it.

**References and labels.** A slide's label and its reference in mode `slide` name every unit it holds a part of: the head's slide `Пр 9:1-2`, the rest's `Пр 9:2-3`. In mode `last` the last slide is the one with the passage's last unit's last part.

**Breaks by hand** act on whole units, before the mode:

- `newSlide` on a unit: it starts a new slide whole; the slide before isn't filled with its head.
- `alone` on a unit: it starts a new slide, nothing joins or fills its last slide, and the next unit starts a new slide. A unit too long for its own slide is still cut there (SPL-5).
- `joinPrevious` on a unit: it joins whole, whether it fits or not (flagged `overflow` when it doesn't), as in every mode. When the unit would be cut on a slide of its own, the override does nothing and the mode plans it: its head on the slide when one fits.
- The app tells an override that changes nothing by planning the entry again without it ([app](app.md#breaks-by-hand-prv-3)): `newSlide` on a unit the fill would have cut is not idle, on one that starts a slide anyway it is.

**A mode per entry.** An entry's own mode overrides the list's (SPL-7); a verse is never filled across entries: each entry's group starts a slide of its own.

**Cost.** A cut unit takes about one measurement per word per language (the head search, then the rest's cut), against about two per unit for `joinIfFits`: Psalm 118 in two languages with TextKit takes about 0.3 s against 0.1 s (a timing test bounds it). The other modes measure nothing extra (a counting measurer pins it).

### A verse too long for an empty box

A unit whose verse box overflows on a slide of its own, in any language, is cut into parts by `VerseSplitter` (`Sources/SlidesCore/Planning/VerseSplitter.swift`, internal to the planner), and each part gets a slide (SPL-5).

- **Where it is cut:** each language's verses of the unit are one run of words, cut at whitespace (a word keeps its punctuation). A part takes words while its verse box, measured as it will be written, fits, and always at least one: a single word too wide for the box stays whole on a part of its own, flagged `overflow`. A unit whose only overflowing text is one word has nothing to cut and is planned as before.
- **How many parts:** the unit gets as many parts as the language that needs most. A language that needs fewer is cut into that many parts by word count, the first `words mod parts` one word longer, when each of those fits; if one doesn't, it keeps its own cuts and its last parts are empty. A language without a verse in the unit gets only empty parts.
- **What a part is:** a `BoxText.Segment` per verse in the part, carrying the unit's ID and its `part` (`BoxText.Segment.Part`: `index` of `count`, from 1). A verse's number is on the part where the verse begins and on no later part, so a unit of several verses (a mapped numbering) can end one verse and begin the next on one part, which shows the next one's number there. An empty part is one empty segment with only the unit's ID, as for a unit without a counterpart: it draws nothing. The styler and the writer ignore `part`.
- **Its slides:** every part's slide is labeled with the unit's reference text and fills its reference boxes by the reference mode, like any slide of that one unit, and gets a `Fit` per box, the usual issues, and the issue `split` on each verse box that holds a part.
- **Next to other units:** a unit that is cut by SPL-5 never joins the slide before it (in `fillSlides` its head fills the open slide, [above](#fill-slides-fillslides)). Its first and middle parts' slides are finished: nothing joins them. The last part's slide is an ordinary slide: the next unit joins it by the rules above (`onePerVerse` never, `joinIfFits` when it fits, `fillSlides` when it fits or by filling it, `joinPrevious` on the next unit always).
- **Overrides** act on the unit as a whole: `joinPrevious` on a cut unit has no effect (it starts a slide of its own), `newSlide` on it changes nothing, and `alone` on it breaks after its last part. A forced join (`joinPrevious`) whose slide overflows is checked first: when the unit would be cut alone, it is cut instead of joined.
- **`DeckSlide.unitIDs`** of a part slide lists its unit once, so over a group's slides a cut unit repeats on its consecutive part slides.

**Example.** One language, a verse box that holds 10 characters (the fake measurer, 1 line of 10), Proverbs 9:1-2 with verse 1 `aaa bbb ccc ddd eee` and verse 2 `ff`. Verse 1 alone takes 20: it is cut. `¹aaa bbb` is 8 and with `ccc` 12, so part 1 is `aaa bbb` with the number; part 2 is `ccc ddd` (7; with `eee`, 11); part 3 is `eee`. Verse 2 joins part 3's slide (`eee ²ff`, 7). The slides are labeled `Пр 9:1`, `Пр 9:1` and `Пр 9:1-2`, each with `split` on the verse box. A second language with `ff gg hh ii` would fit verse 1 in 2 parts (`¹ff gg hh`, `ii`) and is cut into 3 by word count instead: `ff gg`, `hh`, `ii`.

### What a slide holds

For each language of the passage:

- **The verse box:** one `BoxText.Segment` per verse of each unit, in order: the verse's text as it is, its number when `showVerseNumbers` is on (a Psalm's title, verse 0, never has one), and the unit's ID. A unit with no verse in the language gets one empty segment that carries only its ID: it draws nothing (the styler adds no text and no space for it), and every verse box lists all of the slide's units in order. A language-2 segment carries its unit's ID too, not its own verse's location, so `DeckSlide.unitIDs` reads the slide's units from any verse box.
- **The reference box:** one plain segment, the passage's reference text in that language's book names and numbers, by the reference mode:
  - `slide`: the slide's units (`passage.referenceText(forUnits:translation:)`);
  - `passage`: the whole passage (`referenceText(translation:)`) on every slide;
  - `last`: the whole passage on the passage's last slide, and `BoxText.empty` on every other. The last slide is the one with the last unit; when that unit is cut, the one with its last part. It shows every language's whole reference, also one that has no verse on that slide;
  - `none`: `BoxText.empty` on every slide.

  No text, which also happens when the language has no verse on the slide (`slide`) or in the passage (`passage`, `last`), gives `BoxText.empty`. An empty reference box is still measured (empty text always fits and is never tight, so it is never flagged), and it never moves ([below](#the-reference-box-follows-the-text-out-18)).

- **The translation name (OUT-13):** with `showTranslationName` on, every non-empty reference text ends with ` (` and the language's `TranslationInfo.shortName` and `)`: `Иоанна 3:16 (Синод.)`, `John 3:16 (KJV)`, `От Иоанна 3:16 (RST)`. So it shows in the modes `slide`, `passage` and `last` (on its last slide), never in `none`, and a reference box with no text stays `BoxText.empty`: never a name alone. The name is trimmed; an empty one (an imported translation's file may give none) adds nothing; one that already has its parentheses (`(Од.)`: one balanced pair around the whole name) is not wrapped again; one with parentheses only inside (`A(B)`) or two pairs side by side (`(A) (B)`) is wrapped as it is. The longer text is what is measured and fitted like any reference: in mode `slide` it can stop a join, and one that no longer fits its box is flagged `overflow`. The label (OUT-7), the group name and the review rows are unchanged. Off (the default), every output is byte for byte what it was without the setting. The app's `Translation name` switch and the tool's `--translation-name` set it.

The **label** is the slide's own reference text in language 1, whatever the reference mode (OUT-7). A slide whose units have no verse in language 1 (a list typed in language 2's numbering can give one) takes the first language that has a verse on it.

### Fit and issues

Every box of every slide is measured, and its `Fit` stored on its `DeckBox`. The slide's `issues` name their box, in the slots' order (language 1 before 2, the verse box before the reference box), and within a box `overflow`, `tight`, `noCounterpart`, `split`:

| Issue | When |
|---|---|
| `overflow` | the box's text doesn't fit: ProPresenter would cut it off |
| `tight` | the box's fit is tight (`Fit.tight`), worth a look in ProPresenter (PRV-2) |
| `noCounterpart` | on a language's verse box, once per slide, when a unit of the slide has no verse in that language (SRC-9); the other language's verse still counts for the fit |
| `split` | on a language's verse box, once per slide, when it holds a part of a cut unit ([above](#a-verse-too-long-for-an-empty-box)); the preview marks it (PRV-2) |

### The reference box follows the text (OUT-18)

With `referenceFollowsText` on, the planner sets each language's reference box's `DeckBox.frame` ([model](model.md#deck-sourcesslidescoredeck)) after measuring the slide's boxes; the writer writes it into the copied element's bounds ([format](format.md#writing-a-presentation-propresentationfile)). No new measurement: every number comes from the verse box's `Fit` on that slide and from the two `Box`es.

- **How far:** up by the lines the verse box leaves empty. The line height is the fit's `height` over its `lines`; the lines the box holds are its height less its top and bottom margins, over the line height, rounded down (5.9 holds 5). The reference box moves up by `(held − lines) × line height`. So the gap between the verse's last line and the reference is the layout's own, the one a full box has, on every slide.
- **The axis:** ProPresenter's canvas has its origin at the top left, and y grows downwards (in `Basic theme` the reference box, at y 695.7, is below the verse box, at y 54.8). So up is a smaller y.
- **Only a box under its verse box moves:** its layout top must be at or below the verse box's middle (`reference.minY >= verse.midY`). A reference box beside its verse box, above it (like `BibleVerses ReferenceOnTop`) or in its upper half stays where it is.
- **Where it stops:** the box keeps its x, width and height. It never moves below its place in the layout, and never above the verse box's own top.
- **When nothing moves,** the frame stays nil (the layout's): the setting is off; the reference box is empty (modes `last` and `none`, [above](#what-a-slide-holds)); the verse box is empty (0 lines, a language with no verse on the slide); its text isn't top-aligned; it shrinks its text (`shrinksTextToFit`); or it is full or overflows (no empty line).
- **Fit is unchanged:** the reference box is measured in its own size, as before; moving it changes no fit and no issue.
- **Two languages:** each language's reference box moves by its own verse box's empty lines; the verse boxes stay where the layout puts them.
- **Split verses:** each part's slide has its own fit, so each part moves its reference by its own lines.

**In `Basic theme`,** at 90 pt in `BibleVerses Regular` a line is 107.5 pt and the verse box holds 6: a three-line verse moves the reference up 322.5 pt. At 75 pt in `BibleVerses Double Lang` a line is 89.1 pt and each verse box holds 5: two lines move that language's reference up 267.3 pt. Even a full box's last line reaches 4.2 pt (Regular) and 8.4 pt (Double Lang) below the top of its reference box's frame; the reference text is centred vertically in that frame, so it starts lower. A moved box keeps that same gap; whether it looks right on screen is the import check's ([E05-T06](../tickets/E05-two-languages/T06-import-check.md)).

## The job

`Job` (`Sources/SlidesCore/Planning/Job.swift`) is the list as the user works on it, and the one call that turns it into a deck. The command-line tool and the app both use it, so neither repeats the wiring of parser, passage builder, preset and planner. It is a plain value (`Equatable`, `Sendable`) and keeps no results: every build computes from scratch.

### List entries

A **`ListEntry`** is one entry of the list:

| Field | What it is | Default |
|---|---|---|
| `id` | A `UUID` that never changes. Moving, removing or correcting an entry (IN-6, IN-8) keeps it, and with it everything below | a new one |
| `text` | The entry as it would be typed on a line of its own | |
| `mode` | Its own `SplitMode` (SPL-7) | nil: the list's |
| `overrides` | Its breaks by hand, per `VerseUnitID` (SPL-4) | none |
| `color` | Its group's color (OUT-6) | nil: the palette's |

Everything that belongs to one entry hangs on its entry, never on its reference, so two entries with the same reference never share breaks or a color.

**`Job`** holds the presentation's `name`, the `entries` in order, and the list's settings: `mode` (default `joinIfFits`), `referenceMode` (default `slide`), `showVerseNumbers` (default on), `showTranslationName` (default off) and `referenceFollowsText` (default on, [OUT-18](#the-reference-box-follows-the-text-out-18)). `Job(name:list:names:)` parses pasted text and gives every entry of the list its own `ListEntry`, in order, with the parser's `standaloneText` as its text: an entry that took its book from the one before it on its line gets that book name in front (`Ин 3:16; 4:1` gives `Ин 3:16` and `Ин 4:1`), so each entry reads alone.

### `job.build(with:)`

`build(with: Job.Resources) throws -> Job.Output`. The resources are what the job needs from outside:

| Field | What it is | Default |
|---|---|---|
| `sources` | One or two `VerseSource`s, in language order | |
| `typedIn` | The source whose numbering the list is typed in | the first source (nil when there is none) |
| `theme` | The `Theme` to write into | |
| `presetForOneLanguage`, `presetForTwoLanguages` | The `SlotPreset`s | `.basicThemeSingle`, `.basicThemeDouble` |
| `measurer` | Any `Measurer` | |
| `palette` | The `Palette` | `.standard` |
| `names` | The `BookNames` each entry is read with | `.standard` |

The build:

1. **Picks the preset** by the number of sources: one uses the preset for one language (with `Basic theme`, the verse box and reference box of `BibleVerses Regular`, OUT-3), two the preset for two. It resolves the preset in the theme once and takes the layout's `Box` for each slot.
2. **Reads each entry alone** with `ReferenceParser`. Text that gives no entry is not read, as `.notAReference(.noNumbers, at: 0)`; text that gives more than one entry, or one that isn't a reference, is not read, with the first entry's outcome.
3. **Builds its passage** with `PassageBuilder` from the sources, in the typed-in numbering; sources in another numbering are lined up through the numbering mapping ([numbering](numbering.md)), so the bundled Synodal and KJV build together. Only a numbering without a table fails every entry, with `.noNumberingTable`.
4. **Plans it** with `SlidePlanner` over the slots' boxes, with the entry's own mode or else the list's, the entry's overrides and the list's reference mode, verse numbers, `showTranslationName` and `referenceFollowsText`.

**Two languages** (SRC-1, OUT-4) take nothing more than a second source: the preset for two languages (with `Basic theme`, each language's verse box and reference box of `BibleVerses Double Lang`), and the planner's join if it fits, which joins a verse only while the verse boxes of both languages fit. Any source can take either place, also the same one in both (two boxes with the same text), and the typed-in source need not be one of them. The label and the group name are in language 1; each reference box shows its own language's book name and numbers (`Псалом 22:1-2` over `Psalm 23:1-2`). A unit with no verse in one language leaves that language's boxes empty and flags `noCounterpart` ([issues](#fit-and-issues)).

`Output` holds the `deck` and `results`: for every entry's ID an `EntryResult`:

| Result | When |
|---|---|
| `.planned(Passage)` | The entry has a group in the deck, planned from this passage |
| `.notRead(ParsedEntry.Outcome)` | Its text is not one reference: the parser's outcome |
| `.failed(PassageError)` | A reference that gives no passage: an unknown chapter or verse, a book the translation lacks |

An entry that isn't planned is left out of the deck and never stops the others. What fails the whole build is a problem of the resources, not of an entry, and it throws a typed error: `Job.BuildError.noTranslation` when there is no source, `SlotPresetError` when the theme lacks the preset's layout or a box, `StylerError.fontNotFound` when a box's font isn't installed (thrown as soon as a planned entry is measured), and `SlidePlannerError` when the preset has no box for a language of the sources.

**Sentences.** Each of these errors is an `ExplainedError`: `sentence(themeFile:)` says it in one plain sentence, starting lowercase, naming the theme file where it is about the theme (`the theme file "Theme" can't be used: it has no layout named "BibleVerses Regular"`). `Explanation.sentence(of:themeFile:)` gives any error's: an explained one's own, else `something unexpected went wrong: <the system's description>`. An entry's reason is its outcome's `sentence(bookNamesFrom:)` (an ambiguous book's candidates by the given translation's names) or its `PassageError`'s `sentence` ([bible](bible.md)). The command-line tool prints these and the app shows them, capitalized; neither has words of its own for them. `Job.Resources.boxSlots` gives each box of the preset in use its slot (the app's preview names a marked box by it: `Language 2 verse box`), and `boxLanguages` each box's language when there are two sources, so a slide issue can say which (`SlideIssue.sentence(in:languages:)`, [model](model.md)).

### Text fetched per job (`job.withText`)

A `FetchingVerseSource` knows its books, names and verse counts but holds no text until asked ([translations](translations.md#verse-sources)). `withText(_ sources:typedIn:names:) async throws -> (sources:, typedIn:)` (`Sources/SlidesCore/Planning/JobText.swift`) gives back the same sources and typed-in source, each fetching one replaced by a source holding the text this job reads from it; `build` then runs over them unchanged.

1. **Records what the build will ask.** Each translation, matched by its ID, gets a stand-in that answers a placeholder for every verse its index has (each chapter's verse 0, and verse 1 up to the chapter's count, gaps included) and records each one asked. Every entry is read as `build` reads it (the parser and `PassageBuilder`, through the same `Job.read`, no measuring), so mapping into another numbering is included and the two can't drift apart. A verse outside the index is answered nil and not recorded.
2. **Fetches** every fetching source for what its stand-in recorded, all at once. A translation both shown and typed in is fetched once, for both places; a typed-in translation that isn't shown is fetched too, since the builder reads it. Sources that don't fetch come back as they were.
3. **Fails** with `TextFetchError` (`translationID`, `underlying`) for the first source, in order with the typed-in one last, whose fetch fails. Its sentence is the underlying error's. The other fetches are left to finish, not cancelled.

**Its callers** resolve their fallbacks first, then fetch, and fetch again after any substitution: the app's `Planner.plan` treats a `TextFetchError`'s translation as one that couldn't be loaded for that plan and runs `withText` again over the new set ([app](app.md#planning-and-the-newest-wins)).

`TransientError` marks a failure that may pass by itself (the network); its `isTransient` is true unless the type says otherwise per value, as `OnlineError` does for its lasting cases ([online sources](online-sources.md)). `Explanation.isTransient(_:)` is true for a `TransientError` whose `isTransient` is, and for a `TextFetchError` whose underlying error is one, so a caller can try again on its next plan without knowing what a network is.

### The deck it builds

The deck takes the job's name and has **one group per planned entry, in the list's order**, so a repeated reference gets a group of its own (IN-7). Each `DeckGroup` has:

- **`name`:** the passage's reference text in language 1 (`passage.referenceText(translation: 0)`, OUT-5), in the translation's own book name: `Ин 3:16` is named `Иоанна 3:16`.
- **`color`:** the entry's own color, or else the palette's next one (OUT-6). The palette counts only the planned entries without a color of their own, so an entry's own color doesn't use up a palette color, and neither does an entry that isn't planned. The colors cycle; an empty palette gives groups without color. A palette color follows the group's position: moving or removing an entry can change the palette color of the groups after it, never an entry's own color.
- **`layoutID`:** the resolved preset's layout.
- **`slides`:** the planner's.
- **`entryID`:** the entry's ID, so the preview knows which entry a click belongs to. The writer ignores it ([model](model.md#deck-sourcesslidescoredeck)).

### The copyright slide (`Job.Resources.attributionGroup()`)

`attributionGroup() throws -> DeckGroup?` (`Sources/SlidesCore/Planning/Attribution.swift`) gives the group of the translations' copyright notices, or nil when no source's `translation.attribution` is set. It is not part of `build`: it makes no entry, so the review, the preview's entries and the idle decisions don't change, and whoever writes the deck appends it.

- **`name`:** `©` and the short names of the sources that have a notice, in language order, joined by `, `: `© NIV, НРП`.
- **`color`:** `#808080`. **`entryID`:** nil. **`layoutID`:** the preset's layout, as for the entries.
- **`slides`:** planned by `SlidePlanner` from a `Passage` built for it: one unit whose verse in each language is that translation's notice, its line breaks turned into spaces (empty for a language without one, with no `noCounterpart` issue). Verse numbers off, reference mode `none` (every reference box is empty), mode `joinIfFits`; a notice longer than its verse box is cut into parts over more slides as a long verse is (SPL-5), so it never overflows but for a word too wide, which is flagged as on any slide. Each slide's label is `©`.
- **Throws** what `build` throws for the same resources: `SlotPresetError`, `StylerError`, `SlidePlannerError`.

### Setting a break by verse

Breaks are stored by `VerseUnitID`, which exists only once the passage is built. `passage.unitID(chapter:verse:)` gives the unit whose typed-in verse is at that chapter and verse (in the numbering the list is typed in, whether or not that translation is shown), or nil when the passage has no such unit. The chapter may be nil only when all of the units' typed-in verses are in one chapter; across chapters a nil chapter gives nil. So the command-line tool builds once, turns its `--break` verses into unit IDs, and builds again.

### The palette (`Sources/SlidesCore/Deck/Palette.swift`)

`Palette` is a list of `RGBAColor`s; `color(at:)` cycles through them and gives nil when there are none. **`Palette.standard`** is eight saturated colors in the register ProPresenter draws its group label bars in, in this order: red `#C62839`, blue `#2563D9`, green `#2E7D32`, purple `#7B3FC4`, orange `#B85000`, teal `#00796B`, magenta `#B0287A`, olive `#7D6F00`, all opaque. They are approximations of ProPresenter's defaults, not its own values, and the same in the app and in the written file; each takes white text at 4.5:1 or better (WCAG 2). The ninth group takes red again.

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
| A verse too long for an empty box is cut at the last word that fits, with as many parts in every language | Every slide of the verse has text in both languages where it can; ProPresenter sets no precedent, since in two-language mode it never cuts a verse and lets both boxes overflow ([round 2](../research/2026-12-07-fit-oracle-round-2.md#one-verse-too-long-for-the-two-language-layout)) |
| A cut verse never joins the slide before it, and only its last part takes the next unit | A part reads as the verse's continuation; a slide that mixes a verse's middle with another verse would read as one run of text |
| The reference box moves by whole empty lines | In the church's theme the two boxes overlap, so "text height plus the gap" would push the reference into the last line of a full slide; whole lines keep the layout's own distance |
| The reference box's move comes from the slide's own fit, in the planner | The planner already has both boxes and the measured text; no second measurement, and the preview and the writer get the same frame from the deck |
| The translation name is the short name in parentheses after the reference, in the reference box only | It names the translation without a box of its own, in any theme; labels and group names name the verses, which is what the operator looks for |
| The name is the existing `TranslationInfo.shortName`, trimmed, never wrapped twice, never alone | Every translation already carries one; a second field would say the same thing twice; an empty or already bracketed name from an imported file must not give `()` or `((Од.))` |
| Fill slides is SPL-5's cut, started on a slide that already holds verses | One cutting rule for the app: the same words per part, numbers, empty parts and marks; a fill on an empty slide is SPL-5 |
| Two languages: the head is the smallest share that fits, the same share in every language | Every slide holds the same units in both languages; each language at the same point of the verse, as SPL-5's even cut keeps them. Filling each language on its own would leave one language a verse ahead on the next slide |
| A head and a rest hold at least 3 words (decided during the build) | A one-word head on a slide's last line, or a two-word rest, reads worse than starting the verse on the next slide; one named constant |
| `joinPrevious` on a unit too long for its own slide hands it back to the mode | As built for SPL-5: a verse that can't fit a slide is never put whole on one by a forced join |
| SPL-3 (join only one-line verses) was removed by the user, 2026-12-08, replaced by SPL-8 | A stored list mode of the removed case reads as `joinIfFits` (no error, no saved list breaks); the tool refuses `--mode lines`, since a script that asked for it would otherwise plan something else without saying so |
| A forced overflow is kept and flagged | You decide what to do; the app doesn't silently override your choice |
| A slide's units are read from its segments | Every segment carries its unit's ID in every language, so a second list could only drift from them |
| Mode, breaks and color hang on the list entry's ID, not on its reference | Two entries with the same reference stay independent (IN-7), and an edited entry keeps what you set |
| Each entry's text is read alone, as its standalone text | An entry can be corrected, moved or removed on its own without changing how any other entry reads |
| The job keeps no results and no cache | One build after one change is fast enough; stored results could only go stale |
| An entry's problem goes in its result; a theme's problem throws | A bad entry is the list's business and the rest still builds; a missing layout, box or font breaks every group alike |
| A group's own color takes no palette slot | The other groups keep the colors they would have had |
| A palette of eight ProPresenter-like colors, approximations, the same in the app and the file | What the operator sees should match what ProPresenter shows after the import, and adjacent groups must be told apart at a glance; ProPresenter's groups file wasn't read and its settings are never copied into the repo. Each takes white label text at 4.5:1 or better; the user may supply exact values |

## The fit oracle (`FitOracle`)

`FitOracle` (`Sources/SlidesCore/Typesetting/FitOracle.swift`) is the one reader of ProPresenter's own slides, the oracle of the measurer and the writer. The fit-check command ([cli](cli.md#slides-cli-fit-check)) and the oracle tests all use it.

- **The files:** `*.slides.json`, made by `spikes/fit/oracle_extract.py` from the user's reference presentations, one JSON object per text box: group, group index (`gi`), slide (`cue`), label, box name, size (`w`, `h`), font size (`pt`), margins and RTF. They hold copyrighted text and live in the gitignored `local/oracle/`. Round 1's committed `spikes/fit/boxes.json` (Synodal only) has the same form without `gi`, `cue`, `pt` and margins; its font size is then the RTF's largest, its margins zero.
- **`OracleBox`:** one box: its location, size, margins, font size, alignment (`\qr` in the RTF), the RTF as stored, and `text`, the RTF cut into `BoxText` segments at the superscript runs (a number starts a segment; text before the first number is a segment without one; one trailing space comes off each segment that has a next, as the styler adds it back). `box` is the measuring `Box`: HelveticaNeue, tab interval 84, as every Bible box in the reference files.
- **`load(folder:)`, `load(file:)`, `boxes(in:file:)`:** the boxes in file order; a folder's `*.slides.json` files in name order.
- **`sequences(_:named:)`:** one sequence per box name in each group of each file, in slide order, for the names given (`verseBoxNames`: `bibleVerse`, `bibleVerse_main`, `bibleVerse_de`), without `ownGroups` (the two groups our own generator wrote into the first reference file) and without a sequence an earlier one already has (same group, box name and RTF: a later save repeats groups).
- **`splitPoints(in:measurer:)`:** for each slide whose next slide starts mid-verse, a `SplitPoint`: its location (file, group, box name, slide index), its `Fit`, the `Fit` with the next slide's first word added after one space, and the room (the box's height less its margins). Its `problem` is nil when the measurer agrees with ProPresenter, else `overflows` (the safe side), `fitsWithTheNextWord` (the unsafe side) or `noNextWord`. A split point holds no text.

## Tests

In `Tests/SlidesCoreTests/`:

- `FakeMeasurerTests`: empty text, lines by characters, numbers counted as characters, per-box limits.
- `TextKitMeasurerTests`, on made-up words in the fixture theme's two verse boxes (built in the test): 6 lines fit at 90 pt in `bibleVerse` and 7 don't, 5 fit at 75 pt in `bibleVerse_main` and 6 don't; TextKit's line heights; wrapping; numbers measured small (fewer lines than the written string); each margin side on its own, counted once; a trailing line break as an empty line; a shrinking box; empty text; a missing font; a word wider than the box; tight at the edge and not with room; a custom model.
- `TextLayoutTests` (`Text layout`), on made-up words: lines cover the string once, in order, one per counted line; `fit` equals `measure`; overflowing lines laid out below the box; empty text; the top, middle and bottom placement and right alignment; baselines; each segment's place (the places cover the string in order, each start on its line and inside its used width, a numbered segment starting at its number's first glyph, some mid-line and on several lines, with numbers off, centered and right-aligned, an empty segment without a place keeping the others' indices, a split part, all caps changing the length, empty text); numbers raised by the written superscript's raise, every glyph's x kept; the drawn pixels inside the lines' rects. `MeasurerPinTests` pins 150 `Fit`s (heights bit for bit) taken from the measurer before it moved onto the layout.
- `FitOracleTests` (`Fit oracle`), over made-up oracle files built in the test (RTF written by the styler): reading a box and cutting its RTF at the verse numbers, round 1's form without size or margins, sequences without our own groups and repeats, split points with each problem.
- `OracleFitTests` (`Oracle fit`), where the oracle folder is on the machine (`ORACLE_DIR` or the main checkout's `local/oracle`; it skips naming E04-T01 elsewhere). It reads ProPresenter's boxes with [`FitOracle`](#the-fit-oracle-fitoracle): the oracle files plus round 1's [boxes.json](../../spikes/fit/boxes.json), less our own generator's two groups and sequences repeated by a later save, and takes its split points (slide n must fit and slide n plus the next slide's first word must not); a split point with a problem fails the test; every other verse box must fit, apart from `Esther 8:9`, which ProPresenter lets overflow: its boxes must be there and must not fit. The one tight box must be `Psalms 119:100-120` slide 3. Without boxes.json (round 1's `Числа 7:12-14` point) the test asks for 18 points instead of 19. Today: 19 split points (90 pt: RU 11, EN 8), 157 boxes, 0 mismatches, 0 false overflows, 1 tight. Failures print files, groups, slides and box names, never words.
- `DeckSlideTests`: see [model](model.md#tests).
- `SlidePlannerTests`, with the fake measurer and passages built in the test from made-up texts (runs of one letter, never verse text): one per verse; join if it fits, greedy with exact runs; a one-word verse too long for an empty box alone and flagged, and the next verse not joining it; a reference box that overflows alone flagged without stopping joins; a reference box that would start to overflow stopping a join, in either language; reference mode `passage` ignoring it; every override, `alone` over `joinPrevious`, a stale override, an override on the first unit; segments with numbers and unit IDs, numbers off, a title without a number; reference texts per mode; the label in language 1; the label from language 2 when language 1 has no verse on the slide; every box's `Fit` and the issues in the slots' order (`tight` through a test measurer that flags it); two languages both counting for the fit; a unit without a counterpart as an empty segment; two neighbouring units that each exist in one language only, in passage order; no candidate slide built when an override or `onePerVerse` decides (a counting measurer); missing slots and a third translation as typed errors; an empty passage; planning twice. Every plan in the file is also checked to hold each unit of its passage once, in order.
- `FillModeTests`, with the fake measurer and made-up words (runs of one letter): the design's two worked examples exactly, against `joinIfFits`; a whole join; no head when fewer than 3 words fit (or the reference box in mode `slide` would stop fitting; the same passage in `passage` gets its head); a rest of 2 moving the cut earlier, in one language and two (by the same share); no cut when the rest needs a head under 3; a verse under 6 words in some language never cut; a slide that begins with a rest and ends with a head; a rest cut into SPL-5's parts (head + 2 parts), with a word too wide flagged; SPL-5 unchanged on an empty slide; numbers off; the reference modes and labels; `last` with a head of the last unit; two languages (the mirror case, a language without the verse never deciding, a rest cut evenly or keeping its own cuts); every override (`newSlide`, `alone`, `joinPrevious` on a unit that overflows whole and on one too long for its slide, an override after a head) and the idle check; the measurement count (a counting measurer: nothing extra in the other modes); and the timing of a long chapter in two languages with TextKit.
- `FillCutWordTests`, with the fake measurer and made-up words with a few listed ones: `binds` (case, punctuation before and after, a word not listed, a language without a list, every agreed word); a head giving up one binding word and two; no cut when that leaves a head under 3; a comma after the word keeps the head; `«И` still binds; a language without a list keeps the greedy head; a rest's part giving up its binding word, and keeping its greedy cut when that would leave it under 3; two languages, where English's `of` moves the cut in both by the same share; SPL-5 unchanged in every mode.
- `FillModePropertyTests`, over made-up passages (fixed seeds), one and two languages (Russian, English), with and without words of the binding lists (some with a comma), numbers on and off: every unit's words once and in order; numbers only where a verse begins; every head and rest at least 3 words; no head ending on a binding word (and enough cuts the rule moved to prove it); overflow only with one too-wide word alone; every slide but the last filled, a slide being excused only for a checked reason (`FillExpectations`: the next unit has fewer than 6 words or its first 3 don't fit after the slide's text, the slide already overflows, or the cut was moved earlier to keep the rest or to keep a head off a binding word); labels; `last`; `split` marks.
- `VerseSplitterTests` (`Verse splitter`), with the fake measurer and made-up words: a unit that fits, or is one word too wide, isn't cut; the cut at the last word that fits, with exact words per part; the number only where a verse begins, also for a unit of two verses; a word too wide alone on its part; two languages with as many parts, the shorter one cut evenly, or keeping its own cuts with an empty tail; a language without the verse as empty parts; numbers off; and, over made-up units, every language's parts holding the unit's words in order, every part of more than one word fitting.
- `SlidePlannerSplitTests`, with the fake measurer and made-up words: parts on their own slides with label, reference text and `split`; nothing joining a first or middle part or joined by part 1; the next verse joining the last part or not; every override on a cut unit and on the next one; one per verse; two languages cut together; a language without the verse; a word too wide on a part; `unitIDs` in passage order; a cut verse last; and, over made-up passages in both modes, no part slide overflowing unless its part is one word. Every plan in the file is checked to hold each unit in order, a repeat allowed only for a cut unit on consecutive slides that carry `split` and hold its parts (`unitsInOrder`, itself tested on hand-made slides in `UnitOrderTests`).
- `SlidePlannerRealTests` (`Slide planner, real fonts`), with `TextKitMeasurer`: a sample of bundled passages (JHN 1:1-14, ROM 8:28-39, MAT 5:1-16, PSA 102:1-22, 1CO 13:1-13, ISA 53:1-12) in `fillSlides`, in the 90 pt box with the Synodal and in the two-language boxes with the Synodal over the KJV: more than ten cuts, every head and rest 3 words or more in each language, nothing overflowing, every slide but the last filled (with the property test's excuses), the words kept (counts and locations only); over the same sample, no head ending on a word of its language's list (it prints each cut's words per part and its head's last word's class); and, as before, twelve made-up verses of about 80 characters in the fixture theme's 90 pt `bibleVerse` box (built in the test) fill each slide until the next verse wouldn't fit, at most 6 lines, never overflowing. Where the oracle folder is on the machine (it skips naming E04-T02 elsewhere), ProPresenter's `Break on New Verse`-off passages (single-language `bibleVerse` boxes at 90 pt, every slide labeled alike, split mid-verse) are rebuilt as whole verses, replanned with `joinIfFits` in a box of the same size, and checked: some slides hold more than one verse, none of those overflows, and no verse is lost or repeated. A cut verse counts once for the order check. Today: 4 sequences, 54 verses, 27 slides, 19 of them with more than one verse, 0 single-verse slides that overflow (the one verse that overflowed before SPL-5 is now cut into parts). The longest verse by characters of the bundled Synodal (`JOS 21:42`, 494) and of the KJV (`EST 8:9`, 528), each alone in a box of the two-language layout's verse box size (1862.4 × 457.56, HelveticaNeue 75) and then both in one unit, are cut into parts that fit, words kept: 3 parts each, and 3 slides with text in both languages together. It prints locations and counts only.

- `ReferenceFollowsTextTests`, with the fake measurer (1 unit a line, so the boxes' frames are in lines) and made-up words: three lines in a six-line box move the reference up by three, each count by the lines left empty; a full box and an overflowing one move nothing; the lines held rounded down (5.9 holds 5); margins taken from the box; the line height as the fit's height over its lines (a measurer with 2-unit lines); never above the verse box's top; a reference above its verse box, beside it or in its upper half staying, one at its middle moving; the setting off; with it on, only the reference frame differing from a plan with it off; an empty, middle- or bottom-aligned or shrinking verse box keeping its reference in place, alone and next to a language that moves; two languages each by its own count; each part of a split verse by its own lines.
- `ReferenceFollowsTextFileTests` (`Reference follows the text, real boxes`, in `Tests/ProPresenterFormatTests/`), with `TextKitMeasurer`, the fixture theme's boxes and verses of the bundled translations chosen by measuring (the first of its line count in book order, its count asserted first, so a font change fails there): in `BibleVerses Regular` a three-line Synodal verse moves the reference up by three line heights (107.5 pt, within half a point) and a six-line one by none; in `BibleVerses Double Lang` (89.1 pt, 5 lines held) a two-line Synodal verse and a four-line KJV verse move their references by three and one line heights; no moved box leaves the canvas or comes closer to its verse text than the layout's own gap; each reference box lies below its verse box's top. The written file carries the moved frames in the elements' bounds and passes the validator; with the setting off every bound is the layout's. It prints locations and numbers, never words.
- `ReferenceModeTests`, with the fake measurer and made-up words, modes `last` and `none`: `last` on the last slide only, on a cut last unit's last part only, and on the slide the next verse joins after a cut unit; with `alone` on the last verse, on its slide only, and with `joinPrevious` onto a cut last verse, on its last part's slide only; each language's own whole reference on the last slide, also in a language with no verse there (its box staying in place), and empty in a language with none in the passage; the last slide's reference following its text while the empty ones stay; a reference box that overflows stopping no join and flagged on the last slide only, the slides as in mode `passage`; a one-slide passage showing its reference; `none` emptying every reference box, flagging none, stopping no join and moving none; labels as in mode `slide`; an empty passage; the raw values `last` and `none`.
- `TranslationNameTests`, with the fake measurer and made-up words: the name in each reference mode, in one language and in two, `none` and an empty reference box unchanged, a language with no verse getting no name, the name stopping a join in mode `slide` (in either language), an overflow flagged in mode `passage`, a moved reference box moving as before, a cut verse (every part in `slide`, the last part in `last`), an empty, blank, bracketed or spaced short name, the label unchanged, and the setting off planning exactly what the default input plans.
- `ReferenceModeFileTests` (`Reference modes, written file`, in `Tests/ProPresenterFormatTests/`): two made-up translations in the two-language layout through the job with the fake measurer, one verse a slide, language 2 without the last verse. With `none` every written reference element is empty, with `last` only the last slide's, which holds each language's whole reference; the validator finds nothing, and the labels and group name are as in mode `slide`.
- `PaletteTests`: cycling, an empty palette, the standard palette's eight distinct opaque colors, their values in order, white text on each at 4.5:1 or better, cycling after the eighth.
- `PassageUnitIDTests`, on a made-up Matthew 5–6: a verse in one chapter with and without its chapter, a nil chapter across chapters, a verse the passage lacks.
- `JobTests`, with the fake measurer, made-up translations (`И c:v`, never verse text) and a theme built in the test with the `Basic theme` layout and box names: entries from pasted text with their standalone text and own IDs; the list's defaults; one group per planned entry in order, with its entry's ID; a repeated reference as two groups; breaks on one of two equal references; an entry's mode over the list's; the list's reference mode, verse numbers, translation name and `referenceFollowsText` reaching the planner; the group name in language 1; own color and palette cycling, with unplanned entries taking no color, and an empty palette; the resources' defaults; no source as `Job.BuildError.noTranslation`; unread entries (unknown book, empty text, two entries in one text, no numbers), failed passages and a numbering without a table reported and left out while the others build; removing and moving an entry; the single- and two-language presets; a list typed in language 2; a missing layout, box or font and a preset without language 2 as typed errors; building twice.
- `JobTests` also join across both boxes: a verse that fits in language 1 but not in language 2 starts a slide.
- `JobWithTextTests`, with an in-memory fetching source over made-up translations (one in `rsc`, one in `eng` whose Psalm 3:0 is the other's 3:1) that keeps only the verses asked: the verses asked for one verse, a range, a range to a chapter's end, a whole chapter, a range across chapters, a Psalm's title, a missing verse, verses outside the index, several entries in one fetch, a reference mapped into the other scheme, a typed-in translation that isn't shown, and one shown and typed in fetched once; fetched sources replacing theirs in both places, others coming back as they were, no typed-in and no sources; a failure naming its translation with the underlying sentence and transient, the first failing source in order named, and the other fetches not cancelled; and a job over a list of all these cases built over the result equal to one built over the whole translations, in one language and two, typed in either or in one not shown.
- `FetchingSourceTests`: `attribution` not written when nil and read back when set; `hasVerse`'s default; `isTransient` for a `TransientError`, one whose value says it isn't, another error and a `TextFetchError` either way; a failed fetch's sentence; no network API named in `Sources/SlidesCore`.
- `AttributionGroupTests`, with the fake measurer and made-up notices: nil without a notice (one language, two); one language's group (name, grey, no entry, the preset's layout, `©` label, no verse number, empty reference box, no issues); line breaks as spaces; two languages with the notice on either side and on both (names in language order, the other box empty); a notice longer than its box running over more slides in order, none overflowing, one language and two; the theme's errors thrown. `AttributionFileTests` (in `ListToFileTests.swift`): a deck with the group appended is written, validated, and decoded by `protoc` with 0 unknown fields.
- `ListToFileTests` (`List to file`, in `Tests/ProPresenterFormatTests/`): five pasted references (one repeated, one unknown book) through the job over the bundled Synodal, the fixture theme and `TextKitMeasurer`, then the writer: four groups in list order named in the Synodal's book names, with their entry IDs and palette colors (the repeated reference's two differ); in each group every unit once and in order across its slides, no overflow, and a first label in the group's book and chapter; no validator issues, and the written file's group names, cue counts and labels match the deck. It pins no slide counts, which depend on the Mac's fonts. No verse text. A second test plans two made-up translations in the two-language layout with the fake measurer, one verse cut into 3 parts with language 2's last part empty, and checks the written file: no validator issues, 3 cues, their labels.

`OracleFiles` (`TestSupport`) only finds the oracle folder and round 1's file; every oracle test reads them with `FitOracle`.
