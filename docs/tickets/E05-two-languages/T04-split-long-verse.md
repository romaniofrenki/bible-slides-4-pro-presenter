---
status: done
pr: 27
depends_on: [E04-T02, E05-T01]
---

# E05-T04: A verse too long for the box

Split a verse that doesn't fit an empty box into parts, each on its own slide, with the same number of parts in every language.

Covers: SPL-5

## Acceptance

- [x] A segment can say which part of its verse it is. A unit whose text doesn't fit an empty verse box, in any language, comes out as parts, each cut at the last word that fits, as the design said (now [planning](../../system/planning.md#a-verse-too-long-for-an-empty-box)). Every part but a single word too wide for the box fits.
- [x] With two languages the unit has as many parts as the language that needs most; the other is cut into that many parts with the same number of words in each, give or take one, or keeps its own cuts with empty last parts when one of those parts wouldn't fit.
- [x] A verse's number is shown where the verse begins and on no later part. Every part's slide carries the unit's label (its reference text, as for any slide), the reference text its reference mode asks for, and the issue `split`.
- [x] Nothing joins a slide with a first or middle part; the last part's slide takes the next unit when the join rule allows. Overrides act on the unit as a whole, as the design says; `joinPrevious` on a split verse has no effect.
- [x] No word of the verse is lost or repeated: the parts' words, in order, are the verse's words.
- [x] With the real measurer, the longest verse of the bundled Synodal and of the KJV each split into parts that fit the two-language layout's boxes (checked by measuring; the test asserts counts, not text).
- [x] `docs/system/` describes how a verse is split.

## Sub-tickets

- [x] The part on a segment; cutting one language's text into parts that fit.
- [x] The same number of parts in two languages.
- [x] Parts among other verses: joins, overrides, labels, the `split` issue.
- [x] The `system/` doc and the scope's `where` column.

## Notes

- **Built:** `BoxText.Segment.part` (`index` of `count`), the issue `split`, `VerseSplitter` (internal to the planner) and the planner's walk over part slides. The CLI's report and printed deck call the issue `split`.
- **A unit that can't be cut:** one whose only overflowing text is a single word gets no parts (there is nothing to cut) and is planned as before: alone, flagged `overflow`. So the existing planner test "a verse too long stays alone and flagged `overflow`" still passes unchanged: its verse is one 25-letter word. Its comment now says so; the split cases are in `SlidePlannerSplitTests`.
- **Existing tests changed:** two `make` tests of the CLI (`printDeckShowsIssuesAndWithoutNumbers`, `reportListsEntriesAndFlaggedSlides`), whose overflowing verse is now split (their expected output gains the part slides and `split`); the replanned-oracle test, whose order check now lets a cut verse repeat on its consecutive part slides.
- **Real fonts:** the longest verse by characters of the bundled Synodal is `JOS 21:42` (494 characters), of the KJV `EST 8:9` (528); each alone in a 1862.4 × 457.56 HelveticaNeue 75 box gives 3 parts that fit, and both in one unit give 3 slides with text in both languages, every part fitting. The replanned oracle: 27 slides, 19 with more than one verse, 0 single-verse slides overflowing (1 before).
- **Whitespace inside a verse:** a cut verse's words are joined by single plain spaces, so a line break or a no-break space inside a verse would be evened out and could become a cut point. The bundled translations have none; readers of other sources (SRC-4, SRC-5) must keep that in mind.
- **Untested here:** how ProPresenter shows the part slides on import (the user runs import tests); the preview's mark for `split` (PRV-2) is not built yet.
