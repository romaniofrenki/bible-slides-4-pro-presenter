# ProPresenter `.pro` and theme file formats: research report

Date: 2026-12-07. Scope: the presentation (`.pro`) and theme file formats, and whether we can generate valid Bible-verse presentations ourselves.

**Bottom line (high confidence):** yes. Presentations and themes are plain Protocol Buffers messages, and an actively maintained community schema (MIT) matches the user's files exactly. All 6 local files decode with **zero unknown fields** and re-encode to **byte-identical** files. ProPresenter's own Bible panel builds slides by copying a theme slide verbatim, generating fresh UUIDs and swapping in the RTF text. A stdlib-only prototype does the same and produced a `.pro` with 2 colored, reference-named groups. Its structure matches ProPresenter's own output key-for-key. **It has not been imported into ProPresenter yet** (that was not allowed). See section 8 for the test steps.

Scratchpad root used below: `/private/tmp/claude-508/-Users-roman-franko-Documents-side-projects-bible-verses-4-pro-presenter/b0c2167c-bb8a-4ddc-bd94-8b80a6083958/scratchpad/pro_research/`. The scratchpad is temporary, so copy anything worth keeping before it is cleaned.

---

## 1. Version naming: "ProPresenter 14.20.03" is really ProPresenter 21.2

| Evidence | Value |
|---|---|
| `Contents/Info.plist` `CFBundleShortVersionString` | **21.2** |
| `CFBundleVersion` | 352452646 = `0x15020026` (bytes: 21 · 2 · 0 · build 0x26) |
| Running process | `/Users/roman.franko/Applications/ProPresenter 14.20.03.app/Contents/MacOS/ProPresenter` |
| Finder "date added" | 2025-08-03. Sparkle updated it in place (`SUFeedURL https://api.renewedvision.com/v1/pro/upgrade`), so the folder name stayed the same. |

- "14.20.03" is **not a ProPresenter version**. It is only the name of the `.app` folder. The real version is **21.2 (build 352452646)**.
- Naming history: Renewed Vision shipped 7.0 to 7.16.x as "ProPresenter 7". From version 17 (when subscriptions started) they dropped the "7" and moved to integer major versions: 17, 18, 19, 20 (about Sep 2025), 21 (21.3 about Mar 2026, 21.4 about Jun 2026), and 22 / 22.1 (Nov/Dec 2026). The steps go up one at a time; they are not year numbers. (Sources: renewedvision.com release notes and download page; third-party archive dates are medium confidence.)
- The format has the **same protobuf schema family since 7.0**, and changes are additive. Local evidence: `7.12.25.pro` was saved by **19.0.1** (build 318767361 = `0x13000101`), `Theme 2` by **18.4**, and `Test.pro` and `Theme` by **21.2**. All of them decode cleanly with the 22.1 schema.
- Build-number encoding (useful for the `application_info` header): `build = major<<24 | minor<<16 | patch<<8 | n`, written as a decimal string.

## 2. Files on disk (read-only; copies are in `pro_research/orig/`)

| Path | Proto message | Notes |
|---|---|---|
| `~/Documents/ProPresenter/Libraries/<Library>/<name>.pro` | `rv.data.Presentation` | One file per presentation. There is no magic header: the first byte is `0a` (field 1, application_info). |
| `~/Documents/ProPresenter/Themes/<Theme folder>/Theme`, `Theme 2` | `rv.data.Template.Document` (from `template.proto`) | A theme folder can hold several theme documents. Each document is a list of named theme slides. |
| `~/Documents/ProPresenter/Configuration/Groups` | `rv.data.ProGroupsDocument` | Global group palette (Verse, Chorus, ...). 26 entries. |
| `~/Documents/ProPresenter/Libraries/LibraryData` | library index (`rv.data.Library*`) | ProPresenter's cache of the library tree. **Never write to it.** |
| `~/Library/Preferences/com.renewedvision.propresenter.plist` | plist | Bible panel settings (section 4.3). |
| `~/Library/Application Support/RenewedVision/RVBibles/v2/*.rvbible` | zip archives | Installed Bibles: `rst-ru.rvbible`, `kjv21-en.rvbible`. This is outside this report's scope; it is noted for the Bible-source research. |

Presentations that contain Bible slides (found with `grep -a bibleVerse`): `Libraries/Другое/Test.pro`, `7.12.25.pro`, `22.02.26.pro`, `Service.pro`. **`Test.pro` (saved by 21.2) is a clean sample of the Bible panel's output** in both single-language and two-language layouts, with colored groups. It looks like the session from the user's screen recording.

## 3. `.pro` structure: field numbers (schema: greyshirtguy autogen-proto 22.1, validated locally)

```
rv.data.Presentation
  1  application_info : ApplicationInfo {1 platform=PLATFORM_MACOS(1), 2 platform_version{1,2,3}, 3 application=APPLICATION_PROPRESENTER(1), 4 application_version{1 major,2 minor,3 patch,4 build:string}}
  2  uuid             : UUID {1 string}            # uppercase UUID string, e.g. "09E32071-FE55-..."
  3  name             : string                     # presentation name ("Test")
  8  background       : Background {color{alpha:1}}
  9  chord_chart      : URL {platform: PLATFORM_MACOS}
 11  arrangements     : repeated Arrangement       # optional; Bible output has none
 12  cue_groups       : repeated CueGroup          # ORDER = group order in the UI
 13  cues             : repeated Cue               # flat pool of slides, referenced by UUID
 14  ccli             : CCLI {}                    # empty
 15  bible_reference  : BibleReference             # optional; NOT set by the Bible panel in local files
 17  timeline         : Timeline {duration: 300}
 24  cue_group_placements                          # optional, unused here

CueGroup            1 group : Group,  2 cue_identifiers : repeated UUID   (order = slide order inside the group)
Group               1 uuid, 2 name, 3 color : Color, 4 hotKey : HotKey{}, 5 application_group_identifier : UUID, 6 application_group_name
Color               1 red, 2 green, 3 blue, 4 alpha   (float 0..1)
Cue                 1 uuid, 2 name, 5 completion_action_type (=COMPLETION_ACTION_TYPE_LAST), 8 hot_key{}, 10 actions, 12 isEnabled
Action              1 uuid, 2 name, 3 label : Label{2 text, 3 color}, 6 isEnabled, 9 type (ACTION_TYPE_PRESENTATION_SLIDE = 11), 23 slide : SlideType
SlideType           2 presentation : PresentationSlide        (field 1 "template" is RESERVED/removed)
PresentationSlide   1 base_slide : Slide, 2 notes, 4 chord_chart{platform}
Slide               1 elements : repeated Slide.Element, 5 background_color, 6 size{1 width,2 height}, 7 uuid
Slide.Element       1 element : Graphics.Element, 4 info (=3), 9 text_scroller
Graphics.Element    1 uuid, 2 name (text box name!), 3 bounds : Rect{1 origin{x,y}, 2 size{width,height}}, 5 opacity,
                    8 path, 9 fill, 10 stroke, 11 shadow, 12 feather, 13 text : Graphics.Text, 14 text_line_mask, 16 hidden
Graphics.Text       3 attributes, 4 shadow, 5 rtf_data (bytes), 6 vertical_alignment, 7 scale_behavior, 8 margins : EdgeInsets{left,right,top,bottom},
                    9 is_superscript_standardized, 10 transform, 11 transformDelimiter, 12 chord_pro
Text.Attributes     1 font : Font{1 name, 2 size, 4 italic, 8 bold, 9 family, 10 face}, 2 capitalization, 3 text_solid_fill : Color,
                    6 paragraph_style{1 alignment, 5 line_height_multiple, 8 line_spacing, 9 paragraph_spacing, 10 paragraph_spacing_before, 12 default_tab_interval ...},
                    7 kerning, 13 custom_attributes (theme-only; ProPresenter drops them in generated slides)
```

### Answers to the specific sub-questions
- **Group name and color** live in `cue_groups[i].group.name` and `cue_groups[i].group.color` (RGBA floats). Decoded from `Test.pro`:
  ```
  cue_groups {
    group {
      uuid { string: "5422A1E2-C399-4168-AE6F-7ED1DEFE6152" }
      name: "Притчи 9:1-6"
      color { red: 0.8 green: 0.160784319 blue: 0.545098066 alpha: 1 }
      hotKey { }
      application_group_identifier { string: "FDA681EB-B38D-48D8-A85C-45451D19AEF6" }
    }
    cue_identifiers { string: "56CD85DE-..." }   # one per slide, in order
    ...
  }
  ```
  The Bible panel creates groups **named by the reference and without a color** (see `Service.pro`, "К Ефесянам 4:25-32", and `7.12.25.pro`, "От Луки 15:11-12"). The color appears after the user colors the group. When that happens, ProPresenter also writes an `application_group_identifier`. That UUID is **not** in the global `Configuration/Groups`. In `22.02.26.pro`, two groups called "Bible Verse" share the same identifier, so it seems to mark "same logical group". It is optional: groups without it load fine. (Medium confidence on its meaning.)
- **Each slide has a label**: `actions[0].label.text`. The Bible panel sets it to the verse reference of that slide ("Притчи 9:3").
- **How slides reference a theme: they don't (high confidence).** `SlideType.template` (field 1) is reserved/removed, and `TemplateIdentification` is used only by Messages. A generated Bible slide is a **deep copy of the theme slide's `base_slide`**. In a field-by-field diff between `Test.pro` and `Themes/Basic theme/Theme`, the only differences are new element UUIDs, a new RTF body, and the removal of `custom_attributes`. Frames, fonts, shadows, fills, `info`, `text_scroller` and slide size are identical. As a result, later edits to the theme do not propagate to existing presentations. ProPresenter's "apply theme" operation re-copies the theme.
- **Text box names** are in `Graphics.Element.name` (field 2) inside the theme slide, for example `name: "bibleVerse"` and `name: "Reference"`. The names are optional: in the older `Theme 2` (v18.4) the same Bible boxes have no name.
- **UUIDs** are uppercase v4 strings wrapped in `UUID{string}`. New UUIDs are needed for the presentation, each group, cue, action, slide and element. Cues are linked to groups only through `cue_identifiers`.
- **Required fields**: proto3 has no required fields. Our generator writes exactly the top-level set ProPresenter writes: `application_info, uuid, name, background, chord_chart, cue_groups, cues, ccli, timeline`.

## 4. The user's Bible theme (decoded)

### 4.1 `~/Documents/ProPresenter/Themes/Basic theme/Theme` (saved by 21.2; 16 theme slides)
Canvas is 1920×1080 everywhere. Font is HelveticaNeue (family "Helvetica Neue"), white fill, shadow 315°/5/5 at 0.75. Margins are all 0 and **`scale_behavior` is NONE (no auto-shrink) on every box**.

| Theme slide (slide UUID) | Box name | origin x,y | size w×h | font pt | align / v-align |
|---|---|---|---|---|---|
| **BibleVerses Regular** (`41C26D17-3069-42C5-9C24-D6B43DE79B09`), the single-language layout | `bibleVerse` | 46.8, 54.8 | 1826.44 × 676.33 | 90 | left / top |
| | `Reference` | 46.8, 695.7 | 1826.44 × 143.67 | 80 | right / middle |
| **BibleVerses ReferenceOnTop** (`53692A79-B974-4AFB-8FFA-481C842210BD`) | `Reference` | 46.8, 58.2 | 1826.44 × 143.67 | 80 | left / middle |
| | `bibleVerse` | 46.8, 201.9 | 1826.44 × 832.79 | 90 | left / top |
| **BibleVerses Double Lang** (`A56D4512-D8E3-47E4-B187-4C6BC7C7390B`), the two-language layout | `bibleVerse_main` | 28.8, 22.4 | 1862.4 × 457.56 | 75 | left / top |
| | `reference_main` | 28.8, 459.5 | 1826.44 × 102.31 | 65 | right / middle |
| | `bibleVerse_de` | 28.8, 540 | 1862.4 × 457.56 | 75 | left / top |
| | `reference_de` | 28.8, 977.1 | 1826.44 × 102.31 | 65 | right / middle |
| **Yellow** (`0BAA555F-...`) | `Reference`, `bibleVerse` | like Regular (verse box h 655.6) | | 80 / 90 | |
| BibleVerse4Live, Lyrics4Live, "Doesn't work(all-in-one0 1" | `bibleVerse2`, `Text`, `Text_MainLang`, unnamed | 1878.8 × 443.2 | | 40 | live/stage experiments |
| Lyrics slides: (MAIN) Lyrics Caps Double Lang, (MAIN) Lyrics Caps 85, Lyrics Caps 90, Lyrics Regular, Double Lang DE-main, v2 Double Lang, ... | `MainLang`, `SecondaryLang` | | | 85/90/55 | songs |

Note: the brief said the single-language boxes are "bibleVerse"/"Reference". The **two-language boxes have different names**: `bibleVerse_main` / `reference_main` / `bibleVerse_de` / `reference_de`. The app must map boxes per theme slide rather than hard-code one pair of names.

### 4.2 `Theme 2` (saved by 18.4): an older copy with the same Bible slides and unnamed boxes. Not the active theme.

### 4.3 How ProPresenter's own Bible panel is configured (`defaults read com.renewedvision.propresenter`)
```
bibleTemplateSelection = { filePath = ".../Themes/Basic theme/Theme"; slideUUID = "A56D4512-D8E3-47E4-B187-4C6BC7C7390B"; }   # = BibleVerses Double Lang
BibleSearchTranslations = [
 {"bibleName":"Russian Synodal Translation","scriptureTextBoxName":"bibleVerse_main","scriptureTextBoxUUID":"24FB070C-...","referenceTextBoxName":"reference_main","referenceTextBoxUUID":"EC5A1A7F-...","isReferenceCombinedWithVerse":false},
 {"bibleName":"21st Century King James Version","scriptureTextBoxName":"bibleVerse_de","scriptureTextBoxUUID":"CB2F694F-...","referenceTextBoxName":"reference_de","referenceTextBoxUUID":"231FDF54-...","isReferenceCombinedWithVerse":false}]
bibleReferenceSlideBreakOnVerse = 1; bibleReferenceDisplayVerseNumbers = 1; bibleReferenceDisplayOption = 2; bibleImportingLibraryName = "Другое"
```
ProPresenter therefore maps text boxes by **name and UUID**, per translation. This is the same "Verse" and "Reference" mapping as the dropdowns in the UI. Our app can use the same model: theme file, then theme slide, then a box per role and language. It can also read these prefs to pre-fill the defaults.

Useful product facts from ProPresenter's strings (`Localization_Localization.bundle/.../en.lproj/ProPresenter.strings`):
- `BIBLE_SETTINGS_FORCE_BREAK_ON_NEW_VERSE_ALERT_info`: *"With multiple translations, slides are generated by breaking on verse."* ProPresenter **cannot** join verses in two-language mode. The user's "join if both fit" flow would be a real addition.
- With break-on-verse off (single language), ProPresenter fills the box and **splits mid-verse**. In `Test.pro`, "Числа 7:12-14" slide 1 ends in the middle of verse 13 and slide 2 continues with "наполненные пшеничною мукою…". The user wants whole-verse splitting, which ProPresenter does not offer.
- Other panel options: Show Verse Numbers, Display Translation, Preserve Font Color, and reference modes (Verse References / Passage Each / Passage Last / No Reference).

## 5. How text is stored, and whether we can compute "fits"

- **Text is Cocoa RTF** in `Graphics.Text.rtf_data` (bytes). `attributes` holds the default font and paragraph style, which mirror the RTF. Example generated by the Bible panel (two-language verse box):
  ```
  {\rtf1\ansi\ansicpg1252\cocoartf2908
  \cocoatextscaling0\cocoaplatform0{\fonttbl\f0\fnil\fcharset0 HelveticaNeue;}
  {\colortbl;\red255\green255\blue255;\red255\green255\blue255;}
  {\*\expandedcolortbl;;\cssrgb\c100000\c100000\c100000;}
  \deftab1680
  \pard\pardeftab1680\pardirnatural\partightenfactor0

  \f0\fs150 \cf2 \super 1\nosupersub \uc0ၕ ႈ ၷ ...}
  ```
  `\fs150` = 75 pt (half-points), so it matches `font.size: 75`. Verse numbers are `\super N\nosupersub `. Non-ASCII characters are `\uc0\uNNNN `. Reference boxes have `\qr` (right-aligned). A line break is `\` followed by a newline. In older files (`7.12.25.pro`) the reference was put in the same box as a second right-aligned paragraph; this corresponds to `isReferenceCombinedWithVerse`.
- **Inputs for a fit check**, all available from the theme slide: box `bounds.size` (w×h in 1920×1080 canvas units, where 1 unit = 1 pt at the slide's native size), `margins` (0 here), `font.name/size`, `paragraph_style.line_height_multiple` (1), `line_spacing`, `paragraph_spacing`, `capitalization` (matters for "Lyrics Caps"-style themes), `kerning`, `vertical_alignment`, `scale_behavior` (NONE: text simply overflows and is never shrunk), and `is_superscript_standardized: true`.
- **Validated fit model (high confidence on this sample, n=1 split point):** lay the RTF out with AppKit `NSLayoutManager`, using container width = box width, `lineFragmentPadding = 0`, **superscript attributes removed** (ProPresenter standardizes superscript, so it does not add line height). Then compare `usedRect.height` against the box height. On `Test.pro`:
  - ProPresenter's own slide 1 of "Числа 7:12-14" measures **645.1 pt (6 lines × ~107.5) ≤ 676.3** box: it fits.
  - Adding **just the first word** of ProPresenter's slide 2 gives **752.6 pt (7 lines)**: it overflows.

  So ProPresenter breaks exactly where this model says it should. Measuring *with* superscript gives 729 pt, which would wrongly report an overflow. Script: `pro_research/work/fit/measure2.swift` and `measure3.swift`. HelveticaNeue 90 has a default line height of 108.
- Consequence for the stack: an exact fit check is easiest **on macOS with AppKit/CoreText** (Swift, or a small Swift helper). A browser-only measurement (canvas `measureText`) would be an approximation, because font metrics and line breaking may differ slightly. Keep a safety margin, or offer a "preview with real layout" step.

## 6. Community schemas and tools (nothing installed; repos were only read)

| Repo | What | Currency | License | Use for us |
|---|---|---|---|---|
| **greyshirtguy/ProPresenter7-Proto** | Reverse-engineered `.proto` files. `autogen-proto/` is regenerated automatically (CI workflow, extracted from the app binaries with arkadiyt/protodump) for every release published on Homebrew | Last commit 2026-12-02, "Update protobufs for ProPresenter 22.1,369164326"; 21.4 on 2026-06-30. 121★ | **MIT** | **Primary schema.** Downloaded as text to `pro_research/proto_autogen/` (177 files) and validated (below). |
| rubysworld/propresenter-protobuf | TypeScript library and CLI to read/create/modify `.pro`, `.proplaylist`, `.proworkspace` | pushed 2026-02 | **none stated** (all rights reserved by default) | Reference only, unless the author adds a license |
| Anagaion/ChordPresenter | macOS Tauri app that **generates `.pro` files** (Python, hand-rolled varint encoder plus template-blob patching) | 2026-10 | MIT | Shows that others already ship generated `.pro` files that ProPresenter accepts |
| 2esword/pp7stubs | Python stubs generated by protoc from older protos | 2024 | MIT | Outdated |
| bevanjkay/propresenter-protobuf | (no README) | 2026-08 | none | — |
| drumcap/PropresenterBible, davimmt/propresenter7-ptbr | `.rvbible` converters | 2024/2026 | MIT / none | Relevant to the Bible-source research, not to `.pro` |
| alxpark/propresenter-mcp | MCP server for the PP network API | 2026-11 | MIT | Relevant to the network API research |

**Validation of greyshirtguy 22.1 protos against the local files (`protoc 29.3`):**

| File | Message | Unknown fields | Decode then re-encode |
|---|---|---|---|
| Test.pro (21.2) | rv.data.Presentation | 0 | byte-identical |
| 22.02.26.pro (21.2) | rv.data.Presentation | 0 | byte-identical |
| Service.pro (21.2) | rv.data.Presentation | 0 | byte-identical |
| 7.12.25.pro (19.0.1) | rv.data.Presentation | 0 | byte-identical |
| Basic theme/Theme (21.2) | rv.data.Template.Document | 0 | byte-identical |
| Basic theme/Theme 2 (18.4) | rv.data.Template.Document | 0 | byte-identical |

How to decode: `propresenter.proto` does not import `template.proto`, so I added a wrapper `pro_research/work/all.proto` that imports `propresenter.proto`, `presentation.proto`, `template.proto`, `groups.proto`, `library.proto`, `playlist.proto` and `proworkspace.proto`. Then run:
`protoc -I proto_autogen -I work --decode rv.data.Presentation work/all.proto < file.pro`

**Candidate dependencies for the real app (ask the user before installing):**
- Swift: **apple/swift-protobuf** (Apache-2.0) runtime plus `protoc-gen-swift`, used to generate types from greyshirtguy's protos. This is the natural fit if we build a native macOS app, and it pairs with AppKit for the fit measurement.
- Python: `protobuf` (pip, BSD-3). Node: `protobufjs` or `@bufbuild/protobuf`. Neither is installed now (`import google.protobuf` fails, and `require('protobufjs')` fails).
- No-dependency option: a ~150-line generic protobuf wire reader/writer that copies the theme slide's bytes and patches UUIDs and `rtf_data`. This is feasible because we only need to touch a handful of fields; ChordPresenter does a cruder version of it.

## 7. Feasibility test: hand-built presentation

- Generator (stdlib Python plus the installed `protoc`): `pro_research/scripts/make_test_pro.py`, with the text-format parser/serializer in `txtfmt.py`.
  - It parses the decoded theme and picks a theme slide by name.
  - It deep-copies `base_slide`, generates new slide and element UUIDs, drops `custom_attributes`, and replaces `rtf_data` while keeping the theme's RTF header and font run (`\f0\fsNN \cf2 `). It adds `\super N\nosupersub` verse numbers and `\uc0\uNNNN` escapes.
  - It wraps each slide in a Cue with one `ACTION_TYPE_PRESENTATION_SLIDE` action, label = verse reference.
  - It builds one CueGroup per reference with a name and color, then runs `protoc --encode rv.data.Presentation`.
- Input: `pro_research/work/spec.json`. Output: **`/private/tmp/claude-508/-Users-roman-franko-Documents-side-projects-bible-verses-4-pro-presenter/b0c2167c-bb8a-4ddc-bd94-8b80a6083958/scratchpad/pro_research/out/Generated Bible Test.pro`** (14,493 bytes).
  - Group 1, **"Иоанна 3:16-17"**, color blue (0, 0.467, 0.8): theme slide *BibleVerses Regular*, 2 slides (v16, v17), boxes `bibleVerse` and `Reference`.
  - Group 2, **"Псалом 22:1-2"**, color magenta (0.8, 0.161, 0.545): theme slide *BibleVerses Double Lang*, 2 slides, RU in `bibleVerse_main`/`reference_main` and EN (KJV, "Psalm 23:1-2") in `bibleVerse_de`/`reference_de`.
  - The verse texts were typed from memory and are for testing only.
- Checks performed:
  - `protoc --decode_raw` succeeds.
  - A schema decode succeeds with 0 unknown fields (`out/generated.decoded.txt`).
  - Every RTF blob parses with macOS `textutil` (Cocoa RTF reader) and yields the expected text.
  - The set of field paths in each generated cue is **identical** to ProPresenter's own Bible cue in `Test.pro` for both layouts (no missing or extra fields), and the top-level field set is identical.
  - The header is byte-identical to ProPresenter 21.2's (`0a1d 0801 1206 081b 1002 1801 1801 220f ...`).
- Not verified: actually opening the file in ProPresenter (forbidden in this task). That is the remaining step (section 8).

## 8. Import options, and test steps for the user

### Options (from the 21.2 app's Info.plist document types and menu strings)
- **File → Import → File…** imports ProPresenter documents (`.pro`, `.proBundle`, legacy `.pro6`/`.pro5`/`.pro4` and their bundles). A dialog asks for the destination **Library** (and optionally a **Playlist**): *"Choose a Library and Playlist to add the Presentation to"*. **This is the recommended path.**
- **Drag and drop** a `.pro` from Finder onto a library or playlist, or double-click it (ProPresenter registers the `com.renewedvision.pro.presentation` UTI). This is likely to work but untested here.
- **Writing the file directly into `~/Documents/ProPresenter/Libraries/<Library>/`** probably works, because libraries are folders. However, ProPresenter keeps an index (`Libraries/LibraryData`), and writing into its folders while it runs is riskier. It would also break this project's rule against touching those folders. Do not do this in v1.
- **`.proBundle`** is a zipped presentation with its media (strings: *"Unzipping bundle %@"*, export *"Presentation Bundle…"*). We only need it if we ever embed media. Plain `.pro` is enough for text-only Bible slides.
- **`.proPlaylist`** (playlist bundle) is also importable. Later, the app could produce a playlist ("service") containing the presentation.
- **Text import** (File → Import → File… with .txt/.rtf/.docx, or **Import → Text from Clipboard…**) supports "Slides delimited by" Paragraph Break or Line Break, an N-delimiters-per-slide setting, Size and Theme. Per Renewed Vision docs, a line containing only a known group label ("Chorus 1") starts a new group. Limitations as an alternative: it fills a single text box, so it cannot put verse and reference into separate boxes or do two-language layouts. It is not known to accept arbitrary group names like "John 3:16", and it cannot set group colors. (Medium-low confidence; untested.)
- **PowerPoint** (Import → PowerPoint as Presentation / as Objects and Text / as Images) ignores ProPresenter themes and groups. Not suitable.
- **Network API**: the community `proApiV1*.proto` files show endpoints for library, playlist, presentation, trigger, theme and so on, but no endpoint to create or import a presentation. It is useful for triggering or focusing after import, not for creating content. (Medium confidence; the API itself belongs to the separate research topic.)

### Exact test steps for the user (about 2 minutes, reversible)
1. In ProPresenter, optionally create a throwaway library: in the Library sidebar, **+ → New Library**, named "Import Test". Using the existing "Другое" library is also fine.
2. **File → Import → File…**. In the open dialog press **⌘⇧G**, paste
   `/private/tmp/claude-508/-Users-roman-franko-Documents-side-projects-bible-verses-4-pro-presenter/b0c2167c-bb8a-4ddc-bd94-8b80a6083958/scratchpad/pro_research/out/`
   and choose **Generated Bible Test.pro**.
3. In the destination dialog pick the library ("Import Test"), and no playlist. Click **Import**.
4. Open the "Generated Bible Test" presentation and check:
   - (a) It has two groups, **"Иоанна 3:16-17" (blue)** and **"Псалом 22:1-2" (magenta/pink)**, with 2 slides each.
   - (b) The group-1 slides look like your *BibleVerses Regular* theme slide: verse with superscript 16/17 at top-left, reference right-aligned below.
   - (c) The group-2 slides look like *BibleVerses Double Lang*: Russian on top, English below, each with its own reference.
   - (d) Clicking the first slide of a group lets you change the group color.
   - (e) Editing text works, and the presentation saves and re-opens.
5. Report anything odd: missing colors, font problems, a warning dialog, a crash. To clean up, delete the presentation (or the whole "Import Test" library) from the Library sidebar.
6. Optional second test: drag the same file from Finder onto the library in the sidebar, to confirm that drag-and-drop works too.

## 9. Confidence summary and open risks

| Claim | Confidence |
|---|---|
| `.pro` and theme files are `rv.data.Presentation` / `rv.data.Template.Document` protobufs; the greyshirtguy 22.1 schema fully covers the 21.2 and 19.0.1 files | **High** (byte-identical round-trip, 0 unknown fields) |
| Group name/color location; cue ↔ group linking via UUID lists; labels | **High** |
| Slides do not reference the theme; the Bible panel copies theme slides verbatim | **High** (field diff) |
| Our generated file matches ProPresenter's own Bible output structure | **High** structurally; **unverified** in the app |
| Fit model (NSLayoutManager, no padding, superscript ignored) reproduces ProPresenter's split | **Medium-high** (one exact split point matched; needs more samples, e.g. 2-language and other fonts) |
| Meaning of `application_group_identifier` | Medium-low; we omit it |
| Text import and drag-and-drop behaviour | Medium-low (docs and strings only) |

Open risks and to-dos:
1. **ProPresenter may validate more on import than protobuf parsing does**, for example rejecting a file name that clashes with an existing presentation, or rebuilding thumbnails. The user test in section 8 closes this.
2. **Schema drift:** fields are added per release (22.x is already out). Mitigation: copy the theme slide's bytes as-is, keep unknown fields (any proper protobuf library preserves them), and regenerate from greyshirtguy's autogen when updating.
3. **RTF fidelity:** we keep the theme's RTF header and font run. Themes with several runs, colors, `\expnd` kerning or line spacing need a real RTF writer. On macOS, `NSAttributedString` → RTF gives Cocoa-identical output, which is another argument for Swift/AppKit.
4. **Fonts:** fit computation needs the theme's fonts installed on the Mac Mini (HelveticaNeue is a system font). Warn if `NSFont(name:)` fails.
5. **`application_info` version:** we write 21.2 (build 352452646), the installed version. ProPresenter 21.2 opened files written by 19.0.1, so older stamps are accepted. Whether a *newer* stamp triggers a warning is unknown, so stamp the installed version (read it from the app's Info.plist) or 21.2.
6. **Bible text licensing:** the "21st Century King James Version" (KJV21) used by the user's ProPresenter is a copyrighted modern translation. RST (1876) and the original KJV are public domain. This needs review in the Bible-source research.
7. Do not write into `~/Documents/ProPresenter` while ProPresenter is running. Use the import dialog.

## 10. Artifacts (scratchpad, temporary)
- `pro_research/orig/`: copies of the theme, `.pro` files and config files.
- `pro_research/raw/*.txt`: `protoc --decode_raw` output. `pro_research/dec/*.txt`: schema-decoded output.
- `pro_research/proto_autogen/`: greyshirtguy autogen-proto 22.1 (MIT), text only. `pro_research/work/all.proto` is the wrapper.
- `pro_research/scripts/`: `txtfmt.py` (text-format parse/dump), `summarize_pro.py`, `make_test_pro.py`.
- `pro_research/work/fit/`: AppKit fit-measurement experiments (`measure*.swift`).
- `pro_research/out/Generated Bible Test.pro`, plus `generated.txt` (text-format source) and `generated.decoded.txt`.

Sources: [greyshirtguy/ProPresenter7-Proto](https://github.com/greyshirtguy/ProPresenter7-Proto), [Renewed Vision release notes](https://renewedvision.com/propresenter/release-notes), [Renewed Vision download page](https://renewedvision.com/propresenter/download), [Renewed Vision: importing plain text](https://support.renewedvision.com/hc/en-us/articles/360011789393-How-do-I-import-plain-text-files-into-ProPresenter) (login-walled; via search snippet), [Anagaion/ChordPresenter](https://github.com/Anagaion/ChordPresenter), [rubysworld/propresenter-protobuf](https://github.com/rubysworld/propresenter-protobuf).
