---
date: 2026-12-07
kind: literature
---

# Open-source libraries that write ProPresenter `.pro` files

Question: does an existing library already write ProPresenter 7+ presentations (`.pro`, protobuf `rv.data.Presentation`; ProPresenter is now numbered 17–22), so that the Swift app does not need its own writer?

Short answer: no library is ready to drop into a Swift app and write Bible-verse presentations. The schema is well maintained and already available as Swift types. Several projects in other languages write full presentations, and they make good references. The plan is to use the generated Swift types and write a thin builder of our own (see [Recommendation](#recommendation)).

## Method

- GitHub repository search for: `propresenter protobuf`, `propresenter7`, `propresenter 7`, `pro7 proto`, `propresenter bible`, `propresenter swift`, `propresenter python`, `propresenter lyrics`, `propresenter converter`, `propresenter export`, `propresenter generator`, `propresenter song`, `propresenter openlp`, `propresenter rust`, `propresenter .pro`, `proBundle`, `topic:propresenter`, `propresenter in:readme protobuf`, and a few more.
- Registries:
  - npm search `propresenter`;
  - crates.io search `propresenter`;
  - NuGet search `propresenter`: 0 hits;
  - Swift Package Index search `propresenter`: "No packages found";
  - pub.dev and Packagist checked for the packages named below.
  - PyPI search is behind a browser challenge, so only exact package names were tried; `pp7stubs` is the only hit.
- For each candidate: the GitHub API (`stargazers_count`, forks, open issues, license, `pushed_at`, `archived`, contributors with anonymous ones counted, tags, releases), the README, the file tree, and some of the source. No code was cloned, installed or run.
- Numbers are as of 2026-12-07. None of the repos is archived.

Confidence:

- `confirmed`: seen in the GitHub API, in a registry, or in the repo's source.
- `likely`: reported by two independent sources, but not observed by us.
- `unverified`: a claim from a README that we did not check in the source.

## Ranked table

Ranked by fit for a native macOS Swift app that writes new presentations.

| # | Repo | Lang | ★ | Forks | Last push | License | Writes PP7+ `.pro` | Use for us |
|---|---|---|---|---|---|---|---|---|
| 1 | [jterhorst/propresenter-auto-dump](https://github.com/jterhorst/propresenter-auto-dump) | Swift (generated) | 0 | 0 | 2026-12-06 | MIT | Types only | **Dependency or vendored source:** the generated Swift types |
| 2 | [greyshirtguy/ProPresenter7-Proto](https://github.com/greyshirtguy/ProPresenter7-Proto) | `.proto` | 121 | 20 | 2026-12-02 | MIT | Schema only | **Schema source:** generate the Swift types ourselves |
| 3 | [davbeck/pro-crud](https://github.com/davbeck/pro-crud) | Swift | 1 | 0 | 2026-11-15 | MIT | Yes (create, edit, render) | Reference; a dependency only if we target macOS 26 |
| 4 | [greyshirtguy/Pro7ChordEditor](https://github.com/greyshirtguy/Pro7ChordEditor) | C# + Swift | 17 | 5 | 2026-10-17 | MIT | Edits existing songs | Swift reference: RTF, library paths, safe saving |
| 5 | [ioanlucut/bes-propres7-migrator](https://github.com/ioanlucut/bes-propres7-migrator) | TypeScript | 5 | 0 | 2026-09-29 | Apache-2.0 | Yes (groups, arrangement, RTF) | Reference: closest to our job, in production since 2023 |
| 6 | [bussnet/propresenter7-php-lib](https://github.com/bussnet/propresenter7-php-lib) | PHP | 1 | 1 | 2026-08-29 | MIT (file; GitHub says NOASSERTION) | Yes (songs, playlists, bundles, themes) | Reference: the most complete format docs |
| 7 | [capitalchurchtech/propresenter-bundle](https://github.com/capitalchurchtech/propresenter-bundle) | JavaScript | 0 | 0 | 2026-11-05 | MIT | Edits; theme slide → cue | Reference: text-box settings, unknown-field guard |
| 8 | [rubysworld/propresenter-protobuf](https://github.com/rubysworld/propresenter-protobuf) | TypeScript | 1 | 0 | 2026-02-18 | none (README says MIT, no LICENSE file) | Yes (sections → groups) | Reading only; the code can't be reused |
| 9 | [sun92122/propresenter-js](https://github.com/sun92122/propresenter-js) | JavaScript | 0 | 0 | 2026-09-07 | MIT | Yes (encode from a simple model) | Weak reference |
| 10 | [eugenius1/presenter-garage](https://github.com/eugenius1/presenter-garage) | TypeScript | 0 | 0 | 2026-12-02 | GPL-3.0 | Edits existing files | Reading only (GPL); watch it for PP22 workspace findings |
| 11 | [Anagaion/ChordPresenter](https://github.com/Anagaion/ChordPresenter) | Python + Tauri | 4 | 1 | 2026-10-22 | MIT | Yes (hand-rolled bytes) | Avoid as a base |
| 12 | [ChrisMBarr/ProPresenter-Parser](https://github.com/ChrisMBarr/ProPresenter-Parser) | TypeScript | 6 | 3 | 2026-09-06 | MIT | **No** (PP7 read only) | Not useful for writing |
| — | Small generators, see [Others](#others) | various | 0–7 | — | — | mixed | Template-based | Not useful |
| — | Bible tools, see [Bible tools](#bible-tools-not-pro-writers) | Python | 3–90 | — | — | none | No (they write `.rvbible`) | Not useful; red flags |

Every row is `confirmed` from the GitHub API on 2026-12-07, except the "Writes" and "Use for us" columns. Those come from the READMEs and the file trees, and each verdict below says how far they were checked.

## Format change in ProPresenter 22 (affects every option)

ProPresenter 22 seems to have moved the library out of `.pro` files. `likely`.

- **pro-crud's format doc:** PP22 "uses a native SQLite/Loro workspace store", and `.pro` / `.probundle` are interchange files for import and export ([TopLevelFileFormats.md](https://github.com/davbeck/pro-crud/blob/main/Docs/Format/TopLevelFileFormats.md)).
- **A user report of 2026-11-30** ([Pro7ChordEditor#12](https://github.com/greyshirtguy/Pro7ChordEditor/issues/12)): with the PP22 cloud workspace, the library loads from `~/Library/Application Support/RenewedVision/ProPresenter/Workspaces/<uuid>`. A `.pro` changed on disk is not seen. The same file imported by hand shows correctly.

What this means:

- The `.pro` encoding is still the one to write. `confirmed`: the schema still has `rv.data.Presentation` at 22.1.
- Dropping a file into the `Libraries` folder may not work on PP22. Delivery through `Import` or a `.probundle` is safer. This needs checking on the user's own machine and ProPresenter version.

## Verdicts

### 1. jterhorst/propresenter-auto-dump

[Repo](https://github.com/jterhorst/propresenter-auto-dump).

- **What it is:**
  - A Swift package, `ProPresenterProtos`, containing `.pb.swift` files that swift-protobuf generated from the protos it extracts from each ProPresenter release. `confirmed`
  - It also ships C++ and Ruby output. `confirmed`
  - Types are named `Rv_Data_Presentation`, `Rv_Data_Color`, and so on. `confirmed`
- **Version tracking:**
  - A weekly GitHub Action asks Renewed Vision's upgrade API for the newest build, downloads the app, extracts the protos and regenerates the code. `confirmed`
  - There are semver tags per ProPresenter version: `21.2.0`, `21.3.0`, `21.4.0`, `22.0.0`, `22.0.1`, `22.1.0`. `confirmed`
  - The bot committed 22.1 (build 369164326) on 2026-12-06. `confirmed`
- **Quality:**
  - `swift-tools-version: 5.9`, depends on `swift-protobuf` from 1.28.0. `confirmed`
  - One XCTest file. It checks enum raw values and default values. There is no round-trip against a real `.pro`. `confirmed`
  - No GitHub releases; tags only. 2 contributors: the maintainer and the bot. `confirmed`
- **Trust:**
  - The maintainer owns WorshipKit, a commercial ProPresenter tool, and says they use a version of this repo there. `unverified`
  - 0 stars. Started 2026-02-22.
- **Fit:**
  - Usable directly as an SPM dependency pinned to the tag that matches the user's ProPresenter.
  - It gives types only. Building a valid presentation (UUIDs, cue groups, RTF text) stays our work.
- **Risk:** one maintainer who could stop. Copying the generated files (MIT) into our repo removes that risk.

### 2. greyshirtguy/ProPresenter7-Proto

[Repo](https://github.com/greyshirtguy/ProPresenter7-Proto).

- **What it is:**
  - The community schema. Every other project here builds on it. `confirmed`
  - `autogen-proto/` holds 177 files at ProPresenter 22.1 (build 369164326, committed 2026-12-02). `confirmed`
  - Older snapshots: `proto/` (hand-made, PP7 era), `Proto 7.16`, `Proto7.16.2`, `Proto 19beta`. `confirmed`
- **Messages:**
  - `presentation.proto`, `cue.proto`, `slide.proto`, `presentationSlide.proto`, `graphicsData.proto`, `groups.proto`, `template.proto`, `color.proto`. These cover a whole presentation: groups with colors, slides, text elements and templates. `confirmed`
  - It covers read and write; there is no code. `confirmed`
- **How it tracks new versions:**
  - A nightly action (`0 2 * * *`) compares the Homebrew `propresenter` cask version with `autogen-proto/version.txt`.
  - When they differ, it installs ProPresenter and runs [protodump](https://github.com/arkadiyt/protodump) over its binaries. `confirmed`
  - It was added by Bevan Kay on 2026-06-30. `confirmed`
- **Accuracy:**
  - The protos are taken from the descriptors compiled into the app, not guessed. Field names and numbers should therefore match ProPresenter exactly. `likely`
  - `presentation.proto` declares `option swift_prefix = "RVData_"`, which suggests that ProPresenter itself uses swift-protobuf. `likely`
- **Quality:**
  - 121 stars, 20 forks, 3 contributors, no releases or tags. `confirmed`
  - Open issues `confirmed`:
    - [#11](https://github.com/greyshirtguy/ProPresenter7-Proto/issues/11): no themes proto in 2025. A `Theme` message exists in later dumps, per pro-crud and php-lib.
    - [#10](https://github.com/greyshirtguy/ProPresenter7-Proto/issues/10): the maintainer did "not check confirmed" the 19 beta dump.
- **License:** MIT, added after [#8](https://github.com/greyshirtguy/ProPresenter7-Proto/issues/8). `confirmed`
  - The schema itself was extracted from Renewed Vision's binary. The legal position of that is not assessed here. `unverified`
- **Fit:**
  - The best upstream. `protoc --swift_out` over `autogen-proto/` gives the same types as #1, generated under our control.
  - `protoc --decode rv.data.Presentation` is also the debugging tool for comparing our output with a file saved by ProPresenter.

### 3. davbeck/pro-crud

[Repo](https://github.com/davbeck/pro-crud).

- **What it is:**
  - A macOS CLI, plus a `ProCRUDCore` Swift library product. `confirmed` (Package.swift)
  - It can create, inspect, edit, render and validate presentations, themes and playlists. `unverified` (README)
  - Cue-group editing covers name, color, hotkey, membership and arrangements. `unverified` (README)
  - Other features: `--target-version 21|22` output profiles, Theme template application, and preserving unknown protobuf fields. `unverified` (README)
  - It vendors the greyshirtguy protos, a PP21 proto set and a PP22 `schema.pb`, with PP22 fixtures. `confirmed` (tree)
- **Quality:**
  - CI: `tests.yml` and `swiftformat.yml`. Snapshot tests. `confirmed`
  - 87 commits. Releases v0.1.0 (2026-08-27), v0.2.0 (2026-09-20), v0.3.0 (2026-11-10). The binary is signed and notarized. `confirmed` / `unverified`
  - One human maintainer; branch names point to AI-assisted work. `confirmed`
- **Constraints:**
  - `platforms: [.macOS(.v26)]`, Swift tools 6.3. `confirmed`
  - Dependencies: swift-protobuf, loro-swift, a system SQLite module, SecretsManager, AppKit and AVFoundation. `confirmed`
  - That is heavy for writing a few slides.
- **Fit:**
  - The most complete Swift implementation found. It is also the only one with real PP22 research, including the storage change above.
  - As a dependency, it is only possible if the app targets macOS 26+, and it brings in far more than we need.
  - As a reference (MIT), it is very valuable: how it builds a presentation, groups and colors, Theme templates, and the PP21 vs PP22 differences.

### 4. greyshirtguy/Pro7ChordEditor

[Repo](https://github.com/greyshirtguy/Pro7ChordEditor).

- **What it is:**
  - The proto author's own app. It edits chords on existing songs in a ProPresenter library. `confirmed` (README)
  - The Mac version is a Swift package, `mac/Core`, with `ChordRules`, `ProFormat` (generated with swift-protobuf, the only dependency), `Song` and `AppViews`. It needs macOS 15. `confirmed`
- **Quality:**
  - 12 releases. CI for Mac and Windows. Test vectors in `testdata/`. `confirmed`
  - Open bug [#12](https://github.com/greyshirtguy/Pro7ChordEditor/issues/12): edits don't reach PP22 cloud workspaces. `confirmed`
- **Fit:** it does not create presentations. It is the best Swift reference for:
  - the CocoaRTF text in `Graphics_Text.rtf_data`;
  - finding the library;
  - saving safely.

### 5. ioanlucut/bes-propres7-migrator

[Repo](https://github.com/ioanlucut/bes-propres7-migrator).

- **What it is:**
  - It compiles plain-text songs into `.pro` files: one cue per section, one cue group per cue, an arrangement in the sung order, and RTF text with non-ASCII escaping. `confirmed` (format doc)
  - It has built a church library of about 1,900 songs since March 2023. `unverified`
- **Quality:**
  - CI (`ci.yml`). Snapshot tests of the RTF converter. `confirmed` / `unverified`
  - Typed code from `ts-proto`. 1 contributor. `confirmed`
- **Fit:**
  - The design is closest to ours: generate text slides into groups.
  - Its [format doc](https://github.com/ioanlucut/bes-propres7-migrator/blob/main/docs/propresenter-format.md) is a short, concrete map from a song to a `Presentation`, and covers RTF pitfalls for Cyrillic-like scripts: the space swallowed after a control word.
  - Apache-2.0 lets us port the logic, with attribution.

### 6. bussnet/propresenter7-php-lib

[Repo](https://github.com/bussnet/propresenter7-php-lib).

- **What it is:**
  - It reads, modifies and generates `.pro`, `.proplaylist`, `.probundle` and Theme folders. `unverified` (README)
  - It writes translations (two languages on one slide), per-slide font, size, color and outline, and arrangements. `unverified` (README)
- **Quality:**
  - It claims "495 tests" in the text, but its badge says 369: an inconsistency. `confirmed` (README)
  - "Verified against ProPresenter 7.16+". `unverified`
  - Not found on Packagist. `confirmed`
  - It says songs do not round-trip byte-for-byte, because fields unknown to the schema are dropped. `unverified`
- **Fit:**
  - PHP, so reference only.
  - [`doc/formats/pp_song_spec.md`](https://github.com/bussnet/propresenter7-php-lib/tree/main/doc/formats) is the most thorough written description of the song format we found.
  - The translation-slide feature is relevant if we ever show two languages.

### 7. capitalchurchtech/propresenter-bundle

[Repo](https://github.com/capitalchurchtech/propresenter-bundle).

- **What it is:**
  - Node, with no build step. It reads and checks `.pro`, `.probundle` and `.protheme`.
  - It edits text "the way ProPresenter writes": RTF and font ranges, alignment, fit, line spacing, lists.
  - `themeSlideAsCue` turns a theme slide into a presentation slide. `unverified` (README)
- **Safety:** it counts fields the schema can't read and refuses to change a file that holds them. `unverified`
  - The schema is pinned to greyshirtguy 21.4. `confirmed` (README)
- **Quality:**
  - 6 releases. Not on npm; it is marked private. Fixtures are generated from invented text. `confirmed`
- **Fit:**
  - A reference for theme-to-slide mapping and text-box settings.
  - The unknown-field guard is a good idea to copy.

### 8. rubysworld/propresenter-protobuf

[Repo](https://github.com/rubysworld/propresenter-protobuf).

- **What it is:**
  - TypeScript `createPresentation({sections: [{name, slides}]})`: groups and slides with chords and CCLI. `confirmed` (README)
  - The greyshirtguy protos come in as a git submodule. `confirmed`
- **Quality:**
  - One `src/test.ts`. No CI. 1 contributor. Inactive since 2026-02-18. `confirmed`
  - `scripts/generate-proto.ts` is referenced but missing. `confirmed`
- **Red flags:**
  - There is no LICENSE file. GitHub reports none, so the code can't be reused even though the README says MIT. `confirmed`
  - `samples/` holds a `.pro` of a commercial song. `confirmed`
- **Fit:** reading only.

### 9. sun92122/propresenter-js

[Repo](https://github.com/sun92122/propresenter-js). Published on npm as `propresenter-js` 1.3.0.

- **What it does:** encodes and decodes `.pro` through a simple `ProFormat` model (name, groups, arrangements, slides). `unverified`
- **Activity:** written over 3 days in September 2026; 1 contributor. `confirmed`
- **Verdict:** too young to trust. A weak reference.

### 10. eugenius1/presenter-garage

[Repo](https://github.com/eugenius1/presenter-garage). Published on npm as `presenter-garage-mcp` 0.4.0.

- **What it does:**
  - A web app, a CLI and an MCP server that lint and fix the text of existing `.pro` files.
  - It checks each write against the schema and reads it back. `unverified`
- **Activity:** CI and codecov. 4 releases. 28 open issues, several about writing into PP22 workspaces (#110, #113). `confirmed`
- **License:** GPL-3.0. Its code can't go into a non-GPL app.
- **Verdict:** worth watching for PP22 workspace findings.

### 11. Anagaion/ChordPresenter

[Repo](https://github.com/Anagaion/ChordPresenter).

- **What it does:**
  - `create_pro_song.py` hand-encodes protobuf varints and length-delimited fields.
  - It uses a fixed RTF header with one hard-coded theme font, instead of generated types. `confirmed`
- **Red flag:** it fetches lyrics from Ultimate Guitar, Genius, AZLyrics and others. `confirmed` (README)
- **Verdict:**
  - Fragile against schema changes.
  - Tests cover chord parsing, not the `.pro` output. `unverified`
  - Avoid as a base.

### 12. ChrisMBarr/ProPresenter-Parser

[Repo](https://github.com/ChrisMBarr/ProPresenter-Parser). Published on npm as `propresenter-parser` 1.1.1.

- **What it does:** the README's table says PP7 is "Parse/Read ✅, Build/Write 🚫". It builds only PP5 and PP6 XML. `confirmed`
- **Sibling project:** [ChrisMBarr/LyricConverter](https://github.com/ChrisMBarr/LyricConverter) (29 ★, no license) does not write PP7 either. It says PP6 files it makes can be imported into PP7. `unverified`
  - The PP6 path is a possible fallback, but it would lose PP7-only features.

### Others

These writers of PP7 `.pro` files are small, usually built on a template `.pro`, and not worth depending on:

- [Joelkott/pro-file-generator](https://github.com/Joelkott/pro-file-generator) (0 ★, MIT, Python, one day in 2025-12). It copies a template `.pro` and adds colored groups.
- [cgarwood/propresenter-presentation-builder](https://github.com/cgarwood/propresenter-presentation-builder) (7 ★, no license, Electron, last push 2024-03, "not currently stable").
- [tylertech01/propresenter-slide-builder](https://github.com/tylertech01/propresenter-slide-builder) (0 ★, no license, Next.js).
- [sftchurch/txt2pro](https://github.com/sftchurch/txt2pro) (1 ★, MIT).
- [dimjer/propresenter-bilingual-songs](https://github.com/dimjer/propresenter-bilingual-songs) (1 ★, MIT).

Bindings of the greyshirtguy protos in other languages. All are stale or have no license, and none adds a writer:

- [2esword/pp7stubs](https://github.com/2esword/pp7stubs): PyPI `pp7stubs` 7.16.2, 2024-06-26, MIT.
- [jdtcdr/propresenter-proto-dart](https://github.com/jdtcdr/propresenter-proto-dart): MIT, 2024-04; not on pub.dev.
- [scoutchorton/propresenter-rs](https://github.com/scoutchorton/propresenter-rs): no license, 2024-08.
- The crate [`propresenter`](https://crates.io/crates/propresenter) 0.1.0: 2023-10-31, MIT OR Apache-2.0. Its GitLab repo did not answer the API. `unverified`
- [bevanjkay/propresenter-protobuf](https://github.com/bevanjkay/propresenter-protobuf): proto dumps only, no license.
- [SuperMarioDaBom/Pro7-proto-go](https://github.com/SuperMarioDaBom/Pro7-proto-go): 2021, no license.

Found by the searches, but they don't write files:

- [davbeck/swift-propresenter](https://github.com/davbeck/swift-propresenter) (Swift, MIT): a client for ProPresenter's local HTTP API.
- [alxpark/propresenter-mcp](https://github.com/alxpark/propresenter-mcp) (19 ★): HTTP API.
- [MxU-Engineering/mxu-slides](https://github.com/MxU-Engineering/mxu-slides) (45 ★, PolyForm Shield, not open source): imports `.pro` only.
- [Kalradia/AdventistHymnal](https://github.com/Kalradia/AdventistHymnal) (14 ★): writes `.txt` for import.

### Bible tools (not `.pro` writers)

These install Bibles into ProPresenter's own Bible feature (`.rvbible`, which is USX in a zip). They don't make presentations. All three have no license, so their code can't be reused.

- [martijnlentink/propresenter-custom-bibles](https://github.com/martijnlentink/propresenter-custom-bibles):
  - 90 ★, 28 forks, last push 2025-10-05, 18 releases. `confirmed`
  - **Red flag:** it downloads translations from bible.com (YouVersion) and converts them. Many of them are under copyright. `confirmed` (README)
- [SlowBroshka/ProPresenterBibles](https://github.com/SlowBroshka/ProPresenterBibles):
  - 17 ★, last push 2025-02-19.
  - **Red flag:** it commits ready `.rvbible` / `bible.db3` files of modern Russian translations (NRT, IBS, BTI). `confirmed` (tree)
  - It is still useful as a hint that ProPresenter's built-in Synodal text has errors.
- [davimmt/propresenter7-ptbr](https://github.com/davimmt/propresenter7-ptbr): 3 ★. **Red flag:** it scrapes bibliaonline.com.br. `confirmed` (README)

## Recommendation

**Generate the Swift types from the proto definitions and write our own thin builder.** Don't adopt a whole library.

1. **Types.** Take `autogen-proto/` from [greyshirtguy/ProPresenter7-Proto](https://github.com/greyshirtguy/ProPresenter7-Proto), at the user's ProPresenter version, and generate Swift with `protoc-gen-swift`.
   - Commit both the protos and the generated files, so that a ProPresenter update never changes our build silently.
   - [jterhorst/propresenter-auto-dump](https://github.com/jterhorst/propresenter-auto-dump) at an exact tag is an equal shortcut. It is the same schema, already generated, MIT, and also safer when vendored.
2. **Builder.** Write only what Bible slides need: `Presentation` → cue groups (name, color) → cues → slide → text element with CocoaRTF. Follow, in this order:
   - [bes-propres7-migrator's format doc](https://github.com/ioanlucut/bes-propres7-migrator/blob/main/docs/propresenter-format.md);
   - pro-crud's source;
   - Pro7ChordEditor's RTF code;
   - php-lib's song spec.
3. **Check every output** with `protoc --decode rv.data.Presentation` against a file that ProPresenter itself saved. Keep the unknown-field idea from propresenter-bundle: refuse to write when the template has fields our schema can't read.
4. **Settle PP22 delivery first.** Writing into `Libraries` vs `Import` vs `.probundle` decides more of the design than the library choice does (see [the PP22 section](#format-change-in-propresenter-22-affects-every-option)).

Adopting [davbeck/pro-crud](https://github.com/davbeck/pro-crud) as a dependency is the only "use a library" option for Swift. It is worth discussing only if the app can require macOS 26 and we want its theme and template features. It still carries the risks of a single maintainer and a three-month-old project.

Writing all of this from zero, without the community schema, is not worth it. The schema is free, MIT-licensed, and updated automatically within a day of each ProPresenter release.

## Who maintains ProPresenter7-Proto — `confirmed` (GitHub API, 2026-12-07)

- **Owner:** `greyshirtguy`, Dan Owen (Wodonga, Australia).
  - On GitHub since 2012, with 59 followers and 31 public repos.
  - Almost all of those repos are ProPresenter tools: Pro7ChordEditor, remotes, OSC bridges, ProToPPTX, a ProPresenter clone for Linux.
  - Most likely a church tech volunteer who has worked on ProPresenter since version 6.
- **Activity:**
  - The repo was created in 2020: 121 stars, 20 forks, 21 watchers, 5 open issues.
  - Contributors: greyshirtguy (63 commits), the `github-actions` bot (4) and Bevan Kay (2).
- **How `autogen-proto/` is made:**
  - A nightly GitHub Action (`update.yml`) checks the Homebrew cask version of ProPresenter.
  - On a new version, it installs ProPresenter and runs `protodump` on its executables. `protodump` extracts the protobuf descriptors compiled into the app.
  - So the `.proto` files are ProPresenter's own schema, with its field names and numbers, not guesses. The hand-written `proto/` folder is the older, guessed version.
- **Co-maintainer:** Bevan Kay, who set up the workflow, is a Homebrew lead maintainer (183 followers).
- **Our own check:** all 6 local files decode with 0 unknown fields and re-encode byte-identical ([format](2026-12-07-pro-file-format.md)).
- **Supply-chain risk:** low. The repo holds data definitions only, no code we would run. We copy the `.proto` files into our repo at a pinned version and generate the Swift code ourselves.
- **Limits:**
  - It is unofficial: Renewed Vision does not support it, and the README says so.
  - It describes the format but not ProPresenter's checks on import. Our import test covers those.
