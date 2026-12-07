---
status: todo
depends_on: [E03-T04, E04-T02, E05-T01]
---

# E05-T02: Numbering

Map a verse from one translation's numbering to another's, and line passages up through that mapping.

Covers: IN-9, SRC-9, SRC-10

## Acceptance

- [ ] The tables for the schemes `rsc` and `eng` are data files in the core's resources, built once from the checked versification data, with a notice next to them that carries its licence (CC BY-SA 4.0), its credit and the statement that the data was changed. How they were built, and from which commit, is in `docs/system/`.
- [ ] `VerseMapper(from:to:).map(_:)` gives the locations a verse has in the other numbering by the rule of the [design](../../designs/references-and-verses.md#numbering-src-9-src-10-in-9), in both directions: none, one or several; ranges of different lengths pair all with all; an edition's corrections apply on both ends; two equal numberings map every verse to itself; a numbering without a table is a typed error.
- [ ] Known pairs hold in both directions: Synodal Psalm 22:1–6 and KJV Psalm 23:1–6, and the titles of those Psalms; Synodal Psalm 50:2 and the KJV's title of Psalm 51, 50:3 and 51:1, while 50:1 has no KJV counterpart; Synodal Romans 14:24–26 and KJV Romans 16:25–27; a verse both number alike maps to itself. The editions' corrections hold: Synodal Proverbs 13:15 maps as the scheme's 13:14, Joshua 24:34 maps to nothing; the KJV's last verses of 3 John and Revelation 12 pair with the scheme's last two.
- [ ] The tables are corrected for 2 Corinthians 13, Acts 19 and 2 Corinthians 11, where the published data leaves the two bundled translations unpaired, and each correction is in the notice.
- [ ] The audit: every verse of the bundled Synodal is mapped to the KJV and back. Each verse with no counterpart, and each verse two verses map to, is in a committed list with its reason, and the test fails when the result and the list differ. The list is short enough to read (the research expects a handful beyond the Psalm titles and the Synodal's extra verses).
- [ ] `PassageBuilder` no longer refuses two translations with different numberings. The units follow the verses of the translation the list is typed in, one per typed-in verse; a unit knows that verse, and its ID is that verse's location. Each unit takes from every translation the verses its verse maps to that exist there and that no earlier unit has taken; a unit with no verse in any shown translation is not made. A typed-in translation that is not one of the shown translations works too, and `passage.unitID(chapter:verse:)` finds a unit by its typed-in verse (IN-9).
- [ ] A passage says whether its translations number its verses differently (SRC-9).
- [ ] A unit with no verse in one of the translations has that side empty, and the planner's `noCounterpart` issue marks its slide (SRC-9).
- [ ] The reference text of a run shows each translation's own numbers (`Псалом 22:1-2` and `Psalm 23:1-2` for the same units).
- [ ] Tests use in-memory translations with made-up texts for the rules, and the real tables for the known pairs.
- [ ] `docs/system/` describes the tables, the mapper and how a passage is lined up.

## Sub-tickets

- [ ] The table files, their notice and the script that built them.
- [ ] `VerseMapper`, with the edition corrections.
- [ ] The passage builder lined up through the mapper.
- [ ] The `system/` doc and the scope's `where` column.

## Notes
