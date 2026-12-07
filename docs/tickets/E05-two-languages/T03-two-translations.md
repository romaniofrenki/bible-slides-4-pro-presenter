---
status: done
pr: 29
depends_on: [E05-T01, E05-T02, E04-T04]
---

# E05-T03: Two translations end to end

Choose a translation for each language, and get a two-language presentation from the same list.

Covers: SRC-1, OUT-4

## Acceptance

- [x] The job builds with one or two verse sources, any of the bundled ones in either place, and with the translation the list is typed in chosen apart from them (default: language 1's). Swapping a translation is nothing but a different source (SRC-1).
- [x] With two translations the job uses the two-language preset: each language's verse box and reference box of `BibleVerses Double Lang` (OUT-4). A slide is joined only while the boxes of both languages fit.
- [x] `slides-cli make` takes the second translation (`--translation2 <id>`) and the translation the list is typed in (`--typed-in <id>`), and its report and `--print-deck` show both languages, each box on its own line as before.
- [x] From a list typed in the Synodal's numbering, `Пс 22:1-6` gives a group named `Псалом 22:1-6` whose slides show Synodal Psalm 22 over KJV Psalm 23, each reference box with its own book name and numbers. A verse without a counterpart shows in the report as an issue on its slide, and an entry whose translations number its verses differently is marked in the report.
- [x] The format gate: the written two-language file decodes with `protoc --decode rv.data.Presentation` with 0 unknown fields, passes the validator, and its slides are copies of the `BibleVerses Double Lang` layout.
- [x] The fit gate still holds: 0 mismatches against every oracle split point.
- [x] `docs/system/` describes choosing translations and the two-language path.

## Sub-tickets

- [x] The job and the command-line options for two translations and the typed-in numbering.
- [x] End-to-end tests on the bundled Synodal and KJV, and the format gate.
- [x] The `system/` doc and the scope's `where` column.

## Notes

- **The same translation twice** (`--translation kjv --translation2 kjv`) works: the two-language layout with the same text in both boxes. Nothing in the core made it hard, so it isn't refused.
- **A translation option given twice** is an error (`--translation is given more than once`): with two languages, a second `--translation` is more likely meant for the other language than a change of mind.
- **An unknown ID** for `--translation2` or `--typed-in` names the option (`--typed-in: no bundled translation "x"; …`); `--translation`'s message is as it was, so one-language runs read exactly as before.
- **The report's wording:** an entry whose translations number it differently ends its line with `; numbering differs: Псалом 22:1-6 / Psalm 23:1-6`, each shown translation's own reference. Typed in a translation that isn't shown, only the shown one's reference follows (the entry's own text, before the arrow, is the typed-in one). With two languages a box is named with its language as well as the theme's name, in the report and the printed deck (`bibleVerse_de (language 2) no counterpart`): the theme's `_de` box holds English here. One language prints exactly as before.
- **The printed deck** keeps the layout's box order, which in `BibleVerses Double Lang` is language 1's boxes before language 2's.
- **Book names of the loaded translations** are added to the names the list is read with (`BookNames.adding(_ source:)`). Today both bundled translations' names are already in our own table, so only a made-up translation in `BookNamesTests` shows the addition.
- **The fit gate** ran here with the oracle files on this MacBook (0 mismatches); the Mac mini check (E01-T05) is unchanged by this ticket.
