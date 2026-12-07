---
status: done
pr: 30
depends_on: [E05-T04, E05-T03]
---

# E05-T05: The reference box follows the text

Move each reference box up by the lines its verse box leaves empty.

Covers: OUT-18

## Acceptance

- [x] The planner sets the reference box's frame as [planning](../../system/planning.md#the-reference-box-follows-the-text-out-18) describes: up by the verse box's empty lines times the line height, from the slide's own fit, with the lines a box holds rounded down; a full box moves nothing; the box never moves below its place in the layout.
- [x] A verse box that isn't top-aligned, or that shrinks its text, or that is empty, leaves its reference box in place.
- [x] With two languages each reference box follows its own verse box.
- [x] The setting is on by default and can be turned off for a list; the command-line tool has the option.
- [x] The written file carries the moved frame in the reference element's bounds and still passes the validator; with the setting off, every frame is the layout's.
- [x] With the real measurer and the fixture theme's boxes (their numbers are in the [format note](../../research/2026-12-07-pro-file-format.md#text-boxes-in-basic-themetheme-212-16-theme-slides)): in `BibleVerses Regular` a three-line verse moves the reference up by three line heights (within half a point) and a six-line verse by none; in `BibleVerses Double Lang`, where a verse box holds five lines, a two-line text moves that language's reference up by three line heights and the other language's by its own count. No moved reference box overlaps its verse text's lines or leaves the canvas.
- [x] The script that builds the folders for the user also builds `local/out/for-user/phase-2/`: a sample list (with a Psalm whose numbers differ, a verse long enough to be split, and short verses whose reference moves up), `phase-2-ru-en.pro` over the church's real theme, the printed deck, and a checklist that names the split verse and every flagged slide ([E05-T06](T06-import-check.md)).
- [x] `docs/system/` describes the rule.

## Sub-tickets

- [x] The frame rule in the planner, and the setting.
- [x] The command-line option; the written file; the user folder for the two-language import check.
- [x] The `system/` doc and the scope's `where` column.

## Notes

- **The user's list** (`phase-2/list.txt`, typed in the Synodal's numbering): `Пс 22:1-6` (KJV Psalm 23:1-6), `Есф 8:9` (split into 3 parts in both languages), `Ин 11:35` and `1 Фес 5:16-18` (short: their reference boxes move up 356 and 178 pt), `Пс 50:1-2` with `--break 5=2` (verse 2 has no KJV counterpart: alone on its slide, its English boxes are empty and its English reference box stays in place). The script was run once into a scratch folder; the real `local/out/for-user/phase-2/` is rebuilt from `main` after the merge.
- **Measured with the fixture theme:** a line is 107.5 pt at 90 pt (`BibleVerses Regular`, 6 lines held) and 89.1 pt at 75 pt (`BibleVerses Double Lang`, 5 lines held).
- **The layout's own gap is negative:** even a full verse box's last line reaches 4.2 pt (Regular) and 8.4 pt (Double Lang) below the top of its reference box's frame. The reference text is centred vertically in that frame, and a moved box keeps the same gap, so the tests check "no closer than the layout's own gap" rather than "no overlap of frames".
- **The printed deck's mark** is the one measured distance in it, rounded to whole points; the literal deck tests with the fake measurer (1-pt lines in the fixture's real boxes) show their reference boxes lifted to the verse box's top.
- **The default is on,** so `phase-1/`, rebuilt from `main`, also has moved reference boxes; its checklist has a step for them.
- **Only a reference box under its verse box moves** (its top at or below the verse box's middle): one beside or above it stays where the layout has it.
- **Only ProPresenter can show** whether the moved box looks right on screen, in both languages and on the split verse's slides: [E05-T06](T06-import-check.md).
