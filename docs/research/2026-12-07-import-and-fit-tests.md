---
date: 2026-12-07
kind: evidence
---

# Import and fit tests (spikes S1, S2)

> [!NOTE] Correction 2026-12-07
> [Round 2](2026-12-07-fit-oracle-round-2.md) adds 8 English split points. They narrow the matching superscript scale to 0.55–0.60, so 0.74 below is withdrawn (it gets one new point wrong, on the safe side); the recommendation there is 0.58 with a 2 pt width margin. Also, `DEVELOPER_DIR=/Applications/Xcode.app/…` now works on this machine.

Results of the first two Phase 0 spikes ([roadmap](../designs/README.md#phase-0-spikes-about-24-days)). Short answer: **S1 passes**: ProPresenter 21.2 imports our generated `.pro` and keeps everything we wrote. **S2 passes on the data we have, after one model fix** (verse numbers measured smaller), but the data is too narrow to close the gate.

Evidence: the user imported `Generated Bible Test.pro` (14.5 KB, made by the generator in the [format note](2026-12-07-pro-file-format.md#generated-test-file)), checked it on screen, added reference passages with the Bible panel and saved. We decoded a copy of the saved file (`resources/Generated Bible Test.pro`, 209 KB) with `protoc` and the 22.1 schema: 0 unknown fields.

> [!WARNING]
> The saved file holds KJ21 text (`Ecclesiastes 1:1-18`, `Psalm 23:1-2`). It must never be committed ([constraints](../product/overview.md#constraints)).

## What is in the saved file

| Group | Theme slide | Slides | Made by | Inferred setting |
|---|---|---|---|---|
| `Иоанна 3:16-17` (blue) | `BibleVerses Regular`, 90 pt | 2 | us | |
| `Псалом 22:1-2` (magenta) | `BibleVerses Double Lang`, 75 pt, RU + EN | 2 | us | |
| `Екклесиаст 1:1-18` | `BibleVerses Double Lang`, RU + KJ21 | 18 | Bible panel | two languages, so one verse per slide is forced |
| `Екклесиаст 2:1-26` | `BibleVerses Regular` | 27 | Bible panel | `Break on New Verse` on; verse 3 is cut in two |
| `Екклесиаст 3:1-22` | `BibleVerses Regular` | 10 | Bible panel | `Break on New Verse` off; every slide is filled |

The settings are inferred from the slide pattern (`likely`). The Bible-panel groups have no color.

## S1: what ProPresenter changed

Method: we cut the saved file down to our 2 groups and 4 cues, sorted the cue pool by UUID, and diffed the decoded text field by field against our file.

| Item | Result | Confidence |
|---|---|---|
| Import | Works. The user saw 2 groups with our names and colors, our labels, and both layouts rendered correctly | `confirmed` (user) |
| UUIDs | All 27 kept: presentation, 2 groups, 4 cues, 4 actions, 4 slides, 12 elements | `confirmed` |
| Top-level fields | Same set as ours (`application_info, uuid, name, background, chord_chart, cue_groups, cues, ccli, timeline`). No `arrangements`, `cue_group_placements` or `bible_reference` added | `confirmed` |
| `application_info` | Unchanged (we stamped the installed 21.2 build) | `confirmed` |
| Groups | Name, color and empty `hotKey` unchanged. No `application_group_identifier` added | `confirmed` |
| `cue_groups` order | Ours stay first, in our order; new groups are appended | `confirmed` |
| `cues` pool order | Reshuffled (not group order, not insertion order). Order lives only in `cue_identifiers` | `confirmed` (reshuffle); `likely` (pool order means nothing) |
| Labels | Unchanged (`Иоанна 3:16` … `Псалом 22:2`) | `confirmed` |
| Slides and elements | Unchanged: bounds, fonts, shadows, `info`, sizes | `confirmed` |
| RTF | 11 of 12 blobs byte-identical. One rewritten: the en dash in `Псалом 22:1` went from `\uc0舑 ` to `\'96`. That is how `NSAttributedString` writes it (checked with a Cocoa RTF export) | `confirmed` |
| `stroke_width: -0` | Added to `attributes` of the 4 RU boxes of our two Double Lang slides. The theme's `bibleVerse_main` and `reference_main` lack it, and so do the 36 RU boxes ProPresenter made itself | `confirmed` |
| Why those 4 boxes changed | ProPresenter re-wrote the text of those slides, either on import or because the user tried an edit (the checklist asks for one) | `unverified` |
| Field paths | ProPresenter's own Bible cues (`Екклесиаст 2:1`, `Екклесиаст 1:1`) have exactly the same set of field paths as our Regular and Double Lang cues | `confirmed` |

**What the writer must add:** nothing for a working import. Two recommendations:
- Write RTF through `NSAttributedString` (spike S4), so our bytes match what ProPresenter writes back. Our hand-made RTF differed only on the en dash, which has a cp1252 code and so is written by Cocoa as `\'96`. Other cp1252 characters (`—`, `«`, `»`, `…`) will likely differ the same way (`likely`).
- Keep copying theme slides verbatim. Don't add `stroke_width`; ProPresenter does not need it.

**Not tested by this file** (`unverified`):
- **Same-named groups stay independent.** The file has no two groups with the same name (the three Ecclesiastes groups differ). Every group has its own UUID and none has `application_group_identifier`, so nothing in the file ties groups by name, but how ProPresenter treats same-named groups is still open.
- Drag-and-drop import, and reopening after the save.

**Bible-panel behavior seen on the way** (`confirmed` for this file):
- With `Break on New Verse` off, every slide's label is the whole passage (`Екклесиаст 3:1-22`).
- When a verse is cut, both slides get the verse's label (`Екклесиаст 2:3`, twice), and the second part has no verse number.
- A verse too long for the box is cut at a word, not at a sentence end, even with `Break on New Verse` on (`…должны были бы они` / `делать под небом…`).

## S2: fit model against ProPresenter's splits

Method: [spikes/fit/oracle_extract.py](../../spikes/fit/oracle_extract.py) dumps every box of the decoded file (box size + RTF). [spikes/fit/oracle_compare.swift](../../spikes/fit/oracle_compare.swift) treats ProPresenter as the oracle. Wherever slide n+1 starts mid-verse (no superscript at its first character), slide n must fit its box, and slide n plus the first word of slide n+1 must overflow. It also checks that every ProPresenter slide fits. TextKit setup as in the [design](../designs/slide-splitting.md#fit-check-spl-6): container width = box width, `lineFragmentPadding = 0`, height = `usedRect`.

Three ways to treat the verse number (`\super N`, read by Cocoa as `NSSuperScript = 1` at full font size):
- **as-is:** AppKit raises the baseline. The first line gets taller; the number keeps its full width.
- **full-size:** the superscript is removed. The number sits inline at full size. This is the model in the format note.
- **small:** the superscript is removed and the number is set at a reduced size (0.6 × in the table; the scan below covers 0.3–0.76), without a baseline raise.

### Split points

All are RU, `BibleVerses Regular` `bibleVerse`, HelveticaNeue 90 pt, box 1826.4 × 676.3. Heights in pt, lines in brackets. Row 11 is the earlier `Test.pro` point (from [boxes.json](../../spikes/fit/boxes.json)).

| # | Passage, slide n | Verse numbers on n | Next word | full-size: n / n+word | small: n / n+word | Result (full / small) |
|---|---|---|---|---|---|---|
| 1 | `Екклесиаст 2:1-26`, 3 | 3 | `делать` | 645.1 (6) / 752.6 (7) | 645.1 (6) / 752.6 (7) | ok / ok |
| 2 | `Екклесиаст 3:1-22`, 1 | 1, 2, 3, 4 | `смеяться;` | 645.1 (6) / 752.6 (7) | 645.1 (6) / 752.6 (7) | ok / ok |
| 3 | 〃 2 | 5, 6, 7 | `время` | 〃 | 〃 | ok / ok |
| 4 | 〃 3 | 8, 9, 10 | `чтобы` | 〃 | 〃 | ok / ok |
| 5 | 〃 4 | 11, 12 | `веселиться` | 〃 | 〃 | ok / ok |
| 6 | 〃 5 | 13, 14 | `убавить,` | 〃 | 〃 | ok / ok |
| 7 | 〃 6 | 15, 16 | `неправда.` | 〃 | 〃 | ok / ok |
| 8 | 〃 7 | 17, 18 | `видели,` | 〃 | 〃 | ok / ok |
| 9 | 〃 8 | 19 | `все--суета!` | 〃 | 〃 | ok / ok |
| 10 | 〃 9 | 20, 21, 22 | `человеку` | **752.6 (7)** / 752.6 (7) | 645.1 (6) / 752.6 (7) | **MISMATCH** / ok |
| 11 | `Числа 7:12-14`, 1 | 12, 13 | `наполненные` | 645.1 (6) / 752.6 (7) | 645.1 (6) / 752.6 (7) | ok / ok |

| Model | Split mismatches | ProPresenter slides it calls overflowing (79 here + 30 in `boxes.json`) |
|---|---|---|
| as-is | 11 / 11 | 13 |
| full-size (current) | **1 / 11** | 1 |
| small (0.6) | **0 / 11** | 0 |

### What the mismatch is

| Finding | Confidence |
|---|---|
| The as-is model is wrong: the raised baseline adds 42–168 pt to the first line, so every full slide looks like an overflow | `confirmed` |
| The one full-size mismatch is a **line wrap, not a height**. Slide 9 has three two-digit verse numbers (6 digits). At full size, `человеческих` and `22Итак…` wrap one line early, giving 7 lines where ProPresenter shows 6 | `confirmed` |
| ProPresenter draws verse numbers narrower than full size. Scanning the scale: 0.3–0.74 matches all 11 points, and 0.76 or more breaks point 10. So the real ratio is below about 0.75. ProPresenter has its own superscript code (`RVCustomSuperscript`, `is_superscript_standardized` in the binary). HelveticaNeue's OS/2 superscript size (0.204 em) is not the answer | `confirmed` (bound); `unverified` (exact ratio) |
| The rest is pure line counting. At 90 pt TextKit gives 107.5 pt per line, so 6 lines (645.1) fit in 676.3 and 7 (752.6) do not. The slack is 31 pt below and 76 pt above, so a height margin under one line changes nothing | `confirmed` |
| At 75 pt (Double Lang, box 457.6) the line is 89.1 pt, so 5 lines fit (445.5, slack 12 pt). One ProPresenter slide uses all 5 lines (`Екклесиаст 1:16`, EN), and no 75 pt slide overflows in any model | `confirmed` (fits side only) |
| Line spacing: theme `paragraph_style` has `line_height_multiple: 1` and no `line_spacing` or `paragraph_spacing`. The RTF has no `\sl`, `\sa` or `\sb`. TextKit's default line height applies (`defaultLineHeight`: 108 at 90 pt, 89 at 75 pt) | `confirmed` |

### Recommendation

- **Smallest fix:** measure each verse number with the superscript removed and the font at **0.74 × size**. That is the largest ratio that matches every point, so it errs towards splitting early, never towards cut-off text. Keep the height margin at **0**; a margin in points can't fix wrap errors.
- **Fallback if more data disagrees:** keep the full-size model. Its only error so far is in the safe direction: one line early, never an overflow.

### Coverage against the S2 gate

The gate asks for 0 mismatches at 30+ split points, at 90 and 75 pt, RU and EN, on the MacBook and the Mac mini. Covered: 11 points, all RU at 90 pt, on the MacBook only. **The gate stays open.**

- **75 pt and EN:** in two-language mode ProPresenter always breaks on each verse, so a mid-verse split at 75 pt only happens when one verse overflows its box. A next reference presentation should use very long verses in `BibleVerses Double Lang` (`Есфирь 8:9`, `Откровение 20:4`). It should also have one EN-only passage in `BibleVerses Regular` with `Break on New Verse` off.
- **Verse numbers:** passages with many short two- and three-digit verses (`Псалом 118` around verses 100–120) would narrow the scale ratio.
- **Mac mini:** run `oracle_compare.swift` there on the same file.

## How to rerun

```sh
protoc -I spikes/proto -I spikes/pro-generator --decode rv.data.Presentation all.proto < copy.pro > copy.txt
python3 spikes/fit/oracle_extract.py copy.txt > slides.json
swift spikes/fit/oracle_compare.swift slides.json [superscript-scale, default 0.74] [verbose]
```

`DEVELOPER_DIR=/Applications/Xcode.app/…` fails on this machine (the Xcode license isn't accepted). The Command Line Tools `swift` (6.4.2) runs the scripts.
