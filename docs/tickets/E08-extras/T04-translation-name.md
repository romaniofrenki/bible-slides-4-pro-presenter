---
status: done
depends_on: [E07-T06, E08-T03]
---

# E08-T04: The translation name on the slide

Show the translation's abbreviation after the reference, as a list setting, and write the folder for the user's final check.

Covers: OUT-13

## Acceptance

- [x] `showTranslationName` is off by default. When it is on, each language's reference box text ends with ` (` and the translation's `shortName` and `)` in modes `slide`, `passage` and `last`, as the [design](../../designs/presentation-output.md#text-on-a-slide) says; mode `none` and a reference box with no text are unchanged; labels, group names and review rows are unchanged. Tests cover each mode, one language and two.
- [x] The longer reference is measured: a test where the name stops a join in mode `slide`, and one where the reference overflows and is flagged.
- [x] The inspector's `Translation name` switch sets it, is remembered as `showTranslationName`, replans, and is one undo step.
- [x] The command-line tool's `--translation-name` sets it, and `--print-deck` shows the reference with the name.
- [x] `Scripts/make-user-folders.sh` also writes `phase-4/`, built by the copied tool:
  - `list.txt`: Psalm 22 whole (its `^^` title becomes verse 0 in the RST), a passage over several slides, and a verse that has no KJV counterpart;
  - `phase-4-rst-kjv.pro`: the installed RST as language 1 (read through a copy), the bundled KJV as language 2, `--translation-name`;
  - `phase-4-kj21.pro`: the installed KJ21 alone, `--reference last --translation-name`;
  - `deck.txt` and `report.txt` for each;
  - `import/kjv-test.json`: the bundled KJV with the ID `kjv-test` and the name `KJV (test import)`;
  - `CHECKLIST.md`: E08-T05's steps as checkboxes.

  A Bible that isn't installed is skipped, with a line saying so. Nothing of it is committed.
- [x] The screenshots option writes the preview with the name on, in two languages.
- [x] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes. No review of this ticket alone; the E08 gate's UI pass covers it.
- [x] `docs/system/` describes the setting, the switch, the option and the folder.

## Sub-tickets

- [x] The setting in the job and the planner.
- [x] The switch and the command-line option.
- [x] The `phase-4/` folder.
- [x] The UI review; the `system/` docs and the scope's `where` column.

## Notes

- **The name's rule** (the design was silent): the short name is trimmed; an empty one adds nothing; one already in parentheses (`(Од.)`) is used as it is, not wrapped again. One with parentheses only inside (`A(B)`) is wrapped as ` (A(B))`. The rule is in [planning](../../system/planning.md#what-a-slide-holds). An imported translation can't reach the planner with an empty name (the import refuses an empty abbreviation), so the rule is a guard.
- **The switch** sits after `Reference` in the inspector's `Slides` section and is off while the reference is `None`, where it would do nothing; the walk's `58-preview-translation-name` shows the name in both languages, and `04-workspace-inspector` the switch.
- **`phase-4/`:** `Пс 50:1-2` is entry 3 with `--break 3=2`: with the installed RST a single `Пс 50:2` still has a KJV verse (its title, Psalm 51), so only the two verses on one slide leave the English side of verse 2 empty, as in `phase-2/`. The KJ21 alone has no verse for that entry, and an entry the tool can't read ends the run with 1, so `phase-4-kj21.pro` is made from `list-kj21.txt`, the first two entries, typed in the Synodal's numbering (`--typed-in russyn`). Psalm 22's title is verse 0 on the first slide, unnumbered, over its English title.
- **UI review:** none of this ticket alone; the E08 gate's UI pass covers it.
