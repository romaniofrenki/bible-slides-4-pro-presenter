# Format

`ProPresenterFormat` is the one module that knows ProPresenter's file format ([0005](../decisions/0005-domain-model-and-one-format-module.md)). It uses the generated types of [schema](schema.md) directly and gives the rest of the app the model of [model](model.md). It reads themes and writes presentations.

## Reading a theme (`ProThemeFile`)

```swift
let file = try ProThemeFile(contentsOf: url)   // or ProThemeFile(data:)
file.theme                                      // a SlidesCore Theme
```

- **What it reads:** a theme's `Theme` file, an `rv.data.Template.Document`. It reads bytes it is given; it never writes anywhere.
- **Layouts:** one `Layout` per theme slide, in the file's order: the slide's name, its base slide's UUID and size.
- **Boxes:** one `Box` per element that has text, in the element order. Shapes and images without text are skipped.
- **Style:** from the element's text:
  - font name and size, the solid text fill as the color, kerning and capitalization from its `attributes`;
  - alignment, line height multiple, line spacing, paragraph spacing before and after (`paragraph_spacing`) and default tab interval from `attributes.paragraph_style`;
  - vertical alignment, margins and scale behavior from the text itself.
- **Shrinking:** `shrinksTextToFit` is true for `SCALE_FONT_DOWN` and `SCALE_FONT_UP_DOWN` only ([model](model.md#theme-sourcesslidescoretheme)).
- **Mapping choices:** `ALIGNMENT_NATURAL` reads as left (both write the same RTF). A text fill that isn't solid (gradient, cut-out, media) reads as white, ProPresenter's default text color. An enum value the schema doesn't know reads as the default (left, top, no capitalization).
- **The decoded file is kept** inside the module, because the writer copies the theme's layout slides from it ([writing](#writing-a-presentation-propresentationfile)).

### Not a theme

`ProThemeFile.readCopy(of:into:)` is how the command-line tool and the app read a theme (PL-2): it empties the given folder, copies the file into it and reads the copy. It throws `ProThemeFileError.notFound` when nothing is at the file's path, `.unreadable` when the file is there but can't be copied or read (a folder, for example), `.notAllowed` when the file system refuses it (macOS's privacy rules for a folder such as Documents, or the file's permissions), and what `ProThemeFile(data:)` throws. Each says its own `sentence(themeFile:)`: `can't find the theme file "Theme"`, `can't read the theme file "Theme"`, `not allowed to read the theme file "Theme"`, `the theme file "Theme" can't be used: <reason>`.

`ProThemeFile(data:)` throws `ProThemeFileError.notATheme(reason)`, with a reason in words for the user (lowercase and without a full stop, since it ends the sentence: `the theme file "Notes.txt" can't be used: it can't be read as a ProPresenter theme`), when:

- the bytes don't decode as a theme document (random bytes, most other files);
- the document has no theme slides (empty data decodes as an empty document);
- a slide has no base slide with a UUID. Another ProPresenter file, such as a presentation, can decode as a theme without an error, but whatever lands in its slides is bytes of other fields, with no base slide.

Unknown fields don't make a file "not a theme": a theme saved by a newer ProPresenter may carry some, and they are kept.

`ProThemeFile(contentsOf:)` passes on the file system's error when the file can't be read.

## Writing a presentation (`ProPresentationFile`)

```swift
let bytes = try ProPresentationFile.data(for: deck, themeFile: file)   // .pro bytes (rv.data.Presentation)
```

It writes the file the way ProPresenter's Bible panel builds its own slides: it copies the theme's layout and changes only what it must (OUT-1, OUT-2). It returns bytes and writes nothing to disk, and only bytes the [validator](#checking-a-presentation-issuesinthemefile) finds nothing wrong with. `makeUUID:` (default `UUID()`) gives every new UUID; tests pass a counter.

- **Top level:** exactly `application_info`, `uuid`, `name` (the deck's), `background` (color with alpha 1), `chord_chart` (platform macOS), `cue_groups`, `cues`, `ccli` (empty) and `timeline` (duration 300): the field set of the file ProPresenter imported in spike S1.
- **Groups:** one cue group per `DeckGroup`, in deck order: a new UUID, the name, the color only when the deck gives one, an empty hot key, and **no `application_group_identifier`**, so two groups with the same name stay independent. Its `cue_identifiers` list its slides' cues in order.
- **Cues:** one per slide, in deck order, with the fields of a cue ProPresenter's Bible panel makes: a UUID, completion action `LAST`, an empty hot key, enabled, and one enabled `PRESENTATION_SLIDE` action with its own UUID and the slide's label. The action holds the slide and a chord chart with platform macOS.
- **The slide** is a deep copy of the layout's base slide from the theme file. The slide and every element get a fresh UUID (uppercase), and references between a slide's elements follow: the slide's build order, each element's builds, and its data links to another element (alternate text, alternate fill, visibility conditions) point at the new UUIDs. A reference to anything that isn't an element of the same slide stays as it is. For each box the `DeckSlide` mentions:
  - `rtf_data` is the RTF of `Styler.writtenString` with the box's style, written by Cocoa with no document attributes. That reproduces ProPresenter's bytes ([RTF](../research/2026-12-07-rtf-through-nsattributedstring.md)); an empty `BoxText` gives Cocoa's empty-string RTF, which is what ProPresenter writes for an empty slot;
  - `custom_attributes` are dropped, as ProPresenter drops them;
  - the bounds become the `DeckBox`'s frame when it sets one (OUT-18).

  Everything else, in mentioned and unmentioned elements alike, is the theme's: fonts, attributes, fill, stroke, shadows, margins, the placeholder text of boxes the slide doesn't mention.
- **Version stamp:** `application_info` says ProPresenter at the [target version](#the-propresenter-version-propresenterversion) (21.2, build `352452646`), on macOS at the version the app runs on.

### Errors

`data(for:themeFile:)` throws `ProPresentationFileError`, each with its own `sentence(themeFile:)` (`the theme file "Theme" has no layout U1, which the deck uses`; a failed format check lists its issues):

- `unknownLayout(id)`: a group names a layout the theme doesn't have;
- `unknownBox(id, layout:)`: a slide names a box its layout doesn't have (box IDs are checked in sorted order, so the same deck always names the same box);
- `fontNotFound(name)`: a mentioned box's font is not installed (from the styler). A box the slide doesn't mention is copied, not styled, so its font isn't needed;
- `invalid(issues)`: the validator found something wrong with the written bytes. There is no way to get unchecked bytes from the writer.

## Checking a presentation (`issues(in:themeFile:)`)

```swift
let issues = ProPresentationFile.issues(in: bytes, themeFile: file)   // [ProPresentationIssue]; empty means valid
```

The writer runs it on its own output; it runs the same way on any bytes. Each `ProPresentationIssue` has a `kind`, the `group` name and the `slide` number within the group (from 1) when it is in one, and a `description` in words. Issues come in file order: the presentation's own, then each group's slides, then the cues no group lists (checked too, without a group).

| Kind | What it checks | Why |
|---|---|---|
| `undecodable` | The bytes decode as an `rv.data.Presentation`. If not, it is the only issue | ProPresenter can't read it either |
| `unknownFields(path:)` | No field the schema doesn't know outside the slides: in the presentation, groups, cues, actions and the holder around the slide. The path runs from the presentation (`cues.actions.label.999`); only the first unknown step is reported. Inside a slide, unknown fields are judged by the layout comparison alone: they must be exactly the theme's | A field we don't know is a field we didn't mean to write. A theme saved by a newer ProPresenter may carry fields we don't know; the copies carry them, and refusing them would refuse every export |
| `cueShape(missing:extra:)` | Each cue's wrapper (cue, action, label, the slide's holder; the slide's contents aside) sets exactly the field paths of the cues ProPresenter's Bible panel makes (`BibleCueShape`) | S1: a cue with that shape imports; any other shape is untested |
| `slideMatchesNoLayout` | Each slide equals one of the theme file's layouts once both are normalized: slide and element UUIDs and the references between elements blanked, RTF and `custom_attributes` removed, bounds removed. Unknown fields count: one the layout doesn't have fails here | The writer changes nothing else; comparing with the theme file passed in lets any theme (TH-3) pass, and frames moved by OUT-18 stay valid |
| `duplicateUUID(id)` | The UUIDs of the presentation, groups, cues, actions, slides and elements are all different. Reported where the UUID is used the second time | ProPresenter links by UUID |
| `unreadableRTF(box:)` | Every non-empty `rtf_data` parses as RTF (`NSAttributedString(rtf:)`). Cocoa's RTF of an empty text parses | ProPresenter shows the RTF |
| `cueReference(id)` | Every cue UUID a group lists names a cue, no cue is listed twice (in one group or across groups), and every cue is listed by a group. A bad listing is reported at its group and position; an unlisted cue without a group | Groups show their slides only through `cue_identifiers`; a dangling, doubled or lost cue is a slide shown wrong or not at all |

**The reference shape** (`BibleCueShape`, internal) is a list of 16 required field paths, names only, no values: `uuid`, `completion_action_type`, `hot_key`, `isEnabled`, and the action's `uuid`, `label`, `isEnabled`, `type` and `slide.presentation` with `base_slide` and `chord_chart.platform` (each with its parent paths). Six are allowed but not needed: the label's `text` (every Bible-panel cue has one, but proto3 writes no empty string, so an empty label has none) and a label color (`actions.label.color` and its channels; ProPresenter lets the user color a label). Field paths come from the message's text form (`FieldPaths`): a repeated field gives one path, an unknown field shows as its number.

**Normalizing** lives in `SlideCopier.normalized`, next to the copy, and uses the same list of places where elements refer to each other as the relinking, so the two can't drift apart.

## The ProPresenter version (`ProPresenterVersion`)

```swift
ProPresenterVersion.target        // 21.2, build 352452646: what files are stamped with
ProPresenterVersion.installed()   // the newest ProPresenter on this Mac, or nil
ProPresenterVersion.check()       // .matches, .differs(installed:) or .notInstalled
```

- **Target (PL-3):** the version installed on the development Mac. `target` is the one place the number lives; the writer's `application_info` reads it, and the executables read it to show it. `description` is `21.2` (with a patch, `21.2.1`); the build is left out.
- **Installed:** `installed(in:)` looks at the `*.app` bundles directly in the folders given (default `applicationFolders`: `/Applications` and `~/Applications`), and keeps those whose `CFBundleIdentifier` is `com.renewedvision.propresenter`. The folder name says nothing: 21.2 installs as `ProPresenter 14.20.03.app`. The version is `CFBundleShortVersionString` (`21.2` reads as 21.2.0), the build `CFBundleVersion`. A bundle whose `Info.plist` or version can't be read is skipped. Of several, the highest version wins (major, minor, patch, then the build compared as a number). It only reads.
- **Check:** compares major, minor and patch with the target; another build of 21.2 matches. `Check.sentence` says it as the tool's first line (`writes for ProPresenter 21.2; installed: the same`). A different version and no ProPresenter at all are values, never errors: the app shows them as a warning (the app epic).

## Fixtures (`ProPresenterFixtures`)

`BasicThemeFixture` builds a look-alike of the church's `Basic theme` in code: the layouts `BibleVerses Regular` and `BibleVerses Double Lang` with the frames, font sizes and alignments of the real theme (the box table in the [format note](../research/2026-12-07-pro-file-format.md#text-boxes-in-basic-themetheme-212-16-theme-slides)), `HelveticaNeue`, white, margins 0, scale behavior none, line height multiple 1, default tab interval 84. Each box carries placeholder RTF and an original-font custom attribute, as the real boxes do. The ids are made up and the placeholder words are our own: nothing is copied from the user's file, so tests run anywhere. Only tests depend on this target.

`SecondThemeFixture` is a theme unlike `Basic theme`, for mappings other than the built-in ones (TH-3, TH-4), built with the same helpers: `Announcement` (one unnamed, middle-aligned box), `Scripture` (`Heading`, a small box on top; `Passage`, the large verse box; `Source` under it) and `Scripture Two` (`Lower source`, `Upper text`, `Upper source`, `Lower text`: four boxes for two languages, not listed in slot order). No layout carries the `Basic theme` names, so the built-in presets don't fit it. Each layout's and box's ID is a public constant.

`TestSupport` (no dependencies, used by every test target) has `LocalFiles.url(env:default:)`: tests find gitignored local data through an environment variable or a path relative to the main checkout, also when they run in a worktree, so no machine's absolute path goes into the repo.

## Decisions

| What | Why |
|---|---|
| Copy the layout rather than build slides from scratch | It matches ProPresenter's own Bible slides field for field, and keeps any styling the theme has |
| No `application_group_identifier` on groups | ProPresenter's global groups link by that field; leaving it out keeps same-named groups independent |
| `ProThemeFile` keeps the decoded theme; `Theme` carries no format data | The writer must copy layout slides field for field, and the core must not hold bytes it can't read ([0005](../decisions/0005-domain-model-and-one-format-module.md)) |
| The writer validates and throws; there is no way to get unchecked bytes | A file that ProPresenter rejects or half-reads is the costliest failure, and no caller has a reason to skip the check |
| Slides are checked against the theme file passed in, not a fixed theme | Any theme (TH-3) checks against itself; only what the writer changes (UUIDs, text, frames) is ignored |
| The cue's reference shape is committed as field paths only | It is ProPresenter's own Bible-panel cue (S1), and paths carry no copyrighted text |
| ProPresenter is found by bundle identifier, not by app name | The app folder of 21.2 is named `ProPresenter 14.20.03.app` |

## Tests

`Tests/ProPresenterFormatTests/ProThemeFileTests.swift`:

- on the fixture: layouts, box geometry and style, paragraph spacing, kerning, capitalization and margins, both built-in presets, elements without text, unnamed boxes, every scale behavior, an unknown top-level field (still a theme), reading from disk;
- rejected input: empty data, random bytes, a slide without a UUID, and a presentation built in code (also one whose name decodes as a theme slide);
- the real `Basic theme` file, read-only, from `THEME_FILE` or `~/Documents/ProPresenter/Themes/Basic theme/Theme`. It checks both presets and the `bibleVerse` box, and skips with a reason when the file isn't there.

`Tests/ProPresenterFormatTests/FixtureMappingTests.swift`, the core's listing, guess and check ([model](model.md#any-themes-boxes-the-first-guess-and-the-check-th-3)) on both fixtures read from their bytes: the `Basic theme` guesses are the built-in presets with the fixture's UUIDs, and the built-ins check clean; the second theme's three layouts and their shown names (`Text box 1` for the unnamed box), the guess for one language (`Scripture`: `Passage`, `Source`) and for two (`Scripture Two`), both clean, `Announcement`'s guess (a verse box only, its note), and the built-in preset's `layoutNotFound` there.

`Tests/ProPresenterFormatTests/ProPresentationFileTests.swift`, decks over the fixture, the output decoded with the generated types:

- groups in order with names and colors, no color field without a color, same-named groups kept apart, slide order through `cue_identifiers`, the label on the cue's action, the cue's and the top level's exact field sets, the stamp of `ProPresenterVersion.target`;
- the slide copy: equal to the layout except UUIDs, RTF and custom attributes; every UUID fresh, unique and uppercase; references between elements following the new UUIDs, a foreign reference unchanged; a mentioned box's RTF reads back to the written string; an unmentioned box keeps the theme's text; an empty box gets Cocoa's empty RTF and keeps the theme's attributes; a frame replaces the bounds;
- errors: unknown layout, unknown box, missing font;
- no unknown fields when decoded again, and `protoc --decode rv.data.Presentation` with the community schema in `spikes/` finds no field it doesn't know. That test needs `protoc` (Homebrew) and skips with a reason without it; `Protoc` (`TestSupport`) runs it and picks out the unknown fields, for this test and the command-line tool's two-language one.

`Tests/ProPresenterFormatTests/ValidatorTests.swift`, decks written over the fixture and then damaged through the generated types:

- a written deck, a deck with a moved frame, an empty label, no groups, a group without slides, a deck over a theme with an unknown field in a layout element, and a deck over a different theme (another font, an extra filled and shadowed shape) checked against that theme have no issues; the last one checked against the fixture is a slide that matches no layout;
- garbage bytes (one `undecodable`), unknown fields in a cue, its label and at the top level, an unknown field in one written slide only (`slideMatchesNoLayout`), a missing label and completion action, an extra cue name, a changed font size, a duplicate element UUID, broken RTF, and cue references: a listed cue that doesn't exist, a cue listed twice in a group and by two groups, a cue no group lists; each with its group and slide; the exact description of an issue;
- the writer throws `invalid` for a theme whose layout holds RTF that doesn't parse;
- a written cue has the reference shape; and the shape is ProPresenter's own: all 55 cues of the Bible-panel groups (`Екклесиаст …`) in the user's presentation (`ORACLE_SOURCE` or `resources/Generated Bible Test.pro`, gitignored) have it. That test prints field paths only, and skips with a reason when the file is missing. And the user's presentation, saved by ProPresenter, over the real `Basic theme` (`THEME_FILE` or its place in ProPresenter's folder, read-only) has no issues at all; it prints issue descriptions only and skips without both files.

`Tests/ProPresenterFormatTests/VersionTests.swift`, made-up app bundles in a temporary folder: the target is 21.2; found by bundle identifier under a misleading folder name; other apps, a non-`.app` folder, an unreadable plist and an unreadable version skipped; the newest of several installs across folders wins; versions order as numbers (21.10 after 21.2); no app and a missing folder give `nil` and `.notInstalled`; 22.1 differs; another build of 21.2 matches; the default folders. One test reads the real install, read-only, and skips with a reason when no ProPresenter app is in the Mac's application folders.

`Tests/ProPresenterFormatTests/OracleRTFTests.swift` rebuilds every box ProPresenter's Bible panel wrote in the user's reference presentations (the oracle files, `ORACLE_DIR` or `local/oracle/*.slides.json`, gitignored) through `BoxText`, the styler and the writer, and expects ProPresenter's RTF byte for byte: 254 boxes, all identical; fewer than 254 boxes found fails the test. It reads the boxes with [`FitOracle`](planning.md#the-fit-oracle-fitoracle), which cuts each box into segments at the superscript runs, and takes the size and alignment from the box. It prints only counts, group names and box names, and skips with a reason when the folder is missing.
