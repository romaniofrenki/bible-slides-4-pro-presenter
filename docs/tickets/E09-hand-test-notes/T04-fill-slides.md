---
status: done
depends_on: [E09-T03]
---

# E09-T04: The fill mode

Fill every slide: a verse that doesn't fit whole breaks at the last word that fits and continues on the next slide, in one language or two.

Covers: SPL-8

**Risky (the planner):** reviewed alone, not only in the epic gate; its plan is reviewed before it is built.

## Acceptance

- [x] `SplitMode.fillSlides` plans as the [planning](../../system/planning.md#fill-slides-fillslides) says: a unit that joins whole joins; one that doesn't has a head on the open slide up to the last word that fits and a rest planned as SPL-5 plans a unit on an empty slide; no head when fewer than 3 words fit (a head and a rest each hold at least 3 words in every language with a verse; the cut moves earlier when the rest would hold fewer, and a verse of fewer than 6 words in some language is never cut), or when the reference box in mode `slide` would stop fitting; the rest's last slide is open to the next unit. Both worked examples in planning are tests.
- [x] Two languages as [planning](../../system/planning.md#fill-slides-fillslides) says: the smallest share decides, every other language takes that share of its words rounded down, keeping 3 words in its head and in its rest; a language without the verse never decides and shows empty segments; a verse of fewer than 6 words in some language isn't cut. Tests cover each, both orders of which language decides, and a unit cut into a head and several parts.
- [x] The rules shared with SPL-5 hold: a word too wide stays whole and is flagged; numbers only where a verse begins; `split` on every verse box holding a part; labels and the reference in each reference mode name every unit a slide holds a part of; `last` on the last unit's last part. Property tests over made-up passages, in one and two languages: every unit's words appear once and in order across its slides; no slide overflows unless it holds a word too wide for the box or a forced join; every slide but a group's last is filled (the next word would not fit).
- [x] Breaks by hand as [planning](../../system/planning.md#fill-slides-fillslides) says: `newSlide`, `alone` and `joinPrevious` on a unit that would be filled, on the unit after a head, and on a unit too long for its own slide; `canJoin` off on a slide that begins with a rest; the dimmed pin (`changesNothing`) right in this mode. Tested.
- [x] The other modes plan exactly as before: every existing planner test passes unchanged, and SPL-5's cut on an empty slide is the same in this mode as in the others.
- [x] With the real measurer and the bundled translations, a passage in this mode fills its slides and none overflows, in the 90 pt box alone and in the two-language layout with the Synodal over the KJV (counts and locations only, no verse text).
- [x] The command-line tool's `--mode` takes `fill`, also as `--mode <entry>=fill`, with the error `--mode is join, verse or fill, not <value>`; the report names the mode by its sentence.
- [x] The app offers `Fill Slides` in the list's picker (Paste and inspector), the entry's picker, the row's context menu and the `Entry` menu, in the order `As Many as Fit`, `Fill Slides`, `One`; a row with its own fill mode says `slides filled, verses run on`; the large slide's note in this mode is `A verse is cut to fill the slides, not by hand`.
- [x] Join one-liners (SPL-3) removed, as the user answered on 2026-12-08: gone from the core, the command-line tool (`--mode lines` is refused like any unknown value), the pickers and the menus; a list mode stored as one-line verses opens as `As Many as Fit`.
- [x] The screenshots option writes `60-preview-fill` (one language) and `60b-preview-fill-two-languages` (a head and a rest in both languages), `-dark` too, and `61-breaks-fill-large` (a rest's slide large, with the note); `38-inspector-entry` and `38b-inspector-list-mode` show the new choice, and nothing clips at the inspector's 360 pt.
- [x] `Scripts/make-user-folders.sh` also writes `e09/`: a list over several filled slides, its `.pro` in one language and in two with `--mode fill`, `deck.txt`, `report.txt` and `CHECKLIST.md` with the import steps for the user. Nothing of it is committed.
- [x] The review of this ticket alone found nothing left to fix, and its findings are in the ticket's Notes; the UI review is the epic gate's.
- [x] `docs/system/planning.md`, `cli.md` and `app.md` describe the mode; the scope's `where` for SPL-8 points to them.

## Sub-tickets

- [x] The head and the rest in the planner, one language.
- [x] Two languages, and breaks by hand.
- [x] The real-fonts test and the property tests.
- [x] The command-line option and the app's choices.
- [x] The pictures, `e09/`, the review; the `system/` docs and the scope's `where` column.

## Notes
- **Reviews of this ticket alone (2026-12-08/09):** the core (planner and CLI) was reviewed alone: no defect; its weak property tests were tightened and shown to catch a fill→join mutation and a head one word short. The app part and the removal of SPL-3 were reviewed next: two stale doc lines, fixed. Decided during the build, to confirm with the user: a head and a rest keep at least 3 words in every language, and no head ends on a word that binds to the next.
- SPL-3 (join one-liners) was removed by the user on 2026-12-08, replaced by SPL-8; `scope.md` records it (`never`, with the note).
- **Gate UI review (2026-12-09):** `local/run/reviews/E09-gate-ui-1.md` read pictures 60, 60b, 61 and found fill parts ending on a preposition or conjunction ("во", "с"); fixed in PR #60 (no fill cut on a binding word). The folder `e09/` for the user's import test is built by `Scripts/make-user-folders.sh` (14 slides filled in one language and in two). Two boxes stay open: no review of this ticket alone was recorded, and the sub-ticket line waits on it. Open for later: the fill note on the large slide names no verse, the row's mode sentence reads `slides filled, verses run on`, and the last slide may hold a short tail.
