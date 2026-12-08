---
status: todo
depends_on: [E07-T06, E08-T01, E08-T02]
---

# E08-T03: The translation name on the slide

Show the translation's abbreviation after the reference, as a list setting, and write the folder for the user's final check.

Covers: OUT-13

## Acceptance

- [ ] `showTranslationName` is off by default. When it is on, each language's reference box text ends with ` (` and the translation's `shortName` and `)` in modes `slide`, `passage` and `last`, as the [design](../../designs/presentation-output.md#text-on-a-slide) says; mode `none` and a reference box with no text are unchanged; labels, group names and review rows are unchanged. Tests cover each mode, one language and two.
- [ ] The longer reference is measured: a test where the name stops a join in mode `slide`, and one where the reference overflows and is flagged.
- [ ] The inspector's `Translation name` switch sets it, is remembered as `showTranslationName`, replans, and is one undo step.
- [ ] The command-line tool's `--translation-name` sets it, and `--print-deck` shows the reference with the name.
- [ ] `Scripts/make-user-folders.sh` also writes `phase-4/`, built by the copied tool: `list.txt` (a Psalm with a title, a passage over several slides, a verse that has no KJV counterpart); `phase-4-rst-kjv.pro`, with the installed RST as language 1 (read through a copy), the bundled KJV as language 2 and `--translation-name`; `phase-4-kj21.pro`, with the installed KJ21 alone, `--reference last` and `--translation-name`; `deck.txt` and `report.txt` for each; `import/kjv-test.json` (the bundled KJV with the ID `kjv-test` and the name `KJV (test import)`); and `CHECKLIST.md` with E08-T04's steps as checkboxes. A Bible that isn't installed is skipped, with a line saying so. Nothing of it is committed.
- [ ] The screenshots option writes the preview with the name on, in two languages.
- [ ] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes.
- [ ] `docs/system/` describes the setting, the switch, the option and the folder.

## Sub-tickets

- [ ] The setting in the job and the planner.
- [ ] The switch and the command-line option.
- [ ] The `phase-4/` folder.
- [ ] The UI review; the `system/` docs and the scope's `where` column.

## Notes
