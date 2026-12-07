---
date: 2026-12-07
kind: evidence
---

# ProPresenter `.pro` file format

Whether the app can write a valid Bible-verse presentation in the user's theme. Short answer: yes, structurally `confirmed`. It has not been opened in ProPresenter yet (see [Import test](#import-test)).

All findings come from copies of the user's files (`Test.pro`, `22.02.26.pro`, `Service.pro`, `7.12.25.pro`, `Basic theme/Theme`, `Theme 2`), the app bundle, and the sources at the end.

## Version

| Finding | Confidence |
|---|---|
| The app folder is named `ProPresenter 14.20.03.app`, but that is only the folder name. `Info.plist` says **21.2**, build `352452646`. Sparkle updates the app in place, so the folder name never changed. | `confirmed` |
| Build number = `major<<24 \| minor<<16 \| patch<<8 \| n`, written as a decimal string (`352452646` = `0x15020026`). | `confirmed` |
| Versions after 7.16 are integers: 17, 18, 19, 20, 21, 22 (22.1 in Dec 2026). | `likely` (release notes, third-party dates) |
| One protobuf schema family since 7.0, changing only by additions. Files saved by 18.4, 19.0.1 and 21.2 all decode with the 22.1 schema. | `confirmed` |

## Files and schema

| File | Message |
|---|---|
| `Libraries/<Library>/<name>.pro` | `rv.data.Presentation` (no magic header; first byte `0a`) |
| `Themes/<Theme folder>/Theme` | `rv.data.Template.Document` (`template.proto`): a list of named theme slides |
| `Configuration/Groups` | `rv.data.ProGroupsDocument`: the global group palette |
| `Libraries/LibraryData` | ProPresenter's library index. Never write to it. |

- **Schema:** [greyshirtguy/ProPresenter7-Proto](https://github.com/greyshirtguy/ProPresenter7-Proto) `autogen-proto/`, MIT. CI regenerates it from every release's binary. A copy (22.1, build `369164326`) is in [spikes/proto/](../../spikes/proto/).
- **Validation (`confirmed`):** with `protoc` 29.3, all 6 local files decode with **0 unknown fields** and re-encode **byte-identical**.
- **Decoding:** `propresenter.proto` does not import `template.proto`, so a wrapper is needed. The wrapper is not in `spikes/`; recreate it as `all.proto` (`syntax = "proto3"; package rvall;` plus imports of `propresenter`, `presentation`, `template`, `groups`, `library`, `playlist`, `proworkspace`, and `message Dummy {}`). Then:
  `protoc -I spikes/proto -I <dir of all.proto> --decode rv.data.Presentation all.proto < file.pro`
- Other repos: rubysworld/propresenter-protobuf (TypeScript, **no license**, reference only); Anagaion/ChordPresenter (MIT, ships generated `.pro` files); 2esword/pp7stubs (MIT, outdated).

## Message structure

Field numbers are from the 22.1 schema (`confirmed`).

```
Presentation  1 application_info {platform=MACOS, platform_version, application=PROPRESENTER, application_version{major,minor,patch,build:string}}
              2 uuid  3 name  8 background{color{alpha:1}}  9 chord_chart{platform}
              12 cue_groups (order = group order)  13 cues (flat pool)  14 ccli{}  17 timeline{duration:300}
              (11 arrangements, 15 bible_reference, 24 cue_group_placements: not written by the Bible panel)
CueGroup      1 group : Group   2 cue_identifiers : repeated UUID (order = slide order)
Group         1 uuid  2 name  3 color : Color{red,green,blue,alpha floats 0..1}  4 hotKey{}  5 application_group_identifier
Cue           1 uuid  2 name  5 completion_action_type=LAST  8 hot_key{}  10 actions  12 isEnabled
Action        1 uuid  2 name  3 label{2 text, 3 color}  6 isEnabled  9 type=ACTION_TYPE_PRESENTATION_SLIDE (11)  23 slide
SlideType     2 presentation : PresentationSlide   (1 "template" is reserved/removed)
PresentationSlide  1 base_slide : Slide  2 notes  4 chord_chart
Slide         1 elements  5 background_color  6 size{width,height}  7 uuid
Slide.Element 1 element : Graphics.Element  4 info  9 text_scroller
Graphics.Element  1 uuid  2 name (text box name)  3 bounds{origin{x,y}, size{width,height}}  13 text  (+ opacity, fill, stroke, shadow...)
Graphics.Text 3 attributes  5 rtf_data (bytes)  6 vertical_alignment  7 scale_behavior  8 margins  9 is_superscript_standardized
Text.Attributes 1 font{name,size,family...}  2 capitalization  3 text_solid_fill  6 paragraph_style  7 kerning  13 custom_attributes
```

| Finding | Confidence |
|---|---|
| UUIDs are uppercase v4 strings in `UUID{string}`. Every presentation, group, cue, action, slide and element needs a fresh one. | `confirmed` |
| Cues belong to a group only through `cue_identifiers`. | `confirmed` |
| proto3 has no required fields. The generator writes the same top-level set as ProPresenter: `application_info, uuid, name, background, chord_chart, cue_groups, cues, ccli, timeline`. | `confirmed` |
| **Group name and color:** `cue_groups[i].group.name` and `.group.color` (RGBA floats). The Bible panel names each group by the reference (`Притчи 9:1-6`) and gives it no color; the color appears once the user colors it. | `confirmed` |
| **Slide label:** `actions[0].label.text`. The Bible panel sets it to the slide's own reference (`Притчи 9:3`). | `confirmed` |
| `application_group_identifier` appears when a group is colored. It is not in `Configuration/Groups`, and groups with the same name can share it. Optional; the generator omits it. | `unverified` (meaning) |

## Slides and theme slides

| Finding | Confidence |
|---|---|
| A slide does not reference its theme. A Bible slide is a **deep copy of the theme slide's `base_slide`**. | `confirmed` (field diff of `Test.pro` against `Basic theme/Theme`) |
| The copy differs only in: new element and slide UUIDs, new `rtf_data`, and no `custom_attributes`. Frames, fonts, shadows, fills, `info`, `text_scroller` and size are identical. | `confirmed` |
| Later theme edits don't reach existing presentations; applying a theme again copies it again. | `likely` |
| Text box names sit in `Graphics.Element.name`. They are optional: the older `Theme 2` (18.4) has the same boxes without names. | `confirmed` |

### Text boxes in `Basic theme/Theme` (21.2, 16 theme slides)

Canvas 1920×1080, `HelveticaNeue`, white, shadow 315°/5/5 at 0.75, margins 0, **`scale_behavior` NONE on every box** (`confirmed`).

| Theme slide | Box | origin x, y | size w × h | pt | align / v-align |
|---|---|---|---|---|---|
| `BibleVerses Regular` (`41C26D17-…`) | `bibleVerse` | 46.8, 54.8 | 1826.44 × 676.33 | 90 | left / top |
| | `Reference` | 46.8, 695.7 | 1826.44 × 143.67 | 80 | right / middle |
| `BibleVerses ReferenceOnTop` (`53692A79-…`) | `Reference` | 46.8, 58.2 | 1826.44 × 143.67 | 80 | left / middle |
| | `bibleVerse` | 46.8, 201.9 | 1826.44 × 832.79 | 90 | left / top |
| `BibleVerses Double Lang` (`A56D4512-…`) | `bibleVerse_main` | 28.8, 22.4 | 1862.4 × 457.56 | 75 | left / top |
| | `reference_main` | 28.8, 459.5 | 1826.44 × 102.31 | 65 | right / middle |
| | `bibleVerse_de` | 28.8, 540 | 1862.4 × 457.56 | 75 | left / top |
| | `reference_de` | 28.8, 977.1 | 1826.44 × 102.31 | 65 | right / middle |
| `Yellow` | `Reference`, `bibleVerse` | like Regular (verse h 655.6) | | 80 / 90 | |

Other slides (`BibleVerse4Live`, lyrics with `MainLang` / `SecondaryLang`) are for live use and songs. Box names differ per theme slide, so the app must map boxes per theme slide, not hard-code one pair.

## How ProPresenter maps translations to boxes

Read from `com.renewedvision.propresenter` prefs (only the Bible keys; the plist also holds passwords and is never copied into the repo).

| Key | Value |
|---|---|
| `bibleTemplateSelection` | theme file `Basic theme/Theme` + slide UUID of `BibleVerses Double Lang` |
| `BibleSearchTranslations[0]` | `Russian Synodal Translation` → `bibleVerse_main` / `reference_main` |
| `BibleSearchTranslations[1]` | `21st Century King James Version` → `bibleVerse_de` / `reference_de` |
| per translation | `scriptureTextBoxName` + `…UUID`, `referenceTextBoxName` + `…UUID`, `isReferenceCombinedWithVerse = false` |
| other | `bibleReferenceSlideBreakOnVerse = 1`, `bibleReferenceDisplayVerseNumbers = 1`, `bibleReferenceDisplayOption = 2`, `bibleImportingLibraryName = Другое` |

- ProPresenter maps boxes **by name and UUID, per translation** (`confirmed`). The app can use the same model (theme file → theme slide → box per role and language) and read these keys for defaults.
- With several translations ProPresenter always breaks on each verse (string `BIBLE_SETTINGS_FORCE_BREAK_ON_NEW_VERSE_ALERT_info`) (`confirmed`).
- With `Break on New Verse` off, it fills the box and **splits mid-verse** (`Числа 7:12-14` in `Test.pro`) (`confirmed`).

## RTF

| Finding | Confidence |
|---|---|
| Text is Cocoa RTF in `rtf_data`. `attributes` repeats the default font and paragraph style. | `confirmed` |
| Header: `{\rtf1\ansi\ansicpg1252\cocoartf2908 \cocoatextscaling0\cocoaplatform0{\fonttbl\f0\fnil\fcharset0 HelveticaNeue;}`, a color table, `\deftab1680`, `\pard…\partightenfactor0`, then the run `\f0\fs150 \cf2 `. | `confirmed` |
| `\fsN` is half-points (`\fs150` = 75 pt = `font.size`). | `confirmed` |
| Verse numbers: `\super N\nosupersub `. Non-ASCII: `\uc0\uNNNN ` (signed 16-bit, surrogate pairs above U+FFFF). Line break: `\` + newline. Reference boxes add `\qr`. | `confirmed` |
| Older files (`7.12.25.pro`) put the reference in the verse box as a second right-aligned paragraph, which matches `isReferenceCombinedWithVerse`. | `likely` |

## Fit check

- **Inputs** (all in the theme slide): `bounds.size` (canvas units = pt at 1920×1080), `margins`, font name and size, `paragraph_style` (`line_height_multiple` 1, `line_spacing`, `paragraph_spacing`), `capitalization`, `kerning`, `vertical_alignment`, `scale_behavior`, `is_superscript_standardized: true`.
- **`scale_behavior` NONE:** text overflows; ProPresenter never shrinks it (`confirmed` for this theme).
- **Model:** lay the RTF out with AppKit `NSLayoutManager`, container width = box width, `lineFragmentPadding = 0`, **superscript removed** (standardized superscript adds no line height), and compare `usedRect.height` with the box height.
- **One validated data point** (`likely`; n = 1): in `Test.pro`, ProPresenter's slide 1 of `Числа 7:12-14` measures 645.1 pt (6 lines × ~107.5) in a 676.3 box, so it fits. Adding the first word of its slide 2 gives 752.6 pt (7 lines), an overflow. ProPresenter splits exactly there. Measured *with* superscript it gives 729 pt, a false overflow. HelveticaNeue 90 has a default line height of 108. Not yet checked: two-language boxes, other fonts.
- **Code:** [spikes/fit/](../../spikes/fit/): `measure.swift`, [measure2.swift](../../spikes/fit/measure2.swift) and [measure3.swift](../../spikes/fit/measure3.swift) take a path to [boxes.json](../../spikes/fit/boxes.json) (box size + RTF from `Test.pro`) as the first argument.
- **Consequence:** an exact fit check wants macOS AppKit/CoreText. A browser `measureText` would be approximate and needs a safety margin.

## Import paths

From the 21.2 `Info.plist` document types and menu strings; none tried yet.

| Path | What it does | Confidence |
|---|---|---|
| `File ▸ Import ▸ File…` | Imports `.pro`, `.proBundle`, legacy `.pro6`/`.pro5`/`.pro4`; asks for a Library and optional Playlist. **Recommended.** | `likely` |
| Drag-and-drop / double-click | `.pro` is registered as `com.renewedvision.pro.presentation`. | `likely` |
| Write into `Libraries/<Library>/` | Libraries are folders, but `LibraryData` is an index and ProPresenter may be running. Against project rules; not for v1. | `unverified` |
| `.proBundle` / `.proPlaylist` | Zipped presentation with media / playlist bundle. Only needed for media or a later "service" playlist. | `likely` |
| Text import (`Import ▸ Text from Clipboard…`, .txt/.rtf/.docx) | Splits by paragraph or line break into one text box per slide. No separate reference box, no two languages, no group colors; arbitrary group names unknown. | `unverified` |
| PowerPoint import | Ignores themes and groups. Not suitable. | `likely` |
| Network API | The community `proApiV1*.proto` has no endpoint that creates or imports a presentation. Only useful to focus or trigger after import. | `likely` |

## Generated test file

[spikes/pro-generator/make_test_pro.py](../../spikes/pro-generator/make_test_pro.py) (stdlib Python + [txtfmt.py](../../spikes/pro-generator/txtfmt.py)) copies theme slides as ProPresenter does, swaps `rtf_data`, builds one cue per slide and one colored group per reference. [summarize_pro.py](../../spikes/pro-generator/summarize_pro.py) prints boxes and text of a decoded file.

To regenerate `Generated Bible Test.pro`:
1. Decode a **copy** of the theme: `protoc -I spikes/proto -I <wrapper dir> --decode rv.data.Template.Document all.proto < Theme > theme.txt`.
2. Write `spec.json`: `{"name", "groups": [{"name", "color": [r,g,b,a], "theme_slide": "BibleVerses Regular", "slides": [{"label", "boxes": {"bibleVerse": [[16, "text"]], "Reference": "text"}}]}]}`.
3. `python3 spikes/pro-generator/make_test_pro.py theme.txt spec.json out.txt` (positional arguments, no hardcoded paths).
4. `protoc -I spikes/proto -I <wrapper dir> --encode rv.data.Presentation all.proto < out.txt > "Generated Bible Test.pro"`. The script's docstring still says `-I proto_autogen -I work`; use the paths above instead.
5. The script hardcodes `application_version` 21.2 / `352452646` and `platform_version` 27.2.1; change them when the installed version changes.

The first run had two groups: `Иоанна 3:16-17` (blue, `BibleVerses Regular`, 2 slides) and `Псалом 22:1-2` (magenta, `BibleVerses Double Lang`, 2 slides, RU + KJV). Verse text was typed from memory, for testing only.

Checks passed (`confirmed`): `protoc --decode_raw`; schema decode with 0 unknown fields; every RTF blob parses with macOS `textutil`; the field paths of each cue and of the top level match ProPresenter's own Bible output for both layouts; the header bytes match 21.2's.

### Import test

Not done yet; about 2 minutes, reversible.
- [ ] Optional: Library sidebar `+` ▸ `New Library`, named `Import Test`.
- [ ] `File ▸ Import ▸ File…`, pick `Generated Bible Test.pro` (⌘⇧G to paste a path), choose the library, no playlist, `Import`.
- [ ] Two groups with their names and colors, 2 slides each.
- [ ] Group 1 looks like `BibleVerses Regular`: superscript 16/17 top-left, reference right-aligned below.
- [ ] Group 2 looks like `BibleVerses Double Lang`: Russian on top, English below, each with its reference.
- [ ] Group color can be changed; text can be edited; the presentation saves and reopens.
- [ ] No warning dialog, font problem or crash.
- [ ] Optional: drag the file from Finder onto the library.
- [ ] Clean up: delete the presentation or the `Import Test` library.

## Risks

| Risk | Mitigation |
|---|---|
| ProPresenter may check more on import than protobuf parsing (name clashes, thumbnails). | The import test. |
| Schema drift: fields are added each release. | Copy theme slide bytes as-is, keep unknown fields, regenerate from greyshirtguy when updating. |
| RTF fidelity: the spike keeps one font run. Themes with several runs, colors, `\expnd` or line spacing need a real RTF writer. | `NSAttributedString` → RTF gives Cocoa-identical output. |
| The fit check needs the theme's fonts installed on the Mac mini. | Warn when `NSFont(name:)` fails. |
| A newer `application_info` stamp than the installed app may warn (older stamps load fine: 21.2 opens 19.0.1 files). | Stamp the installed version, read from the app's `Info.plist`. |
| Writing into `~/Documents/ProPresenter` while it runs. | Use the import dialog only. |

Sources: [greyshirtguy/ProPresenter7-Proto](https://github.com/greyshirtguy/ProPresenter7-Proto), [release notes](https://renewedvision.com/propresenter/release-notes), [download page](https://renewedvision.com/propresenter/download), [importing plain text](https://support.renewedvision.com/hc/en-us/articles/360011789393-How-do-I-import-plain-text-files-into-ProPresenter) (login-walled; search snippet), [Anagaion/ChordPresenter](https://github.com/Anagaion/ChordPresenter), [rubysworld/propresenter-protobuf](https://github.com/rubysworld/propresenter-protobuf).
