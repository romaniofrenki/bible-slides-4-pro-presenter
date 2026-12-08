---
status: todo
depends_on: [E09-T03]
---

# E09-T04: The fill mode

Fill every slide: a verse that doesn't fit whole breaks at the last word that fits and continues on the next slide, in one language or two.

Covers: SPL-8

**Risky (the planner):** reviewed alone, not only in the epic gate; its plan is reviewed before it is built.

## Acceptance

- [x] `SplitMode.fillSlides` plans as the [design](../../designs/hand-test-notes.md#fill-slides-spl-8) says: a unit that joins whole joins; one that doesn't has a head on the open slide up to the last word that fits and a rest planned as SPL-5 plans a unit on an empty slide; no head when fewer than 3 words fit (a head and a rest each hold at least 3 words in every language with a verse; the cut moves earlier when the rest would hold fewer, and a verse of fewer than 6 words in some language is never cut), or when the reference box in mode `slide` would stop fitting; the rest's last slide is open to the next unit. Both worked examples of the design are tests.
- [x] Two languages as the design says: the smallest share decides, every other language takes that share of its words rounded down, keeping 3 words in its head and in its rest; a language without the verse never decides and shows empty segments; a verse of fewer than 6 words in some language isn't cut. Tests cover each, both orders of which language decides, and a unit cut into a head and several parts.
- [ ] The rules shared with SPL-5 hold: a word too wide stays whole and is flagged; numbers only where a verse begins; `split` on every verse box holding a part; labels and the reference in each reference mode name every unit a slide holds a part of; `last` on the last unit's last part. Property tests over made-up passages, in one and two languages: every unit's words appear once and in order across its slides; no slide overflows unless it holds a word too wide for the box or a forced join; every slide but a group's last is filled (the next word would not fit).
- [ ] Breaks by hand as the design says: `newSlide`, `alone` and `joinPrevious` on a unit that would be filled, on the unit after a head, and on a unit too long for its own slide; `canJoin` off on a slide that begins with a rest; the dimmed pin (`changesNothing`) right in this mode. Tested.
- [ ] The other modes plan exactly as before: every existing planner test passes unchanged, and SPL-5's cut on an empty slide is the same in this mode as in the others.
- [ ] With the real measurer and the bundled translations, a passage in this mode fills its slides and none overflows, in the 90 pt box alone and in the two-language layout with the Synodal over the KJV (counts and locations only, no verse text).
- [ ] The command-line tool's `--mode` takes `fill`, also as `--mode <entry>=fill`, with the design's error; the report names the mode by its sentence.
- [ ] The app offers `Fill Slides` in the list's picker (Paste and inspector), the entry's picker, the row's context menu and the `Entry` menu, in the design's order; a row with its own fill mode says `slides filled, verses run on`; the large slide's note in this mode is the design's.
- [ ] Join one-liners as the user answers the design's open question 1: kept as the fourth choice, or removed as the design says (the picker, the menus, `--mode lines`, a stored list mode falling back to `As Many as Fit`). Until the user answers, it stays.
- [ ] The screenshots option writes `60-preview-fill` (one language) and `60b-preview-fill-two-languages` (a head and a rest in both languages), `-dark` too, and `61-breaks-fill-large` (a rest's slide large, with the note); `38-inspector-entry` and `38b-inspector-list-mode` show the new choice, and nothing clips at the inspector's 360 pt.
- [ ] `Scripts/make-user-folders.sh` also writes `e09/`: a list over several filled slides, its `.pro` in one language and in two with `--mode fill`, `deck.txt`, `report.txt` and `CHECKLIST.md` with the import steps for the user. Nothing of it is committed.
- [ ] The review of this ticket alone found nothing left to fix, and its findings are in the ticket's Notes; the UI review is the epic gate's.
- [ ] `docs/system/planning.md`, `cli.md` and `app.md` describe the mode; the scope's `where` for SPL-8 points to them.

## Sub-tickets

- [ ] The head and the rest in the planner, one language.
- [ ] Two languages, and breaks by hand.
- [ ] The real-fonts test and the property tests.
- [ ] The command-line option and the app's choices.
- [ ] The pictures, `e09/`, the review; the `system/` docs and the scope's `where` column.

## Notes
