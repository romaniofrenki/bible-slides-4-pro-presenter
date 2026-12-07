---
date: 2026-12-07
kind: evidence
---

# The public-domain Synodal data (spike S5)

> [!NOTE] Correction 2026-12-07
> The artifact list below missed 25 Latin letters typed for Cyrillic look-alikes (`лицoм` with a Latin `o`, a lone Latin `c` and `B`, `Eто` for `Это`, and others). They are listed in [translations](../system/translations.md#the-cleaner-src-8), and the cleaner fixes them as single-place slips.

eBible.org's `russyn` converted to verse data and compared verse by verse with a copy of ProPresenter's installed `rst-ru.rvbible` (RST). The KJV (`eng-kjv2006`) went through the same converter. Background: [bible sources](2026-12-07-bible-sources.md); the rule being tested is SRC-8 in the [scope](../product/scope.md), as applied in [references and verses](../designs/references-and-verses.md#verse-text-src-1-to-src-8).

Spike scripts: [usfm_to_json.py](../../spikes/bible-data/usfm_to_json.py) (USFM folder → one JSON file), [check_words.py](../../spikes/bible-data/check_words.py) (every source word survives the conversion) and [compare_rst.py](../../spikes/bible-data/compare_rst.py) (counts, numbering, difference classes, the gate). RST text is never quoted here; its differences are described by character. Quoted verse text comes from `russyn` (public domain).

## Summary

- **The gate fails: 25 of the 32 test verses are equal after cleaning; 7 differ in ways that are not file-format artifacts** — `confirmed`. `russyn` and ProPresenter's RST are two different editions of the Synodal, not two encodings of one text.
- **Over all 31,163 shared verses, 24,500 (78.6%) are equal after the artifact conversions.** The rest differ in added-word brackets, punctuation, capitalization and wording — `confirmed`.
- **Numbering agrees except in 6 chapters** (below); Psalms, the superscriptions and Romans 14:24–26 line up exactly — `confirmed`.

## Sources

All rows `confirmed`.

| | eBible `russyn` | ProPresenter RST (copy) |
|---|---|---|
| File | 66 USFM files (`local/quarantine/ebible-russyn/usfm/`) | `rst-ru.rvbible` → `Russian Synodal Translation.sqlite3` (`local/scratch/s5/rst/`) |
| Licence line | "Synodal Translation of the Holy Bible in Russian / Public Domain" (eBible.org `copyright.htm`) | `rvmetadata.xml`: `licenseType` 0, "Public Domain" |
| Books / chapters | 66 / 1,189 | 66 / 1,190 rows (Romans has two rows numbered 14) = 1,189 chapter numbers |
| Verses | **31,169** | **31,166** |
| Shared verse numbers | 31,163 | 31,163 |

**Every word is kept** — `confirmed`. `check_words.py` strips each USFM file line by line (a different method from the converter's tokenizer) and compares its words, in order, with the converted book: 0 differences in all 66 books of `russyn` (571,602 words) and of the KJV (793,249 words, counting only what the converter keeps: no headings, colophons or footnotes). Run on the converter's first version, the same check caught 6 lost words in Psalms (below).

**eBible's VPL loses words** — `confirmed`. `russyn_vpl.txt` matches the converted USFM in 31,166 verses; in the other 3 (Ps 10:1, 13:1, 72:1) it drops a `\m` line that comes before verse 1 ("Псалом Давида.", "Псалом Асафа."). A comparison against the VPL alone can't see this.

## Missing verses and numbering

All rows `confirmed`.

| Where | RST | `russyn` | nida `rsc` agrees with |
|---|---|---|---|
| Song of Songs 1:16–17 | two verses | one verse 16, no 17 | `russyn` (16 verses) |
| Isaiah 3:25–26 | two verses | one verse 25, no 26 | `russyn` (25) |
| 2 Corinthians 11:32–33 | two verses | one verse 32, no 33 | `russyn` (32) |
| Joshua 24:34–36 | absent | three extra verses (Septuagint addition) | RST (33) |
| Proverbs 4:28–29 | absent | two extra verses (Septuagint addition) | RST (27) |
| Proverbs 13 | 25 verses | 26: an extra verse 14 ("У сына лукавого ничего нет доброго…"), so `russyn` 13:15–26 = RST 13:14–25 | RST (25) |

- **Psalms:** identical numbering. Synodal Ps 22 is "Господь — Пастырь мой" on both sides — `confirmed`.
- **Psalm superscriptions:** RST wraps them in `^^…^^` inside the verse. `russyn` numbers many as verses (Ps 3:1) and leaves the rest as unnumbered text between `\c` and `\v 1`: 79 `\d` lines, plus `\m` lines in Ps 10, 13 (after a `\d`) and Ps 72 (alone). Rule: all text between `\c` and `\v 1` goes in front of verse 1, in order (80 chapters). Every Psalm verse then lines up with RST — `confirmed`.
- **Romans 14:24–26** (the doxology) is in chapter 14 on both sides — `confirmed`.
- **Content in one edition only:** besides the verses above, 25 shared verse numbers hold text with no counterpart within three verses on the other side (Gen 11:12, Josh 21:42, 2 Sam 11:22, Prov 9:12, …). They are long Septuagint additions in `russyn` — `confirmed` for the count, `likely` for the origin.
- **Consequence for SRC-10:** neither edition matches the `rsc` table everywhere. With `russyn` bundled, Josh 24:34–36, Prov 4:28–29 and Prov 13:26 have no `rsc` counterpart, and Prov 13:14–26 sit one number off from `rsc` — `confirmed`.

## Difference classes

`compare_rst.py` normalizes both sides in steps and counts a class for a verse only when that step removes a difference made purely of its kind. One verse can show several classes.

| Class | Verses | What differs | Kind | Example refs |
|---|---|---|---|---|
| Identical byte for byte | 22,245 | — | — | |
| Whitespace | 1 | a double space in RST | artifact | Dan 3:28 |
| `^^` superscription markup | 124 | RST's `^^` marks (232) | artifact | Ps 2:1; 3:1; 4:1 |
| Dash form | 2,186 | RST `--`, `russyn` spaced `-` or `,-` | artifact | Gen 1:29; 7:23; 8:21 |
| Quote form | 905 | RST `` ` `` and `'`, `russyn` `“` `”` | artifact | Gen 18:13; Exod 6:3; 28:36 |
| `[added words]` brackets | 3,695 | RST marks added words with `[…]` (4,247 pairs); `russyn` has the words, unmarked | edition | Gen 1:10; 1:12; 1:18 |
| `ё` vs `е` | 3 | `russyn` has `ё` (2 of them typed as Latin `ë`), RST `е` | edition | Josh 5:6; Ps 8:7; Prov 10:31 |
| Capitalization | 316 | in both directions: `russyn` capitalizes the first word of a quote (44) and of some verses (107); each side has proper-name and typo cases | edition | Gen 10:7; 10:9; 10:10 |
| Dash on one side only | 286 | a dash where the other side has a comma or nothing; ~80 compound place names where RST's `--` is a hyphen | edition | Gen 14:18; 24:30; 49:3 |
| Other punctuation | 1,235 | commas (≈830 added or dropped), parentheses (`russyn` has fewer), quotes on one side only | edition | Gen 6:22; 8:1; 10:8 |
| Wording | 2,098 | `russyn` has 1–5+ more words (≈1,600 fragments: Septuagint additions such as "И стало так." in Gen 1:6), one word spelled differently (459, including RST typos such as `щ` for `о` in Gen 10:10), other replacements (362) | edition | Gen 1:6; 1:8; 1:9 |

Equal once the steps up to each class are applied: 22,245 → 22,331 (`^^`) → 23,777 (dash) → 24,434 (quotes) → 27,592 (brackets) → 27,803 (capitalization) → 29,065 (all punctuation) → 31,163 (wording). The classes are counted on the source texts, before the errata below. Confidence: `confirmed` for the counts; the class boundaries come from a character diff, so a few verses may sit in a neighbouring class.

Ps 10:1, 13:1 and 72:1 counted as wording until the converter kept their pre-verse lines; now 13:1 and 72:1 are equal after cleaning and 10:1 differs only by RST's added-word brackets.

**What the two editions are** — `likely`: RST is an edition that drops the Synodal's Septuagint additions and shows the italic added words as `[…]`, with its own typos (the reason a typo-corrected RST circulates, see [bible sources](2026-12-07-bible-sources.md)). `russyn` keeps the Septuagint additions and has lost both markings (no brackets, no italics), so a reader can't tell either kind of addition from the main text.

## File-format artifacts and the cleaner rule for each

SRC-8: only artifacts that aren't part of the printed text are converted.

**eBible `russyn` (USFM)** — `confirmed`

| Artifact | Count | Rule | Why |
|---|---|---|---|
| USFM markers `\c \v \p \m \q1`, line breaks, trailing spaces | 31,169 `\v`, 7,388 paragraph markers | convert: a verse is the `\v` text plus its continuation lines, joined by one space | layout of the file, not text |
| Text between `\c` and `\v 1` (`\d`, and `\m`/`\q` lines) | 80 chapters (79 `\d`; `\m` in Ps 10, 13, 72) | convert: put it in front of verse 1, in order | keeps the text; only its place changes, and references then agree with RST. The VPL drops the `\m` lines |
| Spaced hyphen ` - ` between words | 2,150 | ` - ` → ` — ` | ASCII stand-in for a dash |
| Hyphen right after punctuation, then a space | 247 (`,-` 244, `?-` `!-` `”-` 1 each; no `;-`) | `,- ` → `, — ` (the mark stays: `?- ` → `? — `) | same |
| Verse-final ` -` | 85 (79 after punctuation, 6 after a word) | `, -` → `, —`; `word -` → `word —` | same |
| Single-place slips (errata list keyed by book, chapter, verse) | 5 | Num 7:2 `се- мейств` → `семейств` (a typesetting line break); Ezra 5:6 `своими- Афарсахеями` and 1 Thess 4:6 `Господь- мститель` → `… — …` (a dash typed as `word-`); Josh 5:6 `перемëр` → `перемёр`, Prov 10:31 `отсечëтся` → `отсечётся` (Latin `ë` U+00EB for Cyrillic `ё`) | slips of the file; the printed word is not in doubt. Each entry must match exactly once |
| Spaced or dangling hyphens left after cleaning | **0** | — | checked over all 31,169 verses |
| Curly quotes `“…”` | 936 / 935 | keep | real quotation marks; switching to `«…»` would be a typographic choice for the user |
| Word hyphens (`что-нибудь`, `Ецион-Гавер`) | 774 | keep | part of the spelling |
| BOM | 0 in the USFM files (only in `copr.htm`, `russyn_vpl.sql`, `russyn_vpl.xml`) | the converter strips one if present | — |

**ProPresenter RST** — `confirmed` (for the comparison now, and for reading installed Bibles later, SRC-4)

| Artifact | Count | Rule | Why |
|---|---|---|---|
| `^^…^^` around superscriptions | 240 marks, unbalanced within 8 verses | convert: remove | markup |
| `--` | 2,461 | convert to ` — `, except before `нибудь`, `либо`, `то`, `ка`, `таки` and after `кое`, where it is a hyphen | ASCII stand-in. About 80 compound place names (`--` between two capitalized words) are hyphens too, but no rule tells them from a dash between two names; a later RST reader needs a word list or accepts them |
| `` ` `` and `'` quotes | 922 / 921 | convert to `“` and `”`, character by character | ASCII stand-ins; 191 verses open or close a quote alone, and `'` never sits between letters |
| `[…]` added words | 4,247 pairs | keep | the design keeps brackets; in print they are italics |
| Double spaces | 3 | collapse | whitespace |

## The gate

After `clean_rst` and `clean_russyn` (the rules above), the ticket's test verses:

| Passage | Verses | Differ | Why |
|---|---|---|---|
| Иоанна 3:16-17 | 2 | 1 | 3:16: `russyn` has a comma after `всякий` that RST hasn't |
| Притчи 9:1-6 | 6 | 2 | 9:4, 9:5: `russyn` capitalizes the first word inside the quote (`“Кто`, `“Идите`), RST doesn't |
| Псалом 22 | 6 | 1 | 22:6: `russyn` has `Твоя` after `милость`; RST has no word there |
| Псалом 50:1-4 | 4 | 1 | 50:2: `russyn` starts lowercase (`когда`, continuing verse 1), RST uppercase |
| Екклесиаст 3:1-8 | 8 | 0 | |
| Числа 7:12-14 | 3 | 2 | 7:13, 7:14: RST brackets `сиклей` twice per verse; `russyn` has the word unbracketed |
| Римлянам 14:24-26 | 3 | 0 | |
| **Total** | **32** | **7** | none of the 7 is a file-format artifact |

Result: **fail** — `confirmed`. The bundled `russyn` would show text that differs from ProPresenter's RST in 7 of the 32 test verses and in 21% of all verses, and closing the gap would need editorial changes, which SRC-8 rules out.

## Recommendation

- **Source format: USFM, not VPL** — `confirmed`. The text is the same, but USFM keeps the structure that later choices need (`\d` superscriptions, KJV `\add`, `\nd`, `\wj`), uses the standard book IDs, and one parser serves both translations. VPL is not a safe source: it drops the pre-verse `\m` lines in Ps 10, 13 and 72 (3 verses of `russyn`), and differs from the KJV conversion in 31 verses (a stray space inside `[ …]` in VPL).
- **Data shape: one JSON per translation, verse text cleaned at build time** — `likely`:
  `{"id","name","language","versification","books":[{"usfm":"GEN","index":1,"name":…,"chapters":[["v1","v2",…],…]}]}`, verse *n* at index *n*−1 (`null` for a gap; none occur), Psalm superscriptions in front of verse 1. Sizes: `russyn` 6,142,548 bytes (1,445,586 gzip -9), KJV 4,268,309 bytes (1,252,386 gzip -9). Small enough to load whole; no database needed.
- **Book names:** eBible's `\h` names are long titles (`Притчи Соломона`, `Евангелие от Иоанна`) and include a typo (`Филлиппийцам`), so slide names (SRC-7) need their own table per translation — `confirmed`.
- **The edition is the user's choice:** which Synodal edition is "the translation" for SRC-8 — (a) eBible `russyn` as is: clean licence and provenance, Septuagint additions included, no added-word marks; or (b) an edition that matches what the church sees in ProPresenter today (RST: bracketed added words, no Septuagint additions, some typos). The spike can't settle this; it is an editorial choice. Meanwhile the run bundles `russyn`, because its licence and origin are clear and changing the edition later means replacing one data file.

## What the KJV needs

Converted with the same script: **31,102 verses**, 66 books, 1,189 chapters — `confirmed`.

| Marker | Count | Printed-text-faithful output in the spike |
|---|---|---|
| `\w word\|strong="…"\w*`, nested `\+w` | 313,813 + 35,495 | the word; Strong's numbers dropped |
| `\add …\add*`, `\+add` | 20,887 + 623 | `[…]` (italic in print; same as VPL) — italics or brackets is open |
| `\nd LORD\nd*` | 6,876 | `LORD` as written (small capitals in print) |
| `\wj …\wj*` | 2,038 | words kept, marker dropped (red letters are styling) |
| `\f …\f*` footnotes | 6,959 | dropped: notes, not verse text |
| `\d` Psalm titles | 116 | in front of verse 1, as for `russyn` |
| `\s1 \tl` Hebrew letters in Ps 119 | 22 | dropped: headings, not verse text |
| `\s1` colophons after the Pauline letters (Romans to Hebrews, "Written to the Romans from Corinthus…") | 14 | dropped: not verse text |
| `\b`, `\mt2` | 209, 2 | dropped |
| `¶` inside verses | 2,970 | kept: printed in the 1769 text; whether slides show it is open |
| `\+add  ` double space | 31 verses | trimmed to `[it`, not `[ it` |

## How to rerun

```sh
S=spikes/bible-data; L=local/scratch/s5   # from the repo root
mkdir -p $L && python3 -I -c 'import shutil,sys; shutil.copyfile(*sys.argv[1:])' \
  "/Library/Application Support/RenewedVision/RVBibles/v2/rst-ru.rvbible" $L/rst-ru.rvbible
python3 -I -c 'import zipfile,sys; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])' $L/rst-ru.rvbible $L/rst
python3 -I $S/usfm_to_json.py local/quarantine/ebible-russyn/usfm $L/russyn.json \
  --id russyn --name "Синодальный перевод" --language ru --versification rsc
python3 -I $S/usfm_to_json.py local/quarantine/ebible-kjv/usfm $L/kjv.json \
  --id eng-kjv2006 --name "King James Version" --language en --versification eng
python3 -I $S/check_words.py local/quarantine/ebible-russyn/usfm $L/russyn.json
python3 -I $S/check_words.py local/quarantine/ebible-kjv/usfm $L/kjv.json
python3 -I $S/compare_rst.py $L/russyn.json "$L/rst/Russian Synodal Translation.sqlite3" \
  --rsc local/quarantine/nida-versification/versification-mappings/standard-mappings/rsc.json
```

`--show <class>` prints both sides of a class's first verses for checking by hand (terminal only; RST text stays out of the repo).
