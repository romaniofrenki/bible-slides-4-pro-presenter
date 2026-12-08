---
status: done
---

# E09-T03: Issues are what's counted and visited

The toolbar's count, `Next Issue` and the Export sheet's `Before you save` cover the same issues: an entry that needs attention, a slide that overflows, a verse without a counterpart. It extends PRV-2 and IN-6, which E06-T05 and E06-T03 cover.

Covers: —

## Acceptance

- [x] An issue is as the [design](../../designs/hand-test-notes.md#issues-prv-2-in-6) says; the model has one list of them, and the count, `Next Issue`, `canGoToNextIssue` and `Before you save` all read it.
- [x] The count is the number of `Next Issue`'s stops, worded `1 issue`, `2 issues`, nothing at 0; it replaces `1 needs attention` everywhere it was used.
- [x] `Next Issue` stops at exactly the issues, in list order, round; never at a slide whose only marks are a tight fit or a part; a slide with an overflow and no counterpart is one stop. `canGoToNextIssue` is on exactly while there is one and no sheet is open. Tests cover each kind alone, the two that aren't issues, a slide with two issues, and a list with only tight or split slides (no count, no `Next Issue`).
- [x] The toolbar shows the warning mark, the count and `Next Issue` together while there is an issue, and none of them otherwise; `Next Issue`'s tooltip is the design's.
- [x] `Before you save` lists the translation items, then the entries, then the slides that overflow or have a verse without a counterpart, one item per slide, with the design's sentence; only the entries hold `Save`. Tested.
- [x] The marks are unchanged: a tight fit and a part still show under the thumbnail, under the large slide, in the group header and on the row.
- [x] The screenshots option's `15-review-states`, `09-preview-two-languages` and `10-preview-marks` show the new count (the overflow and the verse without a counterpart counted, the parts not), and `12b-export-items` the new list; light and dark where the walk has dark.
- [x] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes. (No review of this ticket alone; the epic gate's UI pass covers it.)
- [x] `docs/system/app.md` describes the issues, the count, `Next Issue` and `Before you save`; DESIGN.md's Words and Toolbar have `1 issue`, `2 issues`.

## Sub-tickets

- [x] The issues in the model: the count, `Next Issue`, `canGoToNextIssue`.
- [x] The toolbar and `Before you save`.
- [x] The pictures, the UI review; the `system/` doc and DESIGN.md.

## Notes

- `attentionCount` and `attentionText` are gone; `issues` and `issueText` replace them. Existing tests changed for it: `ReviewListTests` (two `attentionCount == 0` to `issues.isEmpty`; the marked-slides-alone test now expects `1 issue`), `AppModelTests` (`attentionCount` to `issues.count`), `ScreenTextTests` (the count's words `1 issue`, `2 issues`).
- **Gate UI review (2026-12-09):** the epic gate's UI pass (`local/run/reviews/E09-gate-ui-1.md`, 15/20, on 99 pictures of main 0f672e1) found 2 must-fix and 4 should-fix points; all of them were fixed in PR #60 (the fill cut on a binding word, the `Leave these entries out` tick, the row-title wrap, the toolbar's `Add Reference`, the fill note and mark naming the verses, the mode sentence `fill slides`). Left for later: the last-slide tail, the builder's and the row's different sentences, and `warning:` repeating the mark. The Export sheet's `Leave these entries out` tick now sits right under the entries it leaves out (PR #60).
