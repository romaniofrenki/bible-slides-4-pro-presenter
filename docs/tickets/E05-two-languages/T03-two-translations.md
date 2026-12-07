---
status: todo
depends_on: [E05-T01, E05-T02, E04-T04]
---

# E05-T03: Two translations end to end

Choose a translation for each language, and get a two-language presentation from the same list.

Covers: SRC-1, OUT-4

## Acceptance

- [ ] The job builds with one or two verse sources, any of the bundled ones in either place, and with the translation the list is typed in chosen apart from them (default: language 1's). Swapping a translation is nothing but a different source (SRC-1).
- [ ] With two translations the job uses the two-language preset: each language's verse box and reference box of `BibleVerses Double Lang` (OUT-4). A slide is joined only while the boxes of both languages fit.
- [ ] `slides-cli make` takes the second translation and the typed-in translation as options, and its report and `--print-deck` show both languages.
- [ ] From a list typed in the Synodal's numbering, `Пс 22:1-6` gives a group named `Псалом 22:1-6` whose slides show Synodal Psalm 22 over KJV Psalm 23, each reference box with its own book name and numbers. A verse without a counterpart shows in the report as an issue on its slide.
- [ ] The format gate: the written two-language file decodes with `protoc --decode rv.data.Presentation` with 0 unknown fields, passes the validator, and its slides are copies of the `BibleVerses Double Lang` layout.
- [ ] The fit gate still holds: 0 mismatches against every oracle split point.
- [ ] The script that builds the folders for the user also builds `local/out/for-user/phase-2/`: a sample list, `phase-2-ru-en.pro` over the church's real theme, the printed deck and a checklist ([E05-T06](T06-import-check.md)).
- [ ] `docs/system/` describes choosing translations and the two-language path.

## Sub-tickets

- [ ] The job and the command-line options for two translations and the typed-in numbering.
- [ ] End-to-end tests on the bundled Synodal and KJV, and the format gate.
- [ ] The user folder for the two-language import check.
- [ ] The `system/` doc and the scope's `where` column.

## Notes
