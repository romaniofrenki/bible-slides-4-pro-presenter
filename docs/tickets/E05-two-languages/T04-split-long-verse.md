---
status: in-progress
depends_on: [E04-T02, E05-T01]
---

# E05-T04: A verse too long for the box

Split a verse that doesn't fit an empty box into parts, each on its own slide, with the same number of parts in every language.

Covers: SPL-5

## Acceptance

- [ ] A segment can say which part of its verse it is. A unit whose text doesn't fit an empty verse box, in any language, comes out as parts, each cut at the last word that fits, as the [design](../../designs/slide-splitting.md#a-verse-too-long-for-an-empty-box-spl-5) says. Every part but a single word too wide for the box fits.
- [ ] With two languages the unit has as many parts as the language that needs most; the other is cut into that many parts with the same number of words in each, give or take one, or keeps its own cuts with empty last parts when one of those parts wouldn't fit.
- [ ] A verse's number is shown where the verse begins and on no later part. Every part's slide carries the unit's label (its reference text, as for any slide), the reference text its reference mode asks for, and the issue `split`.
- [ ] Nothing joins a slide with a first or middle part; the last part's slide takes the next unit when the join rule allows. Overrides act on the unit as a whole, as the design says; `joinPrevious` on a split verse has no effect.
- [ ] No word of the verse is lost or repeated: the parts' words, in order, are the verse's words.
- [ ] With the real measurer, the longest verse of the bundled Synodal and of the KJV each split into parts that fit the two-language layout's boxes (checked by measuring; the test asserts counts, not text).
- [ ] `docs/system/` describes how a verse is split.

## Sub-tickets

- [ ] The part on a segment; cutting one language's text into parts that fit.
- [ ] The same number of parts in two languages.
- [ ] Parts among other verses: joins, overrides, labels, the `split` issue.
- [ ] The `system/` doc and the scope's `where` column.

## Notes
