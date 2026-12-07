---
status: done
pr: 28
depends_on: [E03-T04, E04-T02, E05-T01]
---

# E05-T02: Numbering

Map a verse from one translation's numbering to another's, and line passages up through that mapping.

Covers: IN-9, SRC-9, SRC-10

## Acceptance

- [x] The tables for the schemes `rsc` and `eng` are data files in the core's resources, built once from the checked versification data, with a notice next to them that carries its licence (CC BY-SA 4.0), its credit and the statement that the data was changed. How they were built, and from which commit, is in `docs/system/`.
- [x] `VerseMapper(from:to:).map(_:)` gives the locations a verse has in the other numbering by the rule of the [design](../../designs/references-and-verses.md#numbering-src-9-src-10-in-9), in both directions: none, one or several; ranges of different lengths pair all with all; an edition's corrections apply on both ends; two equal numberings map every verse to itself; a numbering without a table is a typed error.
- [x] Known pairs hold in both directions: Synodal Psalm 22:1–6 and KJV Psalm 23:1–6, and the titles of those Psalms; Synodal Psalm 50:1 and 50:2 (its title, in two verses) and the KJV's title of Psalm 51, 50:3 and 51:1; Synodal Romans 14:24–26 and KJV Romans 16:25–27; a verse both number alike maps to itself. The editions' corrections hold: Synodal Proverbs 13:15 maps as the scheme's 13:14, Joshua 24:34 maps to nothing; the KJV's last verse of 3 John pairs with the scheme's last two, and the KJV's Revelation 13:1 holds the scheme's 12:18 and 13:1.
- [x] The table files hold a list of targets per entry, also across a chapter end. They are corrected wherever the published data pairs the two bundled translations wrongly or leaves a verse unpaired that has a counterpart: 2 Corinthians 11 and 13, Acts 19, Isaiah 3, Leviticus 14, 1 Samuel 20, the titles of Psalms 86, 115 and 147, and whatever else the audit shows. Each correction is in the notice.
- [x] The audit: every verse of the bundled Synodal is mapped to the KJV and back. Each verse with no counterpart, and each verse two verses map to, is in a committed list with its reason, and the test fails when the result and the list differ. A wrong pair is corrected in the tables, never listed; only verses that truly have no counterpart stay (Psalm titles one translation lacks, the Synodal's extra verses): about fifty lines.
- [x] `PassageBuilder` no longer refuses two translations with different numberings. The units follow the verses of the translation the list is typed in, one per typed-in verse; a unit knows that verse, and its ID is that verse's location. Each unit takes from every translation the verses its verse maps to that exist there and that no earlier unit has taken; a unit with no verse in any shown translation is not made. A typed-in translation that is not one of the shown translations works too, and `passage.unitID(chapter:verse:)` finds a unit by its typed-in verse (IN-9).
- [x] A passage says whether its translations number its verses differently: some shown verse has another chapter or verse number than the typed-in verse it stands with (SRC-9).
- [x] The unit ID rule changes with this ticket, from the first shown verse to the typed-in verse: the passage carries the translation the list is typed in, `docs/system/bible.md` says so, and the planner's and passage's tests that build IDs are brought along. With one translation typed in and shown, every ID stays what it was.
- [x] A unit with no verse in one of the translations has that side empty, and the planner's `noCounterpart` issue marks its slide (SRC-9).
- [x] The reference text of a run shows each translation's own numbers (`Псалом 22:1-2` and `Psalm 23:1-2` for the same units).
- [x] Tests use in-memory translations with made-up texts for the rules, and the real tables for the known pairs.
- [x] `docs/system/` describes the tables, the mapper and how a passage is lined up.

## Sub-tickets

- [x] The table files, their notice and the script that built them.
- [x] `VerseMapper`, with the edition corrections.
- [x] The passage builder lined up through the mapper.
- [x] The `system/` doc and the scope's `where` column.

## Notes

- **Audit:** 51 lines. 35 verses without a counterpart: 28 Psalm titles only in the Synodal, the Synodal's extra verses (Joshua 24:34–36, Proverbs 4:28–29, 13:14) and the KJV's Song of Songs 1:1 (a title only in the KJV). 16 verses that two verses of the other map to: 7 KJV verses (1 Samuel 20:42, the titles of Psalms 51, 52, 54, 60 and 85, 3 John 14) and 9 Synodal verses (Leviticus 14:55, Psalms 12:6, 65:1, 86:2, 89:6, Isaiah 3:19, Acts 19:40, 2 Corinthians 11:32 and 13:12). Both directions agree over the whole Bible.
- **Corrections:** 23 (15 in `rsc`, 8 in `eng`), each in `Sources/SlidesCore/Resources/numbering/NOTICE.md` with its reason: the chapters the design named, plus the KJV's titles of Psalms 51, 52, 54, 60 and 66, the Synodal's title of Psalm 84, and Nehemiah 7 and Isaiah 63–64, where the two tables disagree about a chapter both translations number alike (both tables now leave those chapters as they are).
- **Psalm 50's title:** the published table left the Synodal's 50:1 without a KJV counterpart, but the KJV's title 51:0 holds the words of both 50:1 and 50:2, so `eng` now pairs it with both (likewise Psalms 51, 53 and 59). The known pair above was reworded from "50:1 has no KJV counterpart" to match.
- **Revelation 12:18:** the bundled Synodal has no 12:18 (its 13:1 holds that text), so in a passage the KJV's 13:1 lines up with the Synodal's 13:1 only; the mapper itself gives 12:18 and 13:1.
- **Changed tests:** `differentNumberingIsRefusedForNow` became `differentNumberingsAreMappedNotRefused` (the refusal is gone); the swapped-order and not-shown cases of `PassageBuilderTests` now expect the typed-in translation's ID; `JobTests` expects `noNumberingTable` for a scheme without a table; `DeckPrinterTests` has the sentences of the two new errors. With one translation typed in and shown, every other existing test is unchanged.
- **Untested here:** nothing needs ProPresenter; the slides of a two-numbering list are checked by the user in E05-T06.
