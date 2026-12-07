---
status: done
pr: 26
depends_on: [E03-T03]
---

# E05-T01: The bundled KJV

Bundle the King James Version as the English translation, built from eBible.org's public-domain files by the same tool as the Synodal.

Covers: SRC-3

## Acceptance

- [x] The reader takes in the KJV's markers as the design listed them (now in [translations](../../system/translations.md#building-a-data-file)), from a scan of the 66 files that the ticket's Notes record with counts: words with dictionary numbers, added words, the divine name and words of Jesus give their words unmarked, nested or not; footnotes, headings inside the text and blank lines give nothing; a Psalm's title is verse 0. A marker that isn't on the list is still an error. The Synodal still builds to the same bytes.
- [x] The KJV's cleaner set removes `¶` and the spaces it leaves behind, and nothing else.
- [x] `Translations/` gets the KJV's recipe: its info (ID `kjv`, name `King James Version`, short name `KJV`, language `en`, numbering `eng` with its two corrections: 3 John and Revelation 12 end one verse earlier than the scheme's table), its 66 book names as English Bibles print them in references (`Genesis`, `1 Samuel`, `Psalm`, `Proverbs`, `Song of Solomon`, `Matthew`, `1 Corinthians`, `Revelation`, …; the ticket's Notes list all 66) and its source. The data file is committed in the core's resources and listed among the bundled translations.
- [x] Where the eBible download is on the machine: the words of every book in the reader's output equal the words the source keeps (the verse text without notes, headings and marker attributes), in order; cleaning changes nothing but `¶` and whitespace; a rebuild gives the committed bytes. The tests skip with a reason that names this ticket when the download is missing.
- [x] The KJV's verse count per chapter equals the `eng` scheme's table for all 66 books once the recipe's corrections are applied; any other difference fails the test (checked where the checked table is on the machine).
- [x] Test verses come back as the KJV has them (`John 3:16-17`, `Proverbs 9:1-6`, `Psalm 23`, `Psalm 51:1-2`, `Ecclesiastes 3:1-8`), with expected strings typed from the source files; Psalm 23's title is verse 0.
- [x] `docs/system/translations.md` describes the KJV: its source, date, checksums and public-domain line, what the reader drops, and how to rebuild it.

## Sub-tickets

- [x] The reader's KJV markers, with samples for each.
- [x] The cleaner set, the recipe with its names, the build; the committed file.
- [x] The source-gated tests and the test verses.
- [x] The `system/` doc and the scope's `where` column.

## Notes

Built as described in [translations](../../system/translations.md#the-bundled-kjv).

- **The marker scan** of the 66 files (every marker, nested forms apart; the reader's table is the Synodal's plus exactly these):

  | Marker | Count | What it gives |
  |---|---|---|
  | `\id` `\h` `\toc1` `\toc2` `\toc3` `\mt1` | 66 each | header: the book's code (`\id`), the rest nothing |
  | `\mt2` | 2 | header, nothing (1 and 2 Kings: "Commonly Called the Third/Fourth Book of the Kings") |
  | `\c` / `\v` | 1,189 / 31,102 | chapters and verses; no bridges |
  | `\p` / `\q1` | 4,635 / 2,461 | paragraph: the verse goes on (`\m` is not used by the KJV) |
  | `\d` | 116 | paragraph before `\v 1`: the Psalm's title, verse 0 |
  | `\b` | 209 | blank line: nothing |
  | `\s1` | 36 | heading, nothing: 22 Hebrew letters in Psalm 119 (with `\tl`) and 14 notes after Paul's letters |
  | `\tl` … `\tl*` | 22 | character style; only inside the Psalm 119 headings, so nothing |
  | `\w` … `\w*` | 313,813 | the word; `\|strong="…"` dropped |
  | `\+w` … `\+w*` | 35,495 | the word: 28,582 in `\wj`, 6,873 in `\nd`, 33 in `\add`, 7 two levels down (`\wj \+add`, `\wj \+nd`) |
  | `\add` … `\add*` / `\+add` (in `\wj`) | 20,887 / 623 | the added words, unmarked |
  | `\nd` … `\nd*` / `\+nd` | 6,876 / 81 | the divine name as written (`LORD`); of the `\+nd`, 65 are inside footnotes, 13 in `\add`, 3 in `\wj` |
  | `\wj` … `\wj*` | 2,038 | the words of Jesus, unmarked |
  | `\f` … `\f*` with `\fr`, `\ft` | 6,959 each | footnote, nothing; every one ends on its line |

  No character style spans a line, and every closing marker closes the innermost open one; the reader now requires that (a closing marker that doesn't, or a style still open at the next verse, paragraph, heading or chapter, is an error), and both bundles still rebuild to their bytes. Attributes are only `strong=`. `¶`: 2,970, every one at a verse's start (68 just inside `\wj`).
- **The 66 book names** (recipe, canon order): Genesis, Exodus, Leviticus, Numbers, Deuteronomy, Joshua, Judges, Ruth, 1 Samuel, 2 Samuel, 1 Kings, 2 Kings, 1 Chronicles, 2 Chronicles, Ezra, Nehemiah, Esther, Job, Psalm, Proverbs, Ecclesiastes, Song of Solomon, Isaiah, Jeremiah, Lamentations, Ezekiel, Daniel, Hosea, Joel, Amos, Obadiah, Jonah, Micah, Nahum, Habakkuk, Zephaniah, Haggai, Zechariah, Malachi, Matthew, Mark, Luke, John, Acts, Romans, 1 Corinthians, 2 Corinthians, Galatians, Ephesians, Philippians, Colossians, 1 Thessalonians, 2 Thessalonians, 1 Timothy, 2 Timothy, Titus, Philemon, Hebrews, James, 1 Peter, 2 Peter, 1 John, 2 John, 3 John, Jude, Revelation.
- **Counts:** `kjv.json` is 4,601,072 bytes (1,245,441 gzipped): 66 books, 1,189 chapters, 31,102 verses, 116 titles (all in Psalms), no gaps. Built twice with identical bytes. The reader kept all 793,249 words (the research note's count). Cleaning removed 2,970 paragraph marks and collapsed the spaces the markup left; nothing else changed.
- **The numbering corrections, as written in the recipe:** `{ "from": "3JN 1:14", "to": "3JN 1:14-15" }` and `{ "from": "REV 13:1", "to": "REV 12:18,REV 13:1" }`. The `eng` table's `maxVerses` gives 3 John 15 verses and Revelation 12 18; this edition has 14 and 17. For 3 John the KJV's 1:14 holds both of the table's last verses. For Revelation the KJV's 12:17 ends with "…the testimony of Jesus Christ.", and the table's 12:18 ("And I stood upon the sand of the sea") opens the KJV's 13:1, so the pair is on 13:1 (the `rsc` table treats the Synodal the same way). The first build paired `REV 12:17` with `REV 12:17-18`, which matched by count but not by text; review caught it. A correction's `to` is one string; targets in several places are a comma list of full references, each within one chapter. The numbering test maps every verse of the bundled KJV through the corrections and checks that the result is exactly the `eng` table's verses, each once; one more test checks from the text that 13:1 starts with the table's 12:18.
- **Odd characters** in the built text (anything outside ASCII letters, digits, spaces and `, . ; : ? ! ( ) ' -`): `’` 1,997 (possessives), `æ` 93 and `Æ` 3 (`Cæsar`, `Judæa`, `Ænon`, `Æneas`), one `—` (Exodus 32:32, `sin—;`), one `[` `]` pair (1 John 2:23, `[but]`, printed so in 1769). All are the 1769 text; none was changed. The source also tags three printed words in two pieces (`\w tha|…\w*t`, Galatians 6:8; `tears`, Luke 7:44; `against`, Ephesians 6:12); the reader gives the whole word.
- **Spacing:** the reader keeps the source's spaces inside a line; the cleaner collapses them. So a footnote between two spaces and the source's second space after an opening marker (`\wj  ` 1,876 times, `\add  ` 27, `\+add  ` 4, `\nd  ` 1) are tidied by the cleaner, not the reader.
- **Changed tests:** two Synodal-era samples used `\f` as the example of an unknown marker; they now use `\x` (a cross reference, which neither source uses), since `\f` is a known marker now. Three tests that named `kjv` as an unknown or the only other ID now expect `["russyn", "kjv"]` and use `nkjv` as the unknown one.
- **Untested here:** the source-gated tests skip on a machine without the eBible download or the versification tables (both ran here). The PGP signature of the download was not checked; its sha256 sums were. Nothing in the app shows the KJV yet (two languages are E05's later tickets).
