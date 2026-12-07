---
date: 2026-12-07
kind: evidence
---

# Fit oracle, round 2 (spike S2)

Second run of the S2 fit check against ProPresenter's own splits, now over three reference presentations. Round 1 and its method: [import and fit tests](2026-12-07-import-and-fit-tests.md).

Short answer: **the S2 gate does not pass, so the fallback applies.** The fit model works, but with a new ratio. The 8 new English split points move the verse-number ratio that matches every point from 0.30–0.74 to **0.55–0.60**, so round 1's 0.74 now gets one point wrong (on the safe side). With numbers at **0.58 ×** and a **2 pt width margin**, the model matches all 19 points. There are still no 75 pt split points, and there can't be: ProPresenter doesn't split a verse in the two-language layout, it lets it overflow.

Evidence: the user made `resources/Generated Bible Test 2.pro` and `Generated Bible Test copy.pro` with the Bible panel. `Generated Bible Test.pro` is round 1's file. We decoded copies with `protoc` and the 22.1 schema into `local/scratch/s2/`, with 0 unknown fields in all three, and extracted the boxes into `local/oracle/`. Measured on the MacBook: macOS 27.2.1, Swift 6.4.2, `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.

> [!WARNING]
> All three files hold KJ21 text. This note gives only references, verse numbers, word indexes and numbers. Never commit the files or their decoded copies ([constraints](../product/overview.md#constraints)).

## What is in the files

| File | Group | Layout, size | Slides | Languages | Inferred setting |
|---|---|---|---|---|---|
| `Generated Bible Test.pro` (209 KB) | 5 groups, as in [round 1](2026-12-07-import-and-fit-tests.md#what-is-in-the-saved-file) | `Regular` 90 pt, `Double Lang` 75 pt | 59 | RU, RU + EN | as in round 1 |
| `Generated Bible Test 2.pro` (95 KB) | `Ecclesiastes 3:1-8` | `BibleVerses Regular`, 90 pt | 3 | EN | `Break on New Verse` off: every slide is labeled with the whole passage |
| 〃 | `Esther 8:9` | `BibleVerses Double Lang`, 75 pt | 1 | RU + EN | one verse, not split |
| 〃 | `Псалтирь 118:100-120` | `BibleVerses Double Lang`, 75 pt | 21 | RU; **EN boxes empty** | one verse per slide (forced by two languages) |
| `Generated Bible Test copy.pro` (111 KB) | the three groups above, box for box identical (same RTF) | | 25 | | |
| 〃 | `Psalms 119:100-120` | `BibleVerses Regular`, 90 pt | 7 | EN | `Break on New Verse` off |

The comparison skips the copy's three duplicate groups, so no point is counted twice. Round 1's `Числа 7:12-14` point ([boxes.json](../../spikes/fit/boxes.json)) is included again. Every group except round 1's first two was made by the Bible panel. The settings are inferred from the slide pattern (`likely`).

Box geometry: `bibleVerse` is 1826.4 × 676.3 at (46.8, 54.8). `bibleVerse_main` and `bibleVerse_de` are each 1862.4 × 457.6, at y 22.4 and y 540.0. All margins are 0. Line metrics (TextKit, HelveticaNeue, the same for Latin and Cyrillic):

| Size | Line height | Box | Lines that fit | Slack below / above |
|---|---|---|---|---|
| 90 pt | 107.5 | `bibleVerse` 676.3 | 6 (645.1) | 31.2 / 76.3 |
| 75 pt | 89.1 | `bibleVerse_main`, `bibleVerse_de` 457.6 | 5 (445.5) | 12.1 / 77.0 |

## Method

The method is the same as [round 1](2026-12-07-import-and-fit-tests.md#s2-fit-model-against-propresenters-splits): ProPresenter is the oracle. Where slide n+1 starts mid-verse, slide n must fit and slide n plus the first word of n+1 must overflow. Every ProPresenter slide must fit. The same three models of the verse number apply: `as-is`, `full-size`, and `small` at a scale. What changed in [oracle_compare.swift](../../spikes/fit/oracle_compare.swift):

- One run takes every file and every verse box (`bibleVerse`, `bibleVerse_main`, `bibleVerse_de`). It tags each sequence with its size and language, and skips sequences already seen in an earlier file.
- A second kind of point, `verse`: with `Break on New Verse` off, slide n+1 starts at a new verse number. None occurred, so this rule is untested. In all 17 breaks across the 3 passages with that setting off, ProPresenter broke mid-verse.
- Each mismatch is classified. It is `wrap` when the model's line count is on the wrong side of the lines that fit, and `height` otherwise.
- The scale scan covers 0.30–1.00, pooled in steps of 0.02 and per point in steps of 0.01.
- `--dw` adds a fixed offset to every container width. This is a check of the explanation, not part of the model.

## Split points

All 19 points are at 90 pt in `bibleVerse` (box 1826.4 × 676.3) and of kind `mid`. Heights are in pt, with line counts in brackets. "Next word" is the verse and the word's index in that verse. In every row the `small` model, at both 0.58 and 0.74, gives 645.1 (6) for slide n and 752.6 (7) for n + word, with one exception: at 0.74, row 15's slide n is already 752.6 (7).

| # | Passage, slide n | Lang | Verses on n (digits) | Next word | full-size: n / n+word | as-is: n | full / 0.58 / 0.74 |
|---|---|---|---|---|---|---|---|
| 1 | `Екклесиаст 2:1-26`, 3 | RU | 3 (1) | 3:34 | 645.1 (6) / 752.6 (7) | 687.1 (6) | ok / ok / ok |
| 2 | `Екклесиаст 3:1-22`, 1 | RU | 1–4 (4) | 4:5 | 〃 | 813.1 (6) | ok / ok / ok |
| 3 | 〃 2 | RU | 5–7 (3) | 7:4 | 〃 | 771.1 (6) | ok / ok / ok |
| 4 | 〃 3 | RU | 8–10 (4) | 10:10 | 〃 | 771.1 (6) | ok / ok / ok |
| 5 | 〃 4 | RU | 11–12 (4) | 12:10 | 〃 | 729.1 (6) | ok / ok / ok |
| 6 | 〃 5 | RU | 13–14 (4) | 14:18 | 〃 | 729.1 (6) | ok / ok / ok |
| 7 | 〃 6 | RU | 15–16 (4) | 16:15 | 〃 | 729.1 (6) | ok / ok / ok |
| 8 | 〃 7 | RU | 17–18 (4) | 18:16 | 〃 | 729.1 (6) | ok / ok / ok |
| 9 | 〃 8 | RU | 19 (2) | 19:31 | 〃 | 687.1 (6) | ok / ok / ok |
| 10 | 〃 9 | RU | 20–22 (6) | 22:10 | **752.6 (7)** / 752.6 (7) | 878.6 (7) | **wrap** / ok / ok |
| 11 | `Ecclesiastes 3:1-8`, 1 | EN | 1–4 (4) | 4:3 | 645.1 (6) / 752.6 (7) | 813.1 (6) | ok / ok / ok |
| 12 | 〃 2 | EN | 5–6 (2) | 6:18 | 〃 | 729.1 (6) | ok / ok / ok |
| 13 | `Psalms 119:100-120`, 1 | EN | 100–103 (12) | 103:8 | **752.6 (7)** / 752.6 (7) | 920.6 (7) | **wrap** / ok / ok |
| 14 | 〃 2 | EN | 104–106 (9) | 106:17 | **752.6 (7)** / 752.6 (7) | 878.6 (7) | **wrap** / ok / ok |
| 15 | 〃 3 | EN | 107–110 (12) | 110:2 | **752.6 (7)** / 752.6 (7) | 920.6 (7) | **wrap** / ok / **wrap** |
| 16 | 〃 4 | EN | 111–113 (9) | 113:4 | 645.1 (6) / 752.6 (7) | 771.1 (6) | ok / ok / ok |
| 17 | 〃 5 | EN | 114–116 (9) | 116:19 | 〃 | 771.1 (6) | ok / ok / ok |
| 18 | 〃 6 | EN | 117–119 (9) | 119:14 | 〃 | 771.1 (6) | ok / ok / ok |
| 19 | `Числа 7:12-14`, 1 | RU | 12–13 (4) | 13:21 | 645.1 (6) / 752.6 (7) | 729.1 (6) | ok / ok / ok |

`as-is` gets all 19 wrong: 15 by height (the raised first line) and 4 by wrap.

### Per size and language

| Size, language | Split points | as-is | full-size | small 0.74 | small 0.58 | Verse boxes checked |
|---|---|---|---|---|---|---|
| 90 pt RU | 11 | 11 | 1 (wrap) | 0 | 0 | 47 |
| 90 pt EN | 8 | 8 | 3 (wrap) | 1 (wrap) | 0 | 10 |
| 75 pt RU | 0 | – | – | – | – | 53 |
| 75 pt EN | 0 | – | – | – | – | 32 |
| **all** | **19** | **19** | **4** | **1** | **0** | 142 |

Boxes the models call overflowing, out of those 142, leaving out the two `Esther 8:9` boxes, which really overflow (below):
- `small` 0.58: **0**.
- `small` 0.74: 1 (`Psalms 119:100-120` slide 3).
- `full-size`: 4.
- `as-is`: 21.

The 21 empty EN boxes of `Псалтирь 118` are not counted.

| Finding | Confidence |
|---|---|
| Every `full-size` mismatch, and every `small` mismatch at scales 0.58–0.74, is a `wrap` on the safe side: the model calls ProPresenter's full slide overflowing, so it would split one line early. None of them says a word fits that ProPresenter moved on. Below 0.55 that changes: the scan finds unsafe-side mismatches at 0.30–0.54 (#11, #16) | `confirmed` |
| 3-digit verse numbers are what break 0.74: rows 13–15 have 9–12 digits on one slide | `confirmed` |

## Superscript scale scan

`small` model, all 19 points pooled, at the exact box width:

| Scale | Mismatches | Which |
|---|---|---|
| 0.30–0.44 | 2 | #11, #16 (n + word fits, so the model would keep a word ProPresenter moved on) |
| 0.46–0.54 | 1 | #16 (same side) |
| **0.56–0.60** | **0** | |
| 0.62–0.74 | 1 | #15 (slide n wraps to 7 lines) |
| 0.76–0.96 | 3 | #10, #14, #15 |
| 0.98–1.00 | 4 | #10, #13, #14, #15 |

Each point's own range (step 0.01) is 0.30–1.00, except:

| Point | Digits on slide n | Matching range | Side the bound protects |
|---|---|---|---|
| #10 | 6 | 0.30–0.75 | safe (early split) |
| #11 | 4 | 0.45–1.00 | **unsafe** (cut-off text) |
| #13 | 12 | 0.30–0.97 | safe |
| #14 | 9 | 0.30–0.74 | safe |
| #15 | 12 | 0.30–0.60 | safe |
| #16 | 9 | 0.55–1.00 | **unsafe** |

**Matching range: 0.55–0.60** (`confirmed` for these 19 points at this width).

| Finding | Confidence |
|---|---|
| ProPresenter's verse numbers are 0.55–0.60 × the font size wide, not up to 0.74 as round 1 allowed. The English points brought in the first lower bound (#11, #16) and the 3-digit numbers a tighter upper bound (#15) | `confirmed` (bound, this width); `unverified` (ProPresenter's exact rule) |
| The window was fitted on the same 19 points it is tested on, and round 1's value (0.74) failed on the next 8 points. More data may move it again | `confirmed` (history) |
| A wrong container width does not explain the data. One pt wider (`--dw 1`) breaks #10 at every scale: n + word then fits. Narrower widths shift the window down without widening it (−1 pt: 0.54–0.59; −2: 0.53–0.58; −3: 0.53–0.58; −4: 0.52–0.57; −6: 0.51–0.56). So no width makes 0.74 match. Half a pt wider (`--dw 0.5`) already breaks #10 at every scale, so ProPresenter's effective width is within 0.5 pt of the box width | `confirmed` |
| On the unsafe side the model has **less than 0.5 pt of width** headroom at #10 | `confirmed` |
| 0.58 lies inside the window at every width from −2 pt to 0 | `confirmed` |
| 0.58 is close to 7/12 (0.583), a common size for typeset superscripts; ProPresenter may use a fixed ratio like it | `unverified` |

## One verse too long for the two-language layout

`Esther 8:9` in `BibleVerses Double Lang` at 75 pt is **one slide**. It holds the whole verse in both boxes, and both are labeled `Esther 8:9`. Measured at 0.58: RU 712.8 pt (8 lines), EN 980.1 pt (11 lines), and the box holds 5 lines (457.6). Every model agrees that both boxes overflow.

| Finding | Confidence |
|---|---|
| ProPresenter does not split a verse in the two-language layout. Neither language is split on its own, and there is no continuation slide. Both boxes keep the whole verse and overflow, RU by 3 lines and EN by 6 | `confirmed` (file) |
| On screen the overflow is cut off and the box marked with the yellow warning rectangle, as the [design](../designs/slide-splitting.md#fit-check-spl-6) describes for `Scaling: None` | `unverified` here |
| So ProPresenter gives no precedent for SPL-5 in two-language mode: how the app splits there is its own design | `confirmed` |

## Other observations

| Finding | Confidence |
|---|---|
| `Псалтирь 118:100-120` with EN as the second language gives 21 slides whose EN boxes (verse and reference) are empty. ProPresenter does not map Synodal Psalm numbering to the English numbering (Psalm 119), and the English Psalm 118 has only 29 verses | `confirmed` (empty boxes); `likely` (cause) |
| With `Break on New Verse` off, every slide is labeled with the whole passage in English too (`Ecclesiastes 3:1-8`, `Psalms 119:100-120`) | `confirmed` |
| Verses sit inline in one paragraph, separated by a space, each starting with `\super N\nosupersub` right before its first word | `confirmed` |

## Coverage against the S2 gate

The gate asks for 0 mismatches at 30+ split points, at 90 and 75 pt, in RU and EN, on the MacBook and the Mac mini.

| | 90 pt | 75 pt |
|---|---|---|
| RU | 11 | 0 |
| EN | 8 | 0 |

19 points, MacBook only. **The gate does not pass.** The 75 pt cells can't be filled this way: the only 75 pt layout is `Double Lang`, where ProPresenter gives every verse its own slide and never splits one (above). The 75 pt evidence stays on the fit side only: 85 verse boxes, one of them (`Екклесиаст 1:16` EN, round 1) using all 5 lines. That 75 pt behaves like 90 pt is `likely`: the line height scales with the size, and wrapping depends only on width.

## Recommendation: the fallback

The model stays and gets a margin and a warning:

| What | Value | Why |
|---|---|---|
| Verse numbers | **0.58 ×** font size, no baseline raise | The window is 0.55–0.60 at the box width and 0.53–0.58 at the recommended −2 pt. So 0.58 is the **top edge** of the −2 pt window: the most conservative value that still matches all 19 points. That edge is the safe one: 0.59 or more breaks #15 at −2 pt by splitting early. The unsafe edge is 0.05 below. Don't raise it to 0.59–0.60 as if it were mid-window. 0.74 is withdrawn |
| Width margin | container = box width **− 2 pt** | The only unsafe-side headroom seen is under 0.5 pt (#10). With −2 pt, 0.58 still matches all 19 points and calls no box in the files overflowing except `Esther 8:9`. The margin moves errors to the safe side |
| Height margin | **0** | Line counts decide; the slack is 31 / 76 pt at 90 pt and 12 / 77 pt at 75 pt, and every height mismatch came from the `as-is` model |
| Warning | flag a slide **`tight`** (PRV-2) when a box fits at width − 2 pt but not at width − 6 pt | Its fit then rests on the last 4 pt, and you check it in ProPresenter. Over the 142 boxes in the files this fires once (`Psalms 119:100-120` slide 3, 12 digits) |
| If the Mac mini or later data disagrees on the unsafe side | `full-size` numbers | All 4 of its mismatches are on the safe side, but it splits early on 4 of 19 points |

Confidence: `likely`. The values are fitted on the 19 points they are tested on.

Still open: the Mac mini run, and new points with many 3-digit verse numbers in both languages (the window's edges come from them).

## How to rerun

From the worktree or checkout root, with `M` set to the main checkout (the inputs are gitignored there):

```sh
protoc -I spikes/proto -I spikes/pro-generator --decode rv.data.Presentation all.proto \
  < "$M/resources/Generated Bible Test 2.pro" > "$M/local/scratch/s2/test-2.txt"   # same for test, test-copy
python3 spikes/fit/oracle_extract.py "$M/local/scratch/s2/test-2.txt" > "$M/local/oracle/test-2.slides.json"
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift spikes/fit/oracle_compare.swift \
  [--scale 0.58] [--dw 0] [--verbose] \
  "$M"/local/oracle/{test,test-2,test-copy}.slides.json spikes/fit/boxes.json
```

The output prints references, verse numbers and word indexes, never the words. `DEVELOPER_DIR` with Xcode now works on this machine (round 1 needed the Command Line Tools).
