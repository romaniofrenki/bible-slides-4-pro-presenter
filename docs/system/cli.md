# Command-line tool

`slides-cli` turns a list file into a `.pro` presentation, prints a deck as text for regression diffs, lists the online translations a key may use, and checks the app's measurer against ProPresenter's own splits on another Mac. It never writes into ProPresenter's folders (PL-2). The app (Phase 2) will use the same core; what is still to build for it is in the [app design](../designs/app.md).

## Where it lives

| Target | What it holds |
|---|---|
| `SlidesCLI` (`Sources/SlidesCLI/`) | Everything testable: reading the arguments by hand (no parser package), the commands as functions that take the arguments and a `CommandEnvironment` and return a `CommandResult` (exit code, standard output, standard error), `DeckPrinter` (the report and the printed deck) |
| `slides-cli` (`Sources/slides-cli/main.swift`) | Only calls `SlidesTool.run(_:environment: .live)`, prints the result and exits with its code |
| `OutputLocation` (`Sources/SlidesCore/Safety/`) | The PL-2 check, in the core so that the app asks the same one |

`CommandEnvironment` is everything a command takes from the Mac: the home folder (where ProPresenter's folders and the default theme are), the current folder (relative paths start there), a maker of temporary folders, the installed-version check (PL-3), the measurer, the environment variables (`variables`: where an online service's key is read) the `transport` that reaches an online service, and the online services it knows (`providers`, `OnlineProviders.all` by default). `.live` is this Mac with `TextKitMeasurer`, the process's variables, `URLSessionTransport` and `OnlineProviders.all`; tests pass a made-up home folder, their own temporary folders, the fake measurer, their own variables, a `FakeTransport` and a test provider.

Run it with `swift run slides-cli …`, or build it with `swift build -c release --product slides-cli`. The binary needs the resource bundles the build puts next to it (`BibleVersesForProPresenter_SlidesCore.bundle` holds the bundled Synodal and the book names); copy them with it. Without them `make` ends with `the tool's resources are missing: no BibleVersesForProPresenter_SlidesCore.bundle in <the folders it tried>; keep the .bundle folders next to slides-cli` (exit 2: the load error's own sentence, then the tool's hint) instead of crashing: it loads the translation, which reports the missing bundle, before anything reads the book names ([translations](translations.md)).

## `slides-cli make`

```
slides-cli make <list.txt> (-o <file.pro> | --print-deck) [--theme <file>] [--preset <file>]
  [--translation <id|path>] [--translation2 <id|path>] [--typed-in <id|path>] [--mode join|verse|fill] [--mode <entry>=join|verse|fill]… [--reference slide|passage|last|none] [--no-verse-numbers] [--translation-name] [--name <text>]
  [--break <entry>=<verse>[,<verse>…]]… [--join <entry>=<verse>[,<verse>…]]… [--alone <entry>=<verse>[,<verse>…]]…
  [--color <entry>=#RRGGBB]… [--fixed-reference] [--force]
```

| Option | What it does | Default |
|---|---|---|
| `<list.txt>` | The list, one reference per line or separated by `;` (UTF-8) | required |
| `-o <file.pro>` | Write the presentation there | one of `-o` and `--print-deck` |
| `--print-deck` | Print the deck as text instead of writing it | |
| `--theme <file>` | The theme file (a theme's `Theme` file) | `~/Documents/ProPresenter/Themes/Basic theme/Theme` |
| `--preset <file>` | A JSON file with one saved mapping, used for the run's language count instead of the built-in preset ([below](#a-saved-mapping---preset)); given once | the built-in preset |
| `--translation <id\|path>` | Language 1's translation: a bundled one (`russyn`, `kjv`), an online one (`youversion:143`, [below](#an-online-translation)), or by its path an installed ProPresenter Bible or the app's own translation file ([below](#a-translation-by-its-path)) | `russyn` |
| `--translation2 <id\|path>` | Language 2's translation (SRC-1): the slides use the two-language layout (OUT-4). Any bundled or online one or path, also the same as `--translation` (two boxes with the same text) | none: one language |
| `--typed-in <id\|path>` | The translation whose numbering the list is typed in (IN-9): every reference, `--break`, `--join` and `--alone` verse and check of a verse's existence is in its numbering. It need not be shown | `--translation`'s |
| `--mode join\|verse\|fill` | The list's mode: join verses while they fit (SPL-2), one verse per slide (SPL-1), or fill every slide, a verse that doesn't fit whole running on to the next slide ([planning](planning.md#fill-slides-fillslides), SPL-8). Another value, `lines` (the removed one-line mode, SPL-3) too, ends the run with `--mode is join, verse or fill, not <value>` | `join` |
| `--mode <entry>=join\|verse\|fill` | That entry's own mode, over the list's (SPL-7); repeatable. Given more than once for one entry, the last one counts, as with `--color` | the list's |
| `--reference slide\|passage\|last\|none` | The reference box shows the slide's verses, or the whole passage (OUT-8); or the whole passage on each group's last slide only, or nothing (OUT-9): the other reference boxes are empty ([planning](planning.md#what-a-slide-holds)). Another value ends the run with `--reference is slide, passage, last or none, not <value>` | `slide` |
| `--no-verse-numbers` | Leave the verse numbers out (OUT-10) | numbers on |
| `--translation-name` | Each reference ends with its translation's short name in parentheses, in each language (`John 3:16 (KJV)`), in the reference modes that show a reference ([planning](planning.md#what-a-slide-holds), OUT-13); `--print-deck` prints it too | no name |
| `--name <text>` | The presentation's name | the list file's name without extension |
| `--break <entry>=<verse>,…` | Start a new slide before these verses of that entry (SPL-4). A verse is `5`, or `6:1` with its chapter; repeatable | |
| `--join <entry>=<verse>,…` | Join these verses of that entry to the slide before, whether they fit or not (a join that doesn't fit is flagged `overflow`; a verse too long for an empty box is cut instead, [planning](planning.md#a-verse-too-long-for-an-empty-box)). Written and read as `--break`; repeatable | |
| `--alone <entry>=<verse>,…` | Give each of these verses of that entry a slide of its own. Written and read as `--break`; repeatable | |
| `--color <entry>=#RRGGBB` | That entry's group color (OUT-6); repeatable | the palette's |
| `--fixed-reference` | Every reference box keeps the layout's place: turns off the list's setting that moves it up under its verse text ([OUT-18](planning.md#the-reference-box-follows-the-text-out-18)) | the reference follows the text |
| `--force` | Replace an existing output file | refused |

Each translation option is given at most once; an unknown ID (one without a known service's prefix) ends the run with `no bundled translation "<id>"; the bundled ones: russyn, kjv`, after `--translation2: ` or `--typed-in: ` when one of those names it.

### A translation by its path

`--translation`, `--translation2` and `--typed-in` take a bundled ID or a path (SRC-4, SRC-5). An argument with a `/`, or ending in `.rvbible` or `.json` (in any letter case), is a path, absolute or from the current folder; anything else is an ID (no bundled ID has either). `--typed-in` names the same ID or path as the translation it means; an argument given to two options is loaded once.

A `.rvbible` path is an installed ProPresenter Bible, read with [`RVBibleReader.read`](sources.md#propresenters-installed-bibles-rvbiblereader) through a copy in a new temporary folder of the command's, which is removed afterwards: the file itself is only copied. It is numbered as its language suggests (`rsc` for Russian and Ukrainian, `eng` otherwise), cleaned with its own set, and its book names are added to the names the list is read with, like any loaded translation's. Any other path is the app's own translation file (the JSON `build-translation` and the import write), read with [`TranslationImport.translationFile(at:)`](sources.md#a-file-you-supply-translationimport): the import's checks and its own info's rules, its numbering and book names as the file gives them.

A file that can't be read ends the run (exit 2) with its sentence ([sources](sources.md#what-a-file-that-cant-be-read-gives)), after `--translation2: ` or `--typed-in: ` when one of those names it: `error: "broken.rvbible" isn't a ProPresenter Bible file`, `error: "other.json" isn't a translation file: no "info"`; a file that isn't there, `error: can't copy "gone.rvbible": ` or `error: can't read "gone.json": ` and the system's reason. `TranslationPathTests` run it over made-up Bibles and files.

### An online translation

`--translation`, `--translation2` and `--typed-in` also take an online translation's ID, `<service>:<id>` (`youversion:143`, НРП; `youversion:111`, NIV), where the service is one of the command's providers (`CommandEnvironment.providers`, `OnlineProviders.all` on this Mac; [online sources](online-sources.md)). It is asked before the path and the bundled ID, so `youversion:143` is never taken for either; a prefix that names no service (`nowhere:7`) is a bundled ID, as before. `slides-cli online` lists the IDs a key may use ([below](#slides-cli-online)).

`OnlineServices` (`Sources/SlidesCLI/OnlineCommand.swift`) makes the run's `OnlineLibraries` ([online sources](online-sources.md#all-the-services-onlinelibraries)), one `OnlineLibrary` for each of `CommandEnvironment.providers`, which routes an ID to its library, so the options share its cache: its key from `EnvironmentKeyStore` over the command's `variables` (`YOUVERSION_API_KEY`, else `YOUVERSION_API`; never the Keychain), its requests through the command's `transport`. The translation is loaded with its service's numbering (the index: names and verse counts, no text), and its book names are added to the names the list is read with, like any loaded translation's. Before the job is built, `Job.withText` ([planning](planning.md#text-fetched-per-job-jobwithtext)) fetches only the chapters the list reads, from each online translation shown or typed in; the report's book names and chapter ends still come from the loaded one.

Every failure ends the run with its sentence (exit 2, nothing written), after `--translation2: ` or `--typed-in: ` when one of those names it: `error: no API key for YouVersion: set YOUVERSION_API_KEY` (the command line's own sentence for a missing key, `OnlineServices.MissingKey`), `error: YouVersion doesn't accept this API key`, `error: can't reach YouVersion: check the internet connection`, `error: "99" isn't available to this YouVersion API key`, `error: YouVersion is asking the app to slow down: try again in a minute`, and the other [`OnlineError`](online-sources.md) sentences. A chapter whose fetch fails ends the run with its sentence too, naming no option (it comes after every load). There is no fallback.

**The copyright slide.** When a shown translation has a copyright notice (an online one's, from its service), the deck ends with one more group, `Job.Resources.attributionGroup()` ([planning](planning.md#the-copyright-slide-jobresourcesattributiongroup)): `© NIV, НРП`, grey, its slides labeled `©`, after every entry's group. It is made from the final build's resources and appended to the deck that is written or printed; the report's last entry line is `copyright → © NIV, НРП, 1 slide`, with its flagged slides under it, and the summary counts its group and slides. A typed-in translation that isn't shown adds no notice.

**Entries** are counted from 1 across the whole list, each `;` part being one, as the report numbers them. A `--break`, `--join`, `--alone`, `--color` or `--mode <entry>=…` for an entry the list doesn't have is an error that names the option (`--mode 3=fill: there is no entry 3; the list has 2 entries`); a badly written entry form is `--mode <value>: write it as <entry>=join|verse|fill, entries counted from 1`.

**What it does, in order:**

1. Reads the arguments; a mistake prints the error and the usage.
2. Checks the output path with `OutputLocation.check` before anything else is read or made (below), and refuses an existing file without `--force`.
3. Reads the list file and loads each translation the options name, once each: an online one by its index ([above](#an-online-translation)), a path through a copy ([above](#a-translation-by-its-path)). The list is read with our book names and every loaded translation's own (`BookNames.adding(_ source:)`), the typed-in one's included: a translation's own spelling of a book that our table lacks can be typed too. Our table already has Russian, Ukrainian and English names (`Psalm 23` reads in a `russyn` run), so with the bundled translations this adds nothing yet.
4. Copies the theme file into a new temporary folder and reads the copy, which is removed afterwards: the original is only ever read, by the copy. A file that isn't a theme, or a theme without the Bible layouts or boxes, is an error that names the theme file and says why. With `--preset`, the preset file is read after the list, and checked against the theme once the theme is read ([below](#a-saved-mapping---preset)).
5. Fetches the online translations' text for the list's chapters (`Job.withText`), then builds the [job](planning.md#the-job) with the shown translations in language order and the typed-in one, with the list's mode, and each `--mode <entry>=…` and `--color` set on its entry.
6. With `--break`, `--join` or `--alone` (one reader for the three, `MakeArguments.Break` with its `decision`), in the order given: each entry named must have been planned; each verse is turned into its verse unit with `passage.unitID(chapter:verse:)` and set to `newSlide`, `joinPrevious` or `alone` on that entry, and the job is built again. An entry that gives no slides, a verse the entry doesn't have, a verse without its chapter in an entry that spans chapters, or a verse that another of the three options names too (`--join 2=5:17: verse 5:17 of entry 2 "1 Фес 5:16-18" is also given to --break`; the same verse twice in one option is fine), is an error that names the option and the entry; nothing is written.
7. Makes the copyright group, if any, and appends it to the deck ([above](#an-online-translation)).
8. Prints the report, writes the presentation with `ProPresentationFile.data` (validated by the format module, [format](format.md#writing-a-presentation-propresentationfile)) and writes it atomically.

### The report

On standard output (with `--print-deck`, on standard error), one line each:

```
writes for ProPresenter 21.2; installed: the same
1. Ин 3:16 → Иоанна 3:16, 1 slide; mode: one verse per slide
2. Нечто 1:1 → not read: no book called "Нечто"
3. Есф 8:9 → Есфирь 8:9, 2 slides
   slide 1 "Есфирь 8:9": bibleVerse split
   slide 2 "Есфирь 8:9": bibleVerse split
wrote Sunday.pro: 2 groups, 3 slides; 1 entry left out
```

Every line about an outcome, an error, an issue or the version is the type's own `sentence` ([planning](planning.md#the-job)); the tool adds only its labels (`→ not read: `, `error: `) and keeps no wording of its own for them.

- **The version line** (`ProPresenterVersion.Check.sentence`): the target version (PL-3), then `installed: the same`, `warning: the installed ProPresenter is <version>`, or `no ProPresenter is installed on this Mac`.
- **An entry:** one per entry of the list as the parser splits it, so references on one line separated by `;` or by a comma before another name (`Ин 11:35, Рим 8:28`) are numbered one by one, each shown as it would be typed alone ([bible](bible.md#referenceparser)). `N. <entry> → <group name>, <k> slides`, followed by `; numbering differs: Псалом 22:1-6 / Psalm 23:1-6` (each shown translation's own reference for the whole entry) when its translations number its verses differently from the list's (`passage.numbersDiffer`, SRC-9), then `; mode: <the mode>` when the entry has a mode of its own (also one equal to the list's), in `SplitMode.sentence`'s words: `one verse per slide`, `as many verses as fit`, `fill slides`; or `→ not read: <reason>` (the parser's outcome: no book called "…" and, when `BookNames.suggestions(for:)` has any, `; did you mean Иоанна or Иона?` after it, the suggested books by the typed-in translation's own names (by code where it lacks the book) and over the names the list was read with, [bible](bible.md#booknames); "…" could be A or B, there is text after the reference, …) or `→ failed: <reason>` (no chapter 32 in Притчи, `no verse 99 in Иоанна 11: the chapter ends at verse 57` past a chapter's end, as the app says it, a book the translation lacks, …).
- **A flagged slide**, under its entry: `   slide <i> "<label>": <box name> overflow|tight|no counterpart|split, …`, the boxes named by the theme's layout ([issues](planning.md#fit-and-issues)). With two languages each box is also named with its language, since the theme's names needn't say it (`Basic theme`'s `_de` boxes hold English with the KJV): `bibleVerse_de (language 2) no counterpart`, `bibleVerse_main (language 1) overflow`. With one language the lines are as they always were.
- **The copyright group**, after the entries, when the deck has one: `copyright → <group name>, <k> slides`, and its flagged slides under it.
- **Notes**, after the entries, for options that change nothing: `note: --color <n>=#RRGGBB: entry <n> "<entry>" gives no slides, so its color is unused`, `note: --break <option>: verse <v> is the first verse of entry <n> "<entry>", which starts a slide anyway`, and `note: --join <option>: verse <v> is the first verse of entry <n> "<entry>", which has no slide before it to join`. They don't change the exit code.
- **Errors** end the run on standard error as `error: <message>`. Every typed error of the core and the format module says its own sentence (`Explanation.sentence(of:themeFile:)`): a theme without a layout or box, a font that isn't installed, a theme without a box for a language, more than two languages, no translation, a deck the writer can't map, a file that fails the format check (its issues listed), an unknown or missing translation, missing resources; anything else is `something unexpected went wrong: <the system's description>`.
- **The last line** with `-o`: `wrote <file>: <g> groups, <s> slides` (the copyright group and its slides counted), and `; <n> entries left out` when some gave no slides.

### The printed deck (`--print-deck`)

```
# <presentation name>
## <group name>  <#RRGGBB or ->
- <slide label>
    <box name>: <text, verse numbers as ⁽¹⁶⁾> (<n> lines) (moved up <n> pt) ! <issue>, …
```

The boxes come in the layout's order: with two languages, in `Basic theme`'s `BibleVerses Double Lang`, language 1's verse and reference box, then language 2's, each named with its language as in the report (`    bibleVerse_de (language 2): …`). A box with no text, such as language 2's boxes on a slide whose verse has no KJV counterpart, or a reference box in `--reference last` (all but the last slide) or `none`, prints as `    <box name>:  (0 lines)`. **A moved box** ends its line with `(moved up <n> pt)`, before its issues: how far the slide puts the box above its place in the layout, in whole points (OUT-18; `reference_main (language 1): Иоанна 11:35 (1 line) (moved up 356 pt)`). A box in the layout's place prints as it always has, and with `--fixed-reference` no line has the mark.

It holds nothing that differs between runs or Macs: no IDs, dates or paths, and no measured heights other than a moved box's distance, rounded to a point. Line counts are the measurer's, so a different wrap shows as a diff.

### A saved mapping (`--preset`)

`--preset <file>` runs a list over another theme with a saved mapping (TH-4), for regression runs. The file holds one [`StoredPreset`](model.md#the-presets-store-presetstore-th-4) (a JSON object with a `preset` key, as in the app's `presets.json`) or a bare [`SlotPreset`](model.md#preset-json). Its mapping replaces the built-in preset for the run's language count: one without `--translation2`, two with it. The other count keeps its built-in preset, which the run doesn't use. It is checked with [`check(in:languages:)`](model.md#any-themes-boxes-the-first-guess-and-the-check-th-3) against the theme read; its notes are printed after the report, one line each, and don't change the exit code:

```
note: --preset: the verse box of language 1 isn't top-aligned, so the reference box won't follow the text
```

What stops the run (exit 2, nothing written), on standard error after `error: `:

| The file | Message |
|---|---|
| missing or unreadable | `--preset: can't read the preset file "nope.json"` |
| not a JSON object | `--preset: the preset file "preset.json" can't be used: it isn't a JSON object` |
| a key missing, a value of the wrong type or not allowed; the place written as `preset.boxes[0].role` | `… can't be used: "layout" is missing`, `"<place>" has no value`, `"<place>" has the wrong type`, `"<place>" isn't valid` |
| a `StoredPreset` for the other language count | `--preset: the preset "RU + EN" is for 2 languages, but this run shows 1` |
| a mapping the check finds problems in | `--preset: the preset "RU + EN" doesn't fit the theme file "Theme": ` and the problems' sentences, joined by `; ` (`the mapping has no box for the reference of language 2; the box "Upper text" is used more than once: …`) |

`--preset` given twice, or without a value, is an argument error with the usage. The preset file is only read; it isn't checked against ProPresenter's folders.

`PresetOptionTests` run it over the second fixture theme ([format](format.md#fixtures-propresenterfixtures)): a bare `SlotPreset` for one language on `Scripture` and a `StoredPreset` for two on `Scripture Two` write files the validator accepts, whose slides are those layouts; each message above, and the note.

### Exit codes

| Code | When |
|---|---|
| 0 | Every entry planned, and the file written (or the deck printed) |
| 1 | Written (or printed), but some entries gave no slides; the report says which and why |
| 2 | Nothing written: bad arguments, a refused or existing output path, an unreadable list or theme, an unknown translation or one whose file can't be read, an online translation that can't be loaded or fetched (no key, a bad key, offline, not available, rate limited, …), a preset file that can't be read or doesn't fit, a `--break`, `--join` or `--alone` error, every entry failed, or the file failed the format check |

## Safety (PL-2)

`OutputLocation.check(_:home:)` refuses a path that is, or is inside, `~/Documents/ProPresenter`, `~/Library/Application Support/RenewedVision` or `/Library/Application Support/RenewedVision` (`OutputLocation.protectedFolders(home:)`), with `Refusal.insideProPresenter(folder:)`. It refuses by two tests, either one enough:

- **By path:** it resolves the deepest part of the path that exists with the file system (so symbolic links are followed), applies `.` and `..` to the rest, and compares the components without regard to letter case, as the Mac's file system does. Each protected folder is compared both as written and resolved. This covers a protected folder that doesn't exist yet.
- **By identity:** a path string can't catch every alias: `/System/Volumes/Data/Users/<name>/Documents/ProPresenter` is the user's ProPresenter folder (a firmlink, which `realpath` keeps as written). So every folder that exists on the way from the path's deepest existing folder up to `/` is compared, by volume and file number (`stat`'s device and inode), with each protected folder that exists.

It only reads the file system.

`make` asks it first, before it reads the list or copies the theme, and prints the refusal's sentence (`Refusal.sentence(file:home:)`), `refused: "<file>" would be inside ~/Documents/ProPresenter, and nothing is ever written into ProPresenter's folders`. The theme is read from a copy (step 4 above), so the tool opens nothing in ProPresenter's folders for writing. Tests run with a made-up home folder.

The app's side of PL-2 (its own theme copies, the output folder it asks for) comes with the app, Phase 2.

## `slides-cli online`

```
slides-cli online
```

The translations each service's key may use (`OnlineLibrary.translations()`, for each of the command's providers, service by service, the key read as for `make`), one per line, tab-separated: the ID to give `make`, the abbreviation, the language and the name.

```
youversion:143	НРП	ru	Новый русский перевод
youversion:111	NIV	en	New International Version
```

A failure ends it with its sentence, as for `make` (`error: no API key for YouVersion: set YOUVERSION_API_KEY`, exit 2); an argument is a usage error (`online takes no arguments`). Exit 0 otherwise.

## Tests of the online parts

`OnlineCommandTests` run `make` and `online` in-process over the sandbox's `FakeTransport`, serving the made-up online Bible (`OnlineFixtureBible`) in the dialect of the test-only `PlainJSONProvider` (`PlainJSONFixture`, `TestSupport`), the sandbox's only provider (`Sandbox.providers`), with a made-up key in the command's variables (`PLAIN_API_KEY`): the deck and report with the copyright group, only the list's chapters fetched, the written file and its summary, the key under either variable name in every request's header, an online second language after a bundled first, an online typed-in translation that isn't shown (fetched; no copyright slide), an unknown prefix taken as a bundled ID, each failure above as language 1 and language 2, `online`'s lines, every provider the environment gives listed service by service, its missing key, its failed listing and its arguments, and the live environment's providers being `OnlineProviders.all`. None reaches the network. `BinaryTests` run the built binary as a child process, which is no test process, so `URLSessionTransport`'s guard wouldn't stop it: it is given no online ID, and every child goes through one helper that strips every `*_API_KEY` and `*_API` variable from its environment (tested).

## `slides-cli fit-check`

```
slides-cli fit-check <oracle.slides.json>…
```

The app's measurer (SPL-6, [the TextKit model](planning.md#the-textkit-model)) against ProPresenter's own slides, on the Mac it runs on: the check for the Mac mini ([E01-T05](../tickets/E01-spikes/T05-mac-mini-fit-check.md)).

**The oracle files** and how they are read, grouped and checked are the core's [`FitOracle`](planning.md#the-fit-oracle-fitoracle); the command only prints. They hold copyrighted text, so they live in the gitignored `local/oracle/`.

**What it checks.** The verse boxes (`bibleVerse`, `bibleVerse_main`, `bibleVerse_de`), per group and box name, in the file's order; our own generator's two groups are left out, and a group repeated from an earlier file on the command line (same group, box name and RTF; a later save repeats groups) is counted once. A **split point** is a slide whose next slide starts mid-verse (no verse number first): ProPresenter moved that word on, so the slide must fit and the slide with that word added must not. A mismatch is a slide that overflows (`ProPresenter kept it`: the safe side) or that fits with the next word (`ProPresenter moved it on`: the unsafe side), or a next slide that starts with no word.

**Output** (names and numbers only, never the slides' text):

```
test.slides.json: 10 split points, 0 mismatches
   Екклесиаст 3:1-22 | bibleVerse | slide 1: 6 lines (645.1 pt), with the next word 7 lines (752.6 pt), room 676.3 pt: ok
test-copy.slides.json: 6 split points, 0 mismatches; 3 groups repeat an earlier file's, skipped
…
19 split points, 0 mismatches
```

A mismatch ends its line with `MISMATCH, overflows, but ProPresenter kept it` or `MISMATCH, fits with the next word, which ProPresenter moved on`. **Exit codes:** 0 when there is at least one split point and no mismatch; 1 otherwise; 2 for bad arguments or a file that can't be read.

On the MacBook the three oracle files and round 1's give **19 split points, 0 mismatches** (18 without round 1's file); a test runs this wherever `local/oracle/` (or `ORACLE_DIR`) exists.

## The folders for the user's checks

`Scripts/make-user-folders.sh` builds `slides-cli` in release mode from the checkout it is in and writes four folders under the main checkout's gitignored `local/out/for-user/` (or under `OUT=<dir>`; the oracle files come from `local/oracle/` or `ORACLE_DIR=<dir>`). Before it creates or builds anything, it refuses an `OUT` inside ProPresenter's folders: the path resolved as far as it exists, also with a `/System/Volumes/Data` prefix taken off, compared without regard to letter case. Nothing it writes is committed.

| Folder | What it holds |
|---|---|
| `fit-check/` (E01-T05) | `slides-cli` and its resource bundles; `oracle/` with the oracle files and round 1's boxes (`round-1.slides.json`); `expected.txt`, the copied tool's own `fit-check` output on this Mac; `README.md` with the exact steps for the Mac mini (the tool needs macOS 14 or later; copy the folder; let Gatekeeper open the tool with `xattr -dr com.apple.quarantine .` or System Settings ▸ Privacy & Security ▸ "Open Anyway"; run `./slides-cli fit-check oracle/*.slides.json` and show its own exit code; check that the exit code is 0 and the last line is `expected.txt`'s, and send the output back, since small differences in heights are worth seeing; note the versions; delete the folder: it holds copyrighted text) |
| `phase-1/` (E04-T05) | `list.txt` (a repeated reference, passages that join, a break by hand, one verse too long for a slide); `phase-1-ru.pro`, written by the copied tool over the church's real `Basic theme` at its default path (only read, through the tool's copy) with `--break 3=5`; `deck.txt` (`--print-deck`); `report.txt`; `CHECKLIST.md`, the steps of E04-T05 as checkboxes (and a look at the reference boxes `deck.txt` marks as moved) and every slide the report flags |
| `phase-2/` (E05-T06) | `list.txt`, typed in the Synodal's numbering: a Psalm whose numbers differ (`Пс 22:1-6`, KJV Psalm 23), a verse split in the two-language layout (`Есф 8:9`, 3 parts), short verses whose reference boxes move up (`Ин 11:35`, `1 Фес 5:16-18`) and a verse without a KJV counterpart (`Пс 50:1-2`, broken before verse 2 so that its English side is empty); `phase-2-ru-en.pro`, written the same way with `--translation russyn --translation2 kjv --break 5=2`; `deck.txt`; `report.txt`; `CHECKLIST.md`, the steps of E05-T06 as checkboxes, the split verse and its parts, the numbers that differ, every moved reference box and every slide with empty boxes (both from `deck.txt`), and every slide the report flags. The script fails when no verse of the list is split |
| `phase-4/` (E08-T04) | The Bibles check: `list.txt` (`Пс 22` whole, whose title is verse 0 of the installed RST; `Мф 5:3-12`, a passage over several slides; `Пс 50:1-2`, whose two verses the KJV gives as one title, broken before verse 2 so that its English side is empty), and `list-kj21.txt`, the first two entries (the KJ21 alone has no verse for the third, and an entry the tool can't read ends the run with 1); `phase-4-rst-kjv.pro`, the installed RST (`rst-ru.rvbible`) as language 1 over the bundled KJV, with `--translation-name --break 3=2`; `phase-4-kj21.pro`, the installed KJ21 (`kjv21-en.rvbible`) alone, typed in the Synodal's numbering (`--typed-in russyn`), with `--reference last --translation-name`; `rst-kjv-deck.txt`, `rst-kjv-report.txt`, `kj21-deck.txt` and `kj21-report.txt`; `import/kjv-test.json`, the bundled KJV with the ID `kjv-test` and the name `KJV (test import)`, to import on the Translations sheet; `CHECKLIST.md`, E08-T05's steps as checkboxes and every slide the reports flag. An installed Bible is found in ProPresenter's two Bible folders (`~/Library/Application Support/RenewedVision/RVBibles/v2`, then `/Library/…`) and read by the tool through a copy; one that isn't installed is skipped, with a line on screen and in `CHECKLIST.md` |

The script fails when the copied tool's `fit-check` has a mismatch or when `make` doesn't end with 0, so a finished run also shows that the copied tool runs from its own folder.
