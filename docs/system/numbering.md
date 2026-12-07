# Numbering

How a verse in one translation's numbering is found in another's (SRC-10), and how a passage's translations are lined up through it (IN-9, SRC-9). Translations number verses differently: Synodal Psalm 22 is KJV Psalm 23, and the Synodal keeps some Psalm titles as verse 1 where the KJV has them as verse 0. Everything here is in `Sources/SlidesCore/Bible/` and its resources, and is plain values. How a passage uses it is in [bible](bible.md#passagebuilder); each translation's `Numbering` (its scheme and its edition's corrections) is in [translations](translations.md#verse-sources). The command-line tool chooses the list's numbering (`--typed-in`) and marks an entry whose translations number it differently in its report ([cli](cli.md#slides-cli-make)); the app's choice and warnings are still to come: [references design](../designs/references-and-verses.md#numbering-src-9-src-10-in-9).

## The tables

One file per scheme in `Sources/SlidesCore/Resources/numbering/`: `rsc.json` (the Synodal's scheme) and `eng.json` (the KJV's), with their notice `NOTICE.md` next to them. A table lists pairs from the scheme's verses to the verses of the common numbering the tables share; a verse it doesn't list has the same number there.

- **Shape:** `{"scheme": "rsc", "pairs": [{"from": "PSA 22:0-6", "to": ["PSA 23:0-6"]}, …]}`, one pair per line, in canon order of `from` (pairs with the same start keep the source's order), UTF-8, a newline at the end. `from` is one reference: `BOOK C:V` or `BOOK C:V-V` within one chapter, with a USFM code of the 66 books. `to` is a list of such references: several targets, also in another chapter (`["1SA 20:42", "1SA 21:1"]`); an empty list means no counterpart. A range never crosses a chapter's end: that would need the chapter's length, and lengths never come from a table. Verse 0 is a Psalm's title. The files hold verse locations only: no text and no verse counts.
- **`NumberingTable`** is a file in memory (`scheme`, `pairs` of `from` and `to`). `NumberingTable.bundled(_ scheme:)` gives the bundled table, or nil for a scheme without one; both files are read once, on first use.
- **Origin:** the Copenhagen Alliance's versification mappings, [nida-institute/versification](https://github.com/nida-institute/versification), commit `519af776ab65d89a51e37f750779250f940459ef`, files `versification-mappings/standard-mappings/rsc.json` and `eng.json`. The data is CC BY-SA 4.0, credit "Copenhagen Alliance Versification Working Group, nida-institute/versification". The files were safety-checked before use. Being CC BY-SA, the tables are separate data files with their own notice, apart from the app's code.
- **How they were built:** by `python3 -I spikes/numbering/build_numbering_tables.py <standard-mappings folder> Sources/SlidesCore/Resources/numbering` (standard library only; reruns give identical bytes). It converts the published `mappedVerses` one for one into pairs, drops the pairs of books outside the 66 (121 of `eng`'s 265, none of `rsc`'s 231), leaves `maxVerses` out, applies its `CORRECTIONS` list, sorts, and writes both tables and `NOTICE.md`. It prints how many pairs it read, dropped and corrected.
- **Corrections:** the tables are ours to correct. A correction goes into the script's `CORRECTIONS` (the scheme, the published pair it replaces or none, the pairs that take its place, and why), and the files are rebuilt, so the notice always lists every correction with the pair before, the pairs after and the reason. Each was decided by reading the chapter in both bundled translations. There are 23: 15 in `rsc` and 8 in `eng`; `rsc` now has 229 pairs, `eng` 143. They fall into four kinds:
  - **one verse holds two:** the table paired it with one of them only, or with none (Leviticus 14:55, Isaiah 3:19, Acts 19:40, 2 Corinthians 11:32 and 13:12–13 in the Synodal; 1 Samuel 20:42 and the titles of Psalms 51, 52, 54 and 60 in the KJV). The long verse now names both;
  - **a title one off:** the table paired a Psalm title with the wrong verse or with none (the Synodal's Psalms 84, 86, 115 and 147, the KJV's Psalm 66);
  - **two tables that disagree:** where the Synodal and the KJV number a chapter alike but the two tables place a verse differently in the common numbering (Nehemiah 7:68, Isaiah 64:1), both tables now leave the chapter as it is;
  - the details of each are in `NOTICE.md`.

## VerseMapper

`VerseMapper(from: Numbering, to: Numbering)` maps a verse from one translation's numbering to another's with the bundled tables; `VerseMapper(from:to:tables:)` takes the tables to use (tests, later sources). `map(_ location)` gives the verse's locations in the other numbering, sorted, each once: none, one or several. It never asks whether a verse exists: the caller drops the targets its translation lacks.

- Equal numberings map every verse to itself, without a table. Equal schemes with different corrections need no table either: only the corrections apply.
- **Errors** (`NumberingError`), at `init`: `.noTable(scheme:)` when the schemes differ and one has no table; `.badEntry(text)` when a table's pair or an edition's correction can't be read (a range across a chapter end, an unknown book, a backwards range).
- **The path:** the first edition's corrections *out* (edition → scheme), its scheme's table *out* (scheme → common), the other scheme's table *back* (common → scheme), the other edition's corrections *back* (scheme → edition). Each step fans out over all results. `init` reads every pair once into dictionaries; `map` is two to four lookups per verse. Building a Synodal-to-KJV mapper takes about 3 ms in a release build (11 ms in debug), so `init(from:to:)` keeps every mapper it builds with the bundled tables for the life of the process, by pair of numberings, and reuses it; it is safe from several threads at once, and an error is never kept. `init(from:to:tables:)` always builds.

**The rule, one for all four steps.** A list of pairs between a listed side and a plain side gives two functions:

- *out* (listed → plain): a listed verse goes to every verse it is listed for (all its pairs, in order; a pair with no target gives none); any other verse keeps its number.
- *back* (plain → listed): a verse goes to every listed verse that is listed for it, and also keeps its number unless that number is itself a listed verse (which then stands for something else).
- A from-range and a single target range of the same length pair verse by verse; anything else (ranges of different lengths, several targets) pairs every verse of one with all of the other. Pairs that overlap add up (`PSA 9:22` → `PSA 10:0` and `PSA 9:22-39` → `PSA 10:1-18`: the Synodal's 9:22 is the common 10:0 and 10:1).

So the two directions always agree: a verse maps to another exactly when that one maps back to it.

**Worked examples** (the bundled Synodal and KJV, dropping verses the target lacks):

| Synodal | KJV | Why |
|---|---|---|
| Psalm 22:0–6 | Psalm 23:0–6 | `rsc` lists `PSA 22:0-6` → `PSA 23:0-6`; `eng` doesn't list Psalm 23 |
| Psalm 50:1 and 50:2 | Psalm 51:0 | The KJV's title holds the Synodal's two title verses (our `eng` correction) |
| Psalm 50:3 | Psalm 51:1 | Common 51:3 both ways |
| Romans 14:24–26 | Romans 16:25–27 | `rsc` lists the doxology; the bundled Synodal's Romans 16 ends at 24 |
| John 3:16 | John 3:16 | Listed by neither |
| Proverbs 13:15 | Proverbs 13:14 | The Synodal's edition correction `PRO 13:15-26` → `PRO 13:14-25` |
| Proverbs 13:14, Joshua 24:34–36 | none | The Synodal's corrections pair them with nothing |
| 3 John 14 and 15 | 3 John 14 | The KJV's correction `3JN 1:14` → `3JN 1:14-15` |
| Revelation 12:17 | Revelation 12:17 | |
| Revelation 13:1 | Revelation 13:1 | The KJV's correction `REV 13:1` → `REV 12:18,REV 13:1` maps it to the Synodal's 12:18 and 13:1; the bundled Synodal has no 12:18, so only 13:1 stays |
| Psalm 89:6 | Psalm 90:5 and 90:6 | `rsc` pairs the Synodal's 89:6 with both |

**Edition corrections** are pairs of the same kind between an edition and its scheme, in the translation's data file ([translations](translations.md#verse-sources)): `from` the edition's verses, `to` the scheme's as one string, or `null` for no counterpart. Targets in several places are a comma list of full references, each within one chapter: `REV 12:18,REV 13:1`, never `REV 12:18-13:1`.

## The audit

`NumberingAuditTests` maps every verse of the bundled Synodal to the KJV and every KJV verse to the Synodal, dropping targets the other lacks. It collects every verse with no counterpart and every verse that two or more verses of the other map to, and fails unless the result equals the committed list in `Tests/SlidesCoreTests/NumberingAuditList.swift` exactly (each line: the direction, the location, the kind, the reason; no text). It also checks that both directions agree over the whole Bible.

A wrong pair is corrected in the tables, never listed; only verses that truly have no counterpart, or that truly share one, stay. The list has 51 lines:

- **35 verses without a counterpart:** 28 Psalm titles only in the Synodal (several of them words the KJV has at the start of its verse 1), the Synodal's extra verses (Joshua 24:34–36, Proverbs 4:28–29, Proverbs 13:14), and the KJV's Song of Songs 1:1, a title only in the KJV;
- **16 verses that two verses map to:** a verse of one translation that holds two of the other's (the KJV's 1 Samuel 20:42 and 3 John 14, the KJV's titles of Psalms 51, 52, 54, 60 and 85; the Synodal's Leviticus 14:55, Psalms 12:6, 65:1, 86:2 and 89:6, Isaiah 3:19, Acts 19:40, 2 Corinthians 11:32 and 13:12). In a passage such a verse is shown once, with the first unit; the other unit's side is empty and flagged.

When the tables, the translations or the rule change, the audit shows every verse whose pairing moved.

## Decisions

| What | Why |
|---|---|
| One rule for tables and edition corrections, in both directions | Four steps with one rule are easy to check; a pair can't hold one way and not the other |
| A verse keeps its number unless that number is a listed verse of the other side | Otherwise Synodal Psalm 23:1 would also come out as KJV Psalm 23:1, which is the Synodal's 22:1 |
| Ranges of different lengths pair all with all | The tables say only that the ranges hold the same text; any finer split would be a guess |
| Several targets are a list in a table, a comma list in a correction, never a range across chapters | A range across a chapter end needs the chapter's length, and lengths come only from a translation's data |
| The published tables are corrected where they pair the two bundled translations wrongly, and an audit lists every verse without a counterpart | A wrong pairing would first be seen on a slide; the audit finds it before |
| Where two tables disagree about a chapter both translations number alike, both leave the chapter as it is | The common numbering has no place for the verse one of them moved; leaving it pairs the two translations verse for verse |
