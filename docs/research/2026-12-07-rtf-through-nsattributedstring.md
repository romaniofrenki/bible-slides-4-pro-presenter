---
date: 2026-12-07
kind: evidence
---

# RTF through NSAttributedString (spike S4)

Can the app build a slide's text as an `NSAttributedString` and let Cocoa write the RTF, so that it matches what ProPresenter writes for the same slide? Short answer: **yes, byte for byte.** For all 254 boxes ProPresenter wrote in the user's reference presentations, a string rebuilt from only the plain text and the verse numbers gives RTF identical to ProPresenter's. It reads back to equal attributes and measures the same. **The S4 gate passes.** How the text looks on screen is left to the phase 1 import check.

Evidence: [spikes/rtf/rtf_spike.swift](../../spikes/rtf/rtf_spike.swift), run on macOS 27.2 (Cocoa RTF version `\cocoartf2908`, the same as ProPresenter 21.2 writes here) over the boxes of three decoded reference presentations (the S2 oracle files, made by [oracle_extract.py](../../spikes/fit/oracle_extract.py)) and a decoded copy of `Basic theme/Theme`. The reference files hold KJ21 text; this note quotes none of it.

## The recipe

What the writer does for one text box (verse or reference), taken from the theme box's `attributes`:

```swift
let p = NSMutableParagraphStyle()
p.alignment = .left                    // .right where the theme box says ALIGNMENT_RIGHT
p.tabStops = []                        // the default style has 12 stops; Cocoa would write \tx560\tx1120…
p.defaultTabInterval = 84              // theme default_tab_interval
p.tighteningFactorForTruncation = 0
let base: [NSAttributedString.Key: Any] = [
    .font: NSFont(name: "HelveticaNeue", size: 90)!,           // theme font.name, font.size
    .foregroundColor: NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1),  // theme text_solid_fill, sRGB
    .paragraphStyle: p,
]
// A verse number: the same attributes plus NSSuperScript = 1. Full font size, no baselineOffset.
let number = base.merging([NSAttributedString.Key("NSSuperScript"): 1]) { $1 }
// RTF: no document attributes at all.
let data = try s.data(from: NSRange(location: 0, length: s.length),
                      documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf])
```

Cocoa then writes RTF in exactly ProPresenter's form. For a made-up two-verse string `1Hello there. 2Пример` at 90 pt:

```
{\rtf1\ansi\ansicpg1252\cocoartf2908
\cocoatextscaling0\cocoaplatform0{\fonttbl\f0\fnil\fcharset0 HelveticaNeue;}
{\colortbl;\red255\green255\blue255;\red255\green255\blue255;}
{\*\expandedcolortbl;;\cssrgb\c100000\c100000\c100000;}
\deftab1680
\pard\pardeftab1680\pardirnatural\partightenfactor0

\f0\fs180 \cf2 \super 1\nosupersub Hello there. \super 2\nosupersub \uc0ၕ ႈ ႀ ႄ ၷ ႈ }
```

| Finding | Confidence |
|---|---|
| The recipe above gives byte-identical RTF for every box checked (table below) | `confirmed` |
| The verse number is `NSSuperScript = 1` at the **full** font size, with no `baselineOffset`. Cocoa writes it as `\super N\nosupersub `. A smaller font on the number would add a second `\fs` and break the match; the smaller look is ProPresenter's own drawing (`is_superscript_standardized: true` in the theme) | `confirmed` |
| The string has no space between a verse number and its text; the space between verses ends the previous verse's run (`…text. ` `2` `Next…`) | `confirmed` |
| At a mid-verse cut the next slide never starts with a space (18 of 18 cuts). Whether slide n keeps a trailing space varies: 9 of the 10 RU cuts keep it, none of the 8 EN cuts do. A trailing space adds no line, so this doesn't matter for fit; the writer writes the string as the splitter gives it | `confirmed` (counts); `likely` (no effect) |
| `\deftab1680` and `\pardeftab1680` both come from the paragraph style's `defaultTabInterval` 84. Passing it as a document attribute too is harmless for text but adds a `\deftab1680` line to an **empty** string, which ProPresenter doesn't write; so pass no document attributes | `confirmed` |
| `.left` and `.natural` write the same bytes (no `\ql`), and both read back as `.left`. Use `.left`, so the in-memory string equals what ProPresenter's RTF reads as (A = B below). `.right` writes `\qr` | `confirmed` |
| The color must be sRGB (`NSColor(srgbRed:…)`) to get `\cssrgb` in `\expandedcolortbl`. The first `\colortbl` entry (white) is Cocoa's own and always present | `confirmed` |
| Copying the style instead from the theme box's placeholder RTF (read its `rtf_data`, take the attributes at index 0) also gives byte-identical RTF for all 212 non-empty boxes. Either source works; the theme's `attributes` message is the simpler one to map | `confirmed` |
| The header (`\cocoartf2908`, `\cocoatextscaling0`, `\cocoaplatform0`) is Cocoa's, not ours. It matches today because this Mac and ProPresenter 21.2 use the same Cocoa. Another macOS may write another `\cocoartf` number; that ProPresenter accepts it is expected, since it reads RTF through Cocoa too | `confirmed` (same here); `unverified` (other macOS) |

## Boxes checked

All boxes ProPresenter wrote itself in the three reference files, each counted once (the later save repeats three groups). Excluded: the two groups we generated in the first file (`Иоанна 3:16-17`, `Псалом 22:1-2`), which S1 already compared. Theme slides: `BibleVerses Regular` (90 / 80 pt) and `BibleVerses Double Lang` (75 / 65 pt).

- **byte-identical:** our RTF equals ProPresenter's `rtf_data`.
- **read-back equal (A = C):** ProPresenter's RTF and ours, read with Cocoa, are equal strings with equal attributes on every run.
- **in-memory equal (A = B):** the string the recipe builds already equals ProPresenter's RTF read back, so the fit check can measure it without a round trip.
- **same height:** height and line count under the S2 model ([spikes/fit/oracle_compare.swift](../../spikes/fit/oracle_compare.swift): container width = box width, `lineFragmentPadding` 0, height = `usedRect`), for each superscript treatment: as-is, full size, and removed at 0.74 and 0.58 × size.

| pt | Language | Box | Boxes | Byte-identical | Read-back equal | In-memory equal | Same height and lines |
|---|---|---|---|---|---|---|---|
| 90 | RU | verse | 37 | 37 | 37 | 37 | 37 |
| 90 | EN | verse | 10 | 10 | 10 | 10 | 10 |
| 80 | RU | reference (`\qr`) | 37 | 37 | 37 | 37 | 37 |
| 80 | EN | reference (`\qr`) | 10 | 10 | 10 | 10 | 10 |
| 75 | RU | verse | 40 | 40 | 40 | 40 | 40 |
| 75 | EN | verse | 19 | 19 | 19 | 19 | 19 |
| 65 | RU | reference (`\qr`) | 40 | 40 | 40 | 40 | 40 |
| 65 | EN | reference (`\qr`) | 19 | 19 | 19 | 19 | 19 |
| 75 | — | empty verse slot | 21 | 21 | 21 | 21 | 21 |
| 65 | — | empty reference slot | 21 | 21 | 21 | 21 | 21 |
| | | **total** | **254** | **254** | **254** | **254** | **254** |

The 106 verse boxes cover: 2 with no verse number (second part of a cut verse), 87 with one, 6 with two and 11 with three or more (joined verses); the widest number has 1 digit in 34, 2 in 42 and 3 in 28 (`Псалтирь 118:100-120`, `Psalms 119:100-120`).

**Remaining differences: none.** No header or body byte differs. Since the bytes are equal, equal heights follow; the measurement confirms it.

**Not covered by these files:** line breaks inside a box, quotation marks and dashes (the RU and EN text here uses only `--` and ASCII), and fonts other than `HelveticaNeue`. The character table below covers how Cocoa writes them; that ProPresenter writes them the same way rests on the S1 en dash (`likely`).

## Characters Cocoa writes as `\'xx`

`\ansicpg1252`: a character that has a code in Windows-1252 is written as `\'xx`; any other non-ASCII character as `\uc0\uN ` (signed 16-bit, a surrogate pair above U+FFFF). From the spike, for text set with the recipe:

| Character | Code point | Cocoa writes |
|---|---|---|
| em dash `—` | U+2014 | `\'97` |
| en dash `–` | U+2013 | `\'96` (the S1 rewrite) |
| `«` / `»` | U+00AB / U+00BB | `\'ab` / `\'bb` |
| ellipsis `…` | U+2026 | `\'85` |
| `“` / `”` | U+201C / U+201D | `\'93` / `\'94` |
| `‘` / `’` | U+2018 / U+2019 | `\'91` / `\'92` |
| `„` | U+201E | `\'84` |
| no-break space | U+00A0 | `\'a0` |
| `é` | U+00E9 | `\'e9` |
| `№` | U+2116 | `\uc0葰 ` |
| `ё` / `Ё` | U+0451 / U+0401 | `\uc0ᄅ ` / `\uc0ဥ ` |
| all other Cyrillic | U+0410–U+044F | `\uc0\uN ` (`\uc0` once per run) |
| emoji 😀 | U+1F600 | `\uc0唵7 嚃2 ` |
| `'`, `-`, `--`, tab | ASCII | as is |
| `\`, `{`, `}` | ASCII | `\\`, `\{`, `\}` |
| paragraph break `\n` | U+000A | `\` + newline |
| line separator | U+2028 | `\uc0舲 ` |

All `confirmed` for Cocoa. Writing through `NSAttributedString` makes these automatic; a hand-made writer would have to reproduce the table.

## The empty slot

A slot with no text (reference mode "none", or a language with no verse) is written as the **empty attributed string**. Cocoa writes:

```
{\rtf1\ansi\ansicpg1252\cocoartf2908
\cocoatextscaling0\cocoaplatform0{\fonttbl}
{\colortbl;\red255\green255\blue255;}
{\*\expandedcolortbl;;}
}
```

| Finding | Confidence |
|---|---|
| ProPresenter writes exactly these bytes for its own empty slots: the 21 `bibleVerse_de` and 21 `reference_de` boxes of `Псалтирь 118:100-120` in `BibleVerses Double Lang`, where the English slot has no text. No font, no `\pard`, no `\fs` | `confirmed` (42 boxes, byte-identical) |
| RTF can't carry a style without a character: attributes belong to characters, so an empty string has none. The box keeps its font and paragraph style in the element's `attributes` message (copied from the theme box, as for every slot) | `confirmed` (from the files) |
| One space with the box style would carry the font into the RTF (`\f0\fs150 \cf2  }`), but ProPresenter doesn't do that; don't | `confirmed` (Cocoa output); the effect in ProPresenter `unverified` |
| The theme's own boxes are never empty: they hold placeholder words (`bibleVerse`, `Reference`) in the box style | `confirmed` |
| Measured with the S2 model, the empty RTF gives 0 lines but `usedRect` 14 pt (Cocoa's default 12 pt Helvetica line, as there is no font). The fit check should skip empty slots, not measure them | `confirmed` |

## What the RTF carries and what `attributes` carries

The theme box's `Graphics.Text.attributes` and the RTF overlap. The Bible boxes of `Basic theme/Theme` set font, size, white fill, alignment, `line_height_multiple: 1` and `default_tab_interval: 84`, nothing else.

| Property | In RTF | In `attributes` | Writer |
|---|---|---|---|
| Font name and size | `\fonttbl`, `\fsN` (half-points) | `font` | from the theme box, into the string |
| Text color | `\colortbl`, `\cfN` | `text_solid_fill` | from the theme box, into the string |
| Alignment | `\qr`, `\qc` (none for left) | `paragraph_style.alignment` | into the string |
| Default tab interval | `\deftab`, `\pardeftab` | `paragraph_style.default_tab_interval` | into the string |
| Verse-number superscript | `\super N\nosupersub ` | — | into the string (`NSSuperScript`) |
| Line height multiple | `\slN\slmult1` (only when not 1) | `paragraph_style.line_height_multiple` | into the string if a theme box sets it (`NSParagraphStyle.lineHeightMultiple`) |
| Kerning, ligatures | `\kerning1\expnd…\expndtw…`, `\CocoaLigature0` (only when set) | `kerning`, `ligature_style` | into the string if a theme box sets them (`NSKern`, `NSLigature`) |
| Capitalization (`ALL_CAPS`) | **not in RTF** (the placeholder text stays lower case) | `capitalization`, `custom_attributes` ranges | not needed: lives in `attributes`, copied with the slide |
| Text shadow, stroke, fill of the box | **not in RTF** | `Graphics.Text.shadow`, element `stroke`, `fill` | not needed: copied with the slide |
| Vertical alignment, margins, scale behavior | **not in RTF** | `vertical_alignment`, `margins`, `scale_behavior` | not needed: copied with the slide |

| Finding | Confidence |
|---|---|
| ProPresenter's RTF in the reference files carries only `NSFont`, `NSColor`, `NSParagraphStyle` and `NSSuperScript`. No kerning, ligature, shadow, expansion or baseline attribute | `confirmed` (254 boxes) |
| The lyrics boxes of the same theme show that kerning (`kerning: -3` → `\expnd-12\expndtw-60`, read as `NSKern -3`), `ligature_style: NONE` (`\CocoaLigature0`) and `line_height_multiple` 1.8 (`\sl432\slmult1`) **are** written into RTF when set, while `CAPITALIZATION_ALL_CAPS` is not | `confirmed` (theme decode) |
| Which one ProPresenter uses when RTF and `attributes` disagree is not known; the writer keeps them in agreement by taking both from the same theme box | `unverified` |
| The theme's proto alignment enum is not AppKit's: `ALIGNMENT_LEFT = 0, RIGHT = 1, CENTER = 2, JUSTIFIED = 3, NATURAL = 4`. Map it by name (`RIGHT` → `.right`), not by raw value | `confirmed` (`graphicsData.proto`) |

## Gate verdict

**S4 passes:** 254 of 254 boxes give equal heights and line counts, because the RTF is byte-identical. No correction is needed. How the text looks in ProPresenter is not tested here; it is left to the phase 1 import check. Since the bytes are ProPresenter's own, a difference there is not expected (`likely`).

## How to rerun

```sh
protoc -I spikes/proto -I spikes/pro-generator --decode rv.data.Template.Document all.proto < theme-copy > theme.txt
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift spikes/rtf/rtf_spike.swift \
  --theme theme.txt --out local/scratch/s4/diffs local/oracle/*.slides.json
```

`theme-copy` is a copy of `~/Documents/ProPresenter/Themes/Basic theme/Theme` in `local/scratch/`; `--theme` is optional. The `*.slides.json` files come from [oracle_extract.py](../../spikes/fit/oracle_extract.py) as in the [S2 note](2026-12-07-import-and-fit-tests.md#how-to-rerun). `--out` writes ProPresenter's and our RTF for any box whose bytes differ (none in this run); it holds verse text, so keep it under `local/`. The script prints one line per box (reference, box, counts and heights, no text), the summary table, the character table and the empty-string RTF. `DEVELOPER_DIR` works on this machine now.
