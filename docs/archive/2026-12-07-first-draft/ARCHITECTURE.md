# Architecture and Feasibility Draft: Bible Verses to ProPresenter

Status: draft for review (2026-12-07). Nothing has been built yet. Requirement IDs (IN-, SRC-, OUT-, SPL-, PRV-, TH-, PL-) and question numbers (Q1–Q12) refer to `docs/REQUIREMENTS.md`. Research facts come from `docs/research/pro-format.md` and `docs/research/bibles-api-parsing.md`.

---

## 0. Summary

- **It is feasible, and most of the hard questions already have partial answers.**
  - `.pro` files and themes are protobuf. The community schema decodes and re-encodes the user's files byte for byte.
  - A stdlib Python prototype already generates a structurally correct `.pro` with colored, reference-named groups.
  - The installed Bibles are ZIP + SQLite and can be read.
  - The fit check reproduced ProPresenter's own split point (tested once).
- **Three things are not proven yet.** Phase 0 settles them before any app code is written:
  1. Does ProPresenter accept our file on import? This is a 2-minute test you run.
  2. Does our "fits in the box" check match ProPresenter's layout in many cases, not just one?
  3. Does RTF we generate ourselves render the same as ProPresenter's?
- **Recommendation: a native macOS app in Swift.**
  - A core library with no UI (`SlidesCore`), plus a command-line tool for the first end-to-end slice, then a SwiftUI desktop app.
  - Text fitting, preview and RTF output all use AppKit's text system (TextKit), the same engine family ProPresenter uses on macOS.
  - The only runtime dependency to install is `apple/swift-protobuf`.
  - Xcode 27.2 is installed in `/Applications` but is not the selected toolchain: `xcode-select -p` points to the Command Line Tools.
- **A browser UI is a possible later add-on, not the main path.** Because the core has no UI code, a local web server on the Mac mini could later serve Windows teammates over the LAN. Text would still be measured on the Mac, so fit results stay exact.
- **Rough effort for the MVP:** about 15–22 focused dev-days with Claude Code, after a Phase 0 of about 2–4 days.

---

## 1. How it works and what it needs

### 1.1 Pipeline

```
 pasted list ──► [RefParser] ──► ParsedReference[] ──► (review step, IN-5)
                                         │
                                         ▼
 translation choice ──► [VerseSource] ──► VerseText per translation
                                         │   + [Versification] aligns lang1 ⇄ lang2 (IN-8)
                                         ▼
                               Passage (aligned VerseUnits)
                                         │
 theme file ──► [ThemeReader] ──► ThemeMapping (slide + box per role, box metrics)
                                         │
                                         ▼
           [Styler] VerseUnits → NSAttributedString (theme font/para attrs)
                                         │
                       [Measurer] (TextKit) ◄── same strings used for preview + RTF
                                         │
                                         ▼
      [SlidePlanner] mode + per-verse overrides ──► SlidePlan (slides, labels, overflow flags)
                                         │
                       ┌─────────────────┴──────────────────┐
                       ▼                                    ▼
                  [Preview]                         [ProWriter] clone theme slide,
           (draws the measured strings)             fresh UUIDs, RTF, cues, groups+colors
                                                            │
                                                  [Validator] re-decode, field-set check
                                                            │
                                         .pro file ──► user imports (File ▸ Import / drag)
                                                            │
                                     (later) [PP API] verify, thumbnails, add to playlist
```

### 1.2 Components

| # | Component | What it does | Key inputs / notes |
|---|---|---|---|
| C1 | **Reference parser** | Normalizes input (NFC, dash variants, `ё`, stress marks, `1-е`→`1`). Splits on newlines and `;`. Parses `BOOK CH[:V[-[CH:]V]][,V…]`. Looks up the book in our own alias table. | Alias data adapted from openbibleinfo's YAML (MIT): RU, UK, EN. Canonical book ID = USFM code. Checks chapter and verse counts against the chosen translation. Fuzzy matching (IN-4) comes later and only proposes candidates, which the review step confirms. |
| C2 | **Verse source** | `VerseSource` protocol with interchangeable backends. | (a) Local legacy `.rvbible`: unzip a copy with `/usr/bin/ditto` into an app cache, read with the system `libsqlite3`. (b) Bundled public-domain JSON (getBible / eBible), later. (c) A file the user provides, later. (d) The new USX-format `.rvbible`, later. A `TextCleaner` handles `^^`, `--`, `` `quotes' ``, `[added]` and KJ21's trailing `\n` (SRC-6). |
| C3 | **Versification** | Maps references between numbering systems (`rsc` Russian Synodal, `eng` KJV-style) through `org`. | nida-institute mapping JSON (CC BY-SA 4.0, kept in the repo as data). Output is aligned *VerseUnits* that support 1:1, 1:2, 2:1 and 1:0 pairings. |
| C4 | **Theme reader + mapping** | Decodes `rv.data.Template.Document`, lists the theme slides and their text boxes, and links each role (verse or reference, language 1 or 2) to an element UUID and name. Reads box metrics: size, margins, font, paragraph style, capitalization, scale behavior. | MVP: a fixed preset for `Basic theme` (TH-1). Defaults can be pre-filled from ProPresenter's `BibleSearchTranslations` prefs. Later: a mapping UI and presets (TH-2..4). |
| C5 | **Styler** | Builds one `NSAttributedString` per box from the verse text: the theme's text attributes, superscript verse numbers (OUT-9), and joined verses as one paragraph (OUT-10). | This is the single source of truth: measurement, preview and RTF output all use the same string. |
| C6 | **Measurer (fit engine)** | `fits(string, box) -> FitResult{height, lines, fits}` using `NSLayoutManager`: container width = box width minus margins, `lineFragmentPadding = 0`, superscript stripped for measuring. | This is the validated model. `Measurer` is a protocol, so a simpler approximate measurer can be used in tests or on other platforms. Results are cached by string hash and box. Configurable safety margin, default 0. |
| C7 | **Slide planner** | Pure function `plan(passage, mode, overrides, mapping, measurer) -> SlidePlan`. Implements SPL-1/2/3, the manual override layer (SPL-4), long-verse splitting (SPL-5), per-slide labels (OUT-7) and reference text modes (OUT-8). | In two-language mode, a slide "fits" only if every mapped box fits. |
| C8 | **RTF writer** | `NSAttributedString.rtf(from:documentAttributes:)`, which gives Cocoa RTF of the same kind ProPresenter writes. | Fallback: the prototype's approach of keeping the theme's RTF header and swapping only the body. Phase 0 spike S4 decides between them. |
| C9 | **.pro writer** | Copies the theme slide's `base_slide` and gives every slide and element a fresh UUID. Drops `custom_attributes` and sets `rtf_data`. Builds one Cue per slide (one presentation-slide Action, label set) and one CueGroup per reference (unique UUID, name, color). Stamps `application_info` with the installed ProPresenter version. | swift-protobuf with generated types for the presentation and template proto subset. Unknown fields are preserved, which protects against schema drift. |
| C10 | **Validator** | Re-decodes the output and compares each cue's set of field paths with a reference ProPresenter Bible cue. Checks that UUIDs are unique and that every RTF parses. | Enforces PL-4: we never write into `~/Documents/ProPresenter`. |
| C11 | **Preview** | Draws each slide at 1920×1080 scale: theme box outlines, the *same* attributed strings drawn with TextKit, a group color band, the label, and overflow/split flags (PRV-1, PRV-3). | Theme-accurate rendering (shadow, background, other elements) comes later. ProPresenter's own thumbnails through the API are another later option. |
| C12 | **Export / import path** | Saves `<name>.pro` to a folder you choose (default `~/Documents/BibleSlides/`). In the app, you can also drag the file straight from the window into ProPresenter. | You import with File ▸ Import ▸ File… (the tested path) or by drag-and-drop. Writing straight into a library is Later and only on an explicit action (OUT-12). |
| C13 | **ProPresenter API (optional)** | A fixed list of allowed read-only GETs on `127.0.0.1:58098` (version, libraries, themes, reading back a presentation, thumbnails), plus `PUT /v1/playlist/{id}` with your consent. | OUT-14 (Later). Never calls `/trigger`, `/focus`, `/clear` or any other endpoint that acts on screen. |

---

## 2. Complexity, effort and risk

Effort is in focused dev-days with Claude Code assisting. These are rough estimates.

| Component | MVP effort | Full scope | Risk | Main risk |
|---|---|---|---|---|
| C1 Reference parser (exact aliases, single verse and range) | 2 | +2 (lists, cross-chapter, whole chapter, fuzzy) | Low–Med | Alias collisions (`Ин`/`Иона`, `Флп`/`Флм`), comma used as the chapter–verse separator |
| C2 Verse source (legacy rvbible + cleaner) | 1.5 | +2 (USX format, bundled public-domain sets) | Low | Purchased or new-format Bibles may be encrypted (unverified); licensing |
| C3 Versification | 1 (same-number lookup + Psalms warning) | +2 (full mapping, merges) | Med | Alignments where one verse maps to two or two to one; how to show merged verses |
| C4 Theme reader/mapping | 1 (fixed preset) | +3 (mapping UI, presets, automatic metrics) | Low | Older themes with unnamed boxes (map by UUID) |
| C5+C6 Styler + fit engine | 2 | +1 (caching, safety margin) | **High** | Matching ProPresenter's layout: fonts, superscript, line spacing, macOS version |
| C7 Planner | 2 | +2 (one-liners, manual overrides, sentence split) | Med | SPL-5 split rules; labels for partial verses |
| C8 RTF writer | 0.5 | +0.5 | Med | ProPresenter may reject some variant of Cocoa RTF |
| C9+C10 .pro writer + validator | 2 | +1 | **Med–High until S1 passes** | ProPresenter checks the file on import in ways we can't see |
| C11 Preview | 1.5 | +2 (theme-accurate) | Low | |
| UI (SwiftUI): input, review, plan, export | 4 | +3 (manual editor, mapping UI) | Low–Med | SwiftUI polish takes time |
| C13 API | — | 1.5 | Low | Endpoints with side effects (allow-list) |
| Packaging (.app bundle, ad-hoc signing, copy to the Mac mini) | 0.5 | | Low | macOS Gatekeeper may block the copied app on first launch |
| **Total** | **~18–20** | **+~20** | | |

### 2.1 Riskiest unknowns and how to resolve them early

1. **Does ProPresenter import our file? (This blocks everything.)** The test file `docs/research/prototype/Generated Bible Test.pro` already exists; import it with the steps in pro-format.md §8. Extend that test:
   - (a) Two groups with the *same name* and different colors: does recoloring one recolor the other? The video shows ProPresenter's Group ▸ Edit flow merging groups by name. Leaving out `application_group_identifier` should keep them independent, but that needs proof (OUT-6).
   - (b) Drag-and-drop from Finder, and double-click.
   - (c) Save, close and reopen.
   - (d) Edit a slide's text in ProPresenter: is the theme font kept?
2. **Fit accuracy (the core of SPL-2/3/5).** Use ProPresenter itself as the reference:
   - In ProPresenter's Bible panel, with *Break on New Verse* **off**, generate 10–15 long passages into a throwaway presentation:
     - with the `BibleVerses Regular` slide (90 pt);
     - with the `Double Lang` slide, one translation mapped to `bibleVerse_main` (75 pt);
     - in both RU and EN.
   - ProPresenter splits mid-verse exactly where its layout overflows. That gives 30 or more known split points.
   - A Swift script checks at every split that slide *n* fits and that slide *n* plus the next word overflows.
   - **Pass:** zero mismatches. If there are mismatches, investigate, then fall back to a small safety margin (for example, a fraction of one line height) and a warning in the preview.
   - Repeat on the **Mac mini** itself, because fonts can differ between macOS versions.
   - Keep this set of cases as a permanent regression test.
3. **RTF accuracy.** Generate RTF with `NSAttributedString` and check two things: ProPresenter renders it the same (part of the S1 import test), and our measurement of our own RTF equals our measurement of ProPresenter's RTF for the same text.
4. **Mac mini differences.** The research ran on the developer's MacBook (the API reported it as `MBP-…`). The Mac mini may have a different ProPresenter version, copy of the theme, installed Bibles, macOS version and fonts. So the app reads all of these from the local machine at runtime; only a default preset is hard-coded. Collect the Mac mini's details early (see §8).
5. **Schema changes in ProPresenter updates (PL-5).** Copy theme bytes as they are and keep unknown fields. Stamp the installed version into the file. Keep a regression test that decodes real ProPresenter files. Warn when ProPresenter's major version is newer than the last one tested.
6. **Two-language alignment edge cases (IN-8).** MVP: same-number lookup plus a warning in Psalms and other books whose numbering differs. Phase 2: full mapping, with test cases from the KJ21↔RST check (781 mismatched verses drop to 2 with the mapping).

---

## 3. Platform: native macOS or multi-platform?

**Recommendation: native macOS (Swift), with a UI-free core that leaves room for LAN access later.**

| Factor | Native macOS (Swift) | Multi-platform (web / Electron / Python) |
|---|---|---|
| Exact "fits in the box" | **Same text-engine family as ProPresenter on Mac** (validated once) | Browser canvas or another engine only approximates it, so a Mac-side helper is needed anyway |
| RTF output | Cocoa RTF writer, the same kind ProPresenter writes | Hand-built RTF strings, fragile beyond simple themes |
| Runs where ProPresenter runs (Mac mini) | Yes | Yes |
| Windows teammates (unconfirmed, Q7) | Not directly. Options: screen sharing to the Mac mini, or a later LAN web UI served by the Mac mini | Yes, but **ProPresenter on Windows uses a different text engine**: a "fits" result computed for the Mac may wrap differently in Windows ProPresenter, and the other way round. Multi-platform does not make Windows output exact |
| Reading the installed Bibles | Mac-specific paths (`~/Library/Application Support/RenewedVision/RVBibles/v2`) | Windows uses `%ProgramData%\…` and possibly different formats: extra work |
| Effort | One language, one process | More moving parts |

**Conclusion:** an exact fit only works on the platform that renders the slides. The ProPresenter that runs the service is on the Mac mini, so build for the Mac. If Windows users matter later, give them browser access to the Mac mini (§4) rather than a Windows port.

---

## 4. UI: in-browser (local server) or a full desktop app?

**Recommendation: a full desktop app (SwiftUI).** Keep the core free of UI code, so that serving the same core over local HTTP later is a small add-on, not a rewrite.

| | Desktop (SwiftUI) | Browser UI + local server |
|---|---|---|
| Preview accuracy | The preview draws the *exact strings that were measured* with TextKit: what you see is what was measured and what is exported | The browser renders text differently, so an exact preview needs PNGs rendered on the server |
| Handing the file to ProPresenter | Drag the `.pro` from the app window straight into ProPresenter; also "Reveal in Finder" | Browser downloads it to `~/Downloads`, then File ▸ Import |
| Starting it | Double-click the app | A server process has to be running (login item or launch agent), and a port managed |
| Native controls | Color picker, Finder dialogs, drag to reorder | Need HTML equivalents |
| Access from other machines | No | **Yes, over the LAN.** This is its main advantage |
| Development speed with Claude Code | Medium: `swift build`, run, `screencapture` | High: hot reload, easy screenshots |
| Security | Nothing exposed | A server on the LAN must be limited to localhost or protected with authentication |

If your answer to Q7 is "Windows teammates must use it themselves", the choice changes to **Swift core + local HTTP server (Hummingbird or a small Network.framework server) + HTML UI**. The only extra dependency would be a Swift HTTP package, or none if the server is hand-written. The core design below supports both.

---

## 5. Language and stack

### 5.1 Options compared

| Option | Fit exactness | RTF | Protobuf | Reference parser | UI development speed | Packages to install | Verdict |
|---|---|---|---|---|---|---|---|
| **A. Swift + SwiftUI + swift-protobuf** (SwiftPM) | Native TextKit | Native | swift-protobuf, generate code once | Our own, built on alias data (~2 days) | Medium | swift-protobuf (+ `protoc-gen-swift` at build time) | **Recommended** |
| B. Python core + web UI + a Swift `measure` helper (subprocess) | Native, through the helper | Hand-built (prototype) or PyObjC | pip `protobuf`, or the prototype's protoc text-format route | linkture (JW-leaning) or our own | High | `protobuf`, a web framework (or stdlib `http.server`), optionally PyObjC | Quick start because the prototype exists. But: three languages, awkward Python packaging on the Mac mini, and only an approximate preview |
| C. TypeScript, Electron/Tauri, protobufjs | Chromium/WebKit layout ≠ ProPresenter's, so a Swift helper is needed anyway | Hand-built | protobufjs / @bufbuild | **openbibleinfo parser (best available, ru/uk/en)** | High | electron (~200 MB) or the Rust toolchain + tauri, protobufjs, a bundler | Heaviest, and still needs a Swift helper for exactness |
| D. Hybrid: Swift CLI (measure + write) + web UI (HTML/JS, no framework) | Native | Native | swift-protobuf | Our own (Swift), or openbibleinfo in the browser | High for the UI | swift-protobuf | A reasonable fallback if the browser UI wins Q7. Same core as A with a different shell |

### 5.2 Recommended stack (A)

- **SwiftPM package**, using the Xcode 27.2 toolchain via `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` (or `sudo xcode-select -s …`, which you would run). Swift 6.4. Tests use Swift Testing, which is included in the Command Line Tools. Three targets:
  - `SlidesCore` (library, no UI): parser, sources, versification, theme, styler, measurer, planner, writers.
  - `slides-cli` (executable): the Phase 1 end-to-end slice, scripting, and regression runs.
  - `BibleSlidesApp` (SwiftUI executable): packaged into a `.app` by a small `scripts/bundle.sh` (Info.plist + ad-hoc `codesign -s -`). Xcode can also open `Package.swift` directly.
- **Deployment target:** the Mac mini's macOS version (to be collected, §8). Use `@Observable` only if the Mac mini runs macOS 14 or later.
- **System frameworks only, apart from protobuf:** AppKit/TextKit (measuring, RTF), SQLite3, Foundation, and `/usr/bin/ditto` for unzipping.

### 5.3 Third-party items that need your approval (nothing installed yet)

| Item | Type | License | Needed for |
|---|---|---|---|
| `apple/swift-protobuf` | SwiftPM runtime dependency | Apache-2.0 | Reading and writing .pro and theme files |
| `protoc-gen-swift` (part of swift-protobuf; build it locally or `brew install swift-protobuf`) | Build-time tool | Apache-2.0 | Generating the `.pb.swift` files once; the generated files are committed. `protoc` is already installed through Homebrew |
| greyshirtguy/ProPresenter7-Proto `autogen-proto` | `.proto` text kept in the repo (already in `docs/research/prototype/proto_autogen/`) | MIT | File format schema |
| openbibleinfo `Bible-Passage-Reference-Parser-Languages` YAML | Data kept in the repo | MIT | Book-name alias tables + test cases |
| nida-institute/versification `standard-mappings` | Data kept in the repo | CC BY-SA 4.0 (attribution required) | IN-8 |
| Optional later: getBible/eBible public-domain text dumps | Data | Per translation | SRC-3(b) |
| Optional later: Hummingbird (Swift HTTP) | SwiftPM | Apache-2.0 | Only if the LAN web UI is chosen |

**No-dependency fallback for protobuf:** a ~150-line patcher that edits the raw protobuf bytes directly, as the prototype does. It works but has no types. Use it only if you reject swift-protobuf.

---

## 6. Phased plan

### Phase 0: spikes (about 2–4 days)

Mostly scripts in a `spikes/` folder. Each spike answers one yes/no question.

| Spike | Question | Who | Passes when |
|---|---|---|---|
| **S1 Import test** | Does ProPresenter accept the generated `.pro`? Are same-name groups independent? Does drag-and-drop work? Can it be reopened and edited? | You (2–5 min) | Every check in pro-format.md §8 (a)–(e) passes, plus the same-name group test |
| **S2 Fit reference test** | Does TextKit measurement match ProPresenter's splits at 90 pt and 75 pt, RU and EN, with verse numbers? | You make the reference presentation (~10 min); a script compares | 0 mismatches over 30 or more split points, on the dev Mac and the Mac mini |
| S3 Swift protobuf round-trip | Can generated Swift types decode and re-encode `Test.pro` and `Theme` byte for byte? | Dev | Output is byte-identical |
| S4 RTF writer | Does `NSAttributedString` → RTF render identically in ProPresenter, and measure the same as ProPresenter's RTF? | Dev + you (folded into a repeat of S1) | Same look, same measured height |
| S5 rvbible in Swift | Unzip a copy, query SQLite, apply the RST cleaner (including the duplicate Romans 14 chapter rows) | Dev | The proof-of-concept's test cases pass |
| S6 SwiftUI shell | Does a window built with SwiftPM run, and can you drag a `.pro` from it into ProPresenter? | Dev + you | ProPresenter accepts the drop; otherwise fall back to Reveal in Finder |
| S7 Versification | Load the mappings; `rsc PSA 22:1` → `eng PSA 23:1`, and `rsc PSA 50:3` → `eng PSA 51:1` | Dev | Both mappings come out right |

**Gate:**
- If S1 fails, stop and find out why before going further.
- If S2 shows mismatches, add a safety margin and a preview warning, and treat "exact fit" as best effort.

### Phase 1: thin end-to-end slice (command line, single language, about 5–6 days)

Example call:
`slides-cli --theme "<Basic theme/Theme>" --slide "BibleVerses Regular" --translation RST --mode fit < refs.txt -o Service.pro`

Requirements covered:
- Input: IN-1, IN-2 (single verse and range), IN-3, IN-6
- Source: SRC-1 (one translation), SRC-3(a), SRC-4, SRC-5, basic SRC-6
- Output: OUT-1, OUT-2, OUT-3, OUT-5, OUT-6 (palette cycling + `--color` per line), OUT-7, OUT-8 (Passage Each and "verses on this slide"), OUT-9, OUT-10, OUT-12 (file)
- Splitting: SPL-1, SPL-2, SPL-6
- Platform: PL-4, PL-5 (version stamp and check)

The CLI prints a text plan: each slide's verses, measured height against the box height, and any flags. This proves the risky path end to end with real services.

### Phase 2: two languages + desktop app MVP (about 7–9 days)

- **Two languages:** OUT-4, SRC-1 (language 2), IN-8 (same-number lookup with a warning, then the full mapping), SPL-2 checked for both boxes.
- **Long verses:** SPL-5. Flag them and split at a sentence boundary.
- **SwiftUI app** with four screens:
  1. **Input:** a paste box and translation pickers.
  2. **Review:** IN-5, simple version.
  3. **Plan + Preview:** PRV-1 (simple), PRV-3, and a color picker per group (OUT-6).
  4. **Export:** save, Reveal in Finder, drag out.
- **Settings:** splitting mode, reference mode, verse numbers, clean-up options.

### Phase 3: control and flexibility (about 6–8 days)

- **Splitting:** SPL-3 (one-liners), **SPL-4 manual mode + PRV-2** (click a verse boundary in the preview to switch between break, join and alone), SPL-7 (per-reference mode).
- **Input:** IN-7 (reorder, delete, insert) and the rest of IN-2.
- **Output:** the remaining OUT-8 modes.
- **Themes:** TH-2/TH-3/TH-4 (theme import, role mapping, presets).
- **Fuzzy matching:** IN-4, shown as suggestions in the review step.

### Phase 4: later / optional

- **Output extras:** OUT-14 (API verification, thumbnails, add to playlist), OUT-11 (blank first slide), OUT-13 (translation name), OUT-12 (write straight into a library).
- **Sources:** USX-format Bibles, bundled public-domain datasets.
- **Other:** a saved "service job" file, and a LAN web UI if Windows users need it.

---

## 7. Architecture sketch

### 7.1 Modules (inside `SlidesCore` unless noted)

| Module | Public surface |
|---|---|
| `Canon` | `BookID` (USFM), book order, per-translation chapter and verse counts |
| `RefParse` | `Normalizer`, `AliasTable`, `ReferenceParser.parse(text) -> [ParsedLine]` |
| `Versification` | `VersificationMap.map(_: VerseRef, from:to:) -> [VerseRef]` |
| `Sources` | `protocol VerseSource`; `RVBibleSQLiteSource`; `TextCleaner`; `SourceRegistry` (finds installed Bibles) |
| `Theme` | `ThemeDocument` (wraps the generated `RVData_Template_Document`); `ThemeSlideInfo`; `BoxMetrics`; `ThemeMapping`; `PPPrefsReader` |
| `Layout` | `Styler`; `protocol Measurer`; `TextKitMeasurer`; `FitCache` |
| `Planning` | `SlidePlanner`; `BreakPolicy`; `LongVerseSplitter`; `LabelFormatter` |
| `Output` | `RTFWriter`; `ProWriter`; `Validator`; `Exporter` |
| `Integrations` (later) | `ProPresenterAPI` (allow-listed GETs only) |
| `slides-cli`, `BibleSlidesApp` | Thin shells with no business logic |

### 7.2 Core data model (Swift sketch)

```swift
struct VerseRef: Hashable { let book: BookID; let chapter: Int; let verse: Int }
enum VersificationSystem { case rsc, eng /* , rso, org … */ }

struct Reference {                    // one pasted line, after review
  let id: UUID; let rawText: String
  var spans: [ClosedRange<VerseRef>]  // supports lists and cross-chapter ranges
  var system: VersificationSystem     // numbering the user wrote it in (Q10)
  var status: ParseStatus             // ok / ambiguous([candidates]) / notFound
}

struct VerseText { let translationID: String; let ref: VerseRef
                   let text: String; var addedWordRanges: [Range<String.Index>] }

struct VerseUnit {                    // one row of the passage; the unit of break decisions
  let id: Int                         // stable within the passage
  let primary: VerseText
  let secondary: [VerseText]          // 0, 1 or 2 (versification merges/splits)
  var warnings: [Warning]
}

struct Passage { let reference: Reference; var units: [VerseUnit]
                 var displayRef: [String: String] }  // per translation: "Притчи 9:1-6" / "Proverbs 9:1-6"

enum BreakDecision { case auto, newSlide, joinPrevious, alone }        // SPL-4
enum SplitMode { case onePerVerse, joinIfFits, joinOneLiners }       // SPL-1/2/3

struct SlidePlanInput {               // everything needed to rebuild a plan
  var mode: SplitMode
  var overrides: [Int: BreakDecision] // VerseUnit.id -> decision; empty = fully automatic
  var intraVerseSplits: [Int: [String.Index]] // SPL-5 manual/auto split points
  var referenceMode: ReferenceMode; var showVerseNumbers: Bool
}

struct PlannedSlide { let units: ClosedRange<Int>; let part: (index: Int, of: Int)? // partial verse
                      let boxTexts: [Role: NSAttributedString]; let label: String
                      let fit: [Role: FitResult]; var flags: Set<SlideFlag> }       // overflow, splitVerse

struct Group { let id: UUID; var name: String; var color: RGBA; let passageID: UUID }
struct SlidePlan { var group: Group; var input: SlidePlanInput; var slides: [PlannedSlide] }

enum Role: Hashable { case verse(Lang), reference(Lang) }; enum Lang { case l1, l2 }
struct ThemeMapping { let themeFile: URL; let themeSlideUUID: String
                      var boxes: [Role: BoxRef]           // element UUID + name
                      var metrics: [Role: BoxMetrics] }   // size, margins, font, para style
struct Job { var references: [Reference]; var translations: [Lang: String]
             var mapping: ThemeMapping; var plans: [SlidePlan] }  // Codable -> "service job" file later
```

### 7.3 How manual mode (SPL-4) is supported from the start

- **The automatic modes only produce default break decisions.** The planner always runs the same four steps:
  1. Compute `auto` decisions from `mode`.
  2. Apply `overrides` on top.
  3. Lay out the slides.
  4. Attach fit results.
- **The data path exists from Phase 1.** The MVP UI never writes `overrides`, but the path is unit-tested from Phase 1, and the CLI accepts `--break 3,5`.
- **Overrides are keyed by the stable `VerseUnit.id`, not by slide index.** So they survive changes of mode, theme or translation.
- **The planner is a pure function** of `(Passage, SlidePlanInput, ThemeMapping, Measurer)`. The preview can re-plan cheaply on every click (measurements are cached), and tests need no UI.
- **Manual choices never fail silently.** A forced "join" that overflows is kept but flagged `overflow`.

### 7.4 Other design rules

- **One styler output feeds measurement, preview and RTF.** This removes "the preview looked fine but the export is different" bugs.
- **Groups always get fresh UUIDs and no `application_group_identifier`.** This keeps groups with the same name independent (pending S1(a)).
- **Read-only toward ProPresenter.** We decode copies of the theme, prefs and Bibles. We never write under `~/Documents/ProPresenter` or `RenewedVision` (PL-4). Output goes to a folder you choose.
- **Measurer is a protocol.** Unit tests use a predictable fake. The real measurer is covered by the S2 reference test cases as a macOS-only regression test.
- **Two-language fit:** a slide fits when every verse box *and* every reference box fits. For SPL-3, a verse counts as a one-liner only if it measures as one line in every verse box.

---

## 8. Decisions you need to make

| # | Decision | Ref | Blocks |
|---|---|---|---|
| D1 | Approve **swift-protobuf** (+ `protoc-gen-swift`) and keeping the proto, alias and versification data in the repo | §5.3 | Phase 0 S3 |
| D2 | Run the **S1 import test** and make the **S2 fit reference presentation** (on the dev Mac and the Mac mini) | §6 | Phase 1 |
| D3 | **Who uses it**: only on the Mac mini, or Windows teammates too? This decides desktop-only vs desktop plus a later LAN web UI | Q7, PL-3 | Choosing the UI stack, before the Phase 2 UI |
| D4 | Mac mini details: macOS version, ProPresenter version, whether `Basic theme` exists there, which Bibles are installed | PL-1, PL-5 | Deployment target; Phase 1 testing |
| D5 | Verse source: installed ProPresenter Bibles, bundled public-domain texts, or both | Q9, SRC-3 | Phase 1 (default: installed `.rvbible`) |
| D6 | May the app read the theme files and ProPresenter prefs (read-only copies)? | Q4 | Phase 1 (assumed yes; already done during research) |
| D7 | Reference on joined slides: whole passage, or only that slide's verses | Q1, OUT-8 | Phase 1 default only; both modes are planned |
| D8 | Group colors: pick per group, automatic palette, or colors with a meaning | Q2, OUT-6 | Phase 1 default (palette); Phase 2 UI |
| D9 | Output target: a new `.pro` per service, or append to an existing presentation or playlist | Q5, OUT-12 | Phase 1 (default: new file); append is Later |
| D10 | Text clean-up defaults: `[added words]`, «» quotes, Psalm headings | Q11, SRC-6 | Phase 1 defaults |
| D11 | Translation pairs actually used (RU + KJ21? Ukrainian?) | Q3 | Phase 2 |
| D12 | Numbering of pasted references in two-language mode | Q10, IN-8 | Phase 2 |
| D13 | Verse too long for an empty box: split at a sentence, shrink, or flag | Q6, SPL-5 | Phase 2 |
| D14 | Fit safety policy if S2 shows small mismatches: how big a margin, or warn only | SPL-6 | Phase 1 |
| D15 | Blank first slide; translation name on the slide | Q8 | Phase 4 |
| D16 | ProPresenter API use (reading back, thumbnails, adding to a playlist) | Q12, OUT-14 | Phase 4 |
| D17 | Scope sign-off: Now / Later / Never for each requirement ID | REQUIREMENTS.md | Before Phase 1 |

---

### Key files for implementation

- `docs/research/prototype/scripts/make_test_pro.py`: the generator that clones the theme slide into a .pro. To be ported into `ProWriter`.
- `docs/research/prototype/work/fit/measure3.swift`: the validated TextKit fit model. Basis of `TextKitMeasurer` and the S2 test script.
- `docs/research/prototype/proto_autogen/presentation.proto`, `template.proto` (plus their imports): the schema subset for swift-protobuf code generation.
- `docs/research/prototype/bible_scripts/poc_lookup.py`: the `.rvbible` SQLite query and RST cleaner. To be ported into `RVBibleSQLiteSource`.
- `docs/research/prototype/Generated Bible Test.pro`: the file for the S1 import test.

**Environment notes:**
- Xcode 27.2 is at `/Applications/Xcode.app`, but `xcode-select -p` points to `/Library/Developer/CommandLineTools`. Use `DEVELOPER_DIR`, or run `sudo xcode-select -s` yourself.
- Swift 6.4.2, Homebrew `protoc`, Python 3.11 and Node 26 are installed.
- The Swift Testing frameworks are included in the Command Line Tools.
