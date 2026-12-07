# App

`Bible Slides` is a SwiftUI app with one window over one state model. This doc covers its shell: the targets, the model, the window's skeleton, the pictures it writes of its own screens, and how the `.app` is built and launched (PL-1, and the theme copy of PL-2). The screens still to build are in the [app design](../designs/app.md#screens).

## Where it lives

| Target | What it holds |
|---|---|
| `BibleSlidesUI` (`Sources/BibleSlidesUI/`) | `Model/`: `AppModel`, `Workspace`, the planner, the theme copy, the preferences and the texts the screens show. `Views/`: the scene, the menus and the views. `Screenshots/`: the walk that writes the pictures and the region markers. `LaunchOptions.swift`: the command line. Depends on `SlidesCore` and `ProPresenterFormat`; no SwiftProtobuf, no schema types ([0005](../decisions/0005-domain-model-and-one-format-module.md)) |
| `BibleSlides` (`Sources/BibleSlides/main.swift`) | The executable: only calls `BibleSlidesApp.main()` |
| `BibleSlidesUITests` | The model's tests, without any view, and the screenshot test that runs the built binary. Depends on `BibleSlides` so the binary is built before the tests |

## The model

`AppModel` is `@MainActor @Observable`. Views read its properties and call its actions; no view computes anything. It is made from `AppModel.Dependencies`:

| Dependency | `live()` | Tests |
|---|---|---|
| `translationIDs`, `loadTranslation` | `BundledTranslations.ids`, `BundledTranslations.load` | made-up translations in memory |
| `measurer` | `TextKitMeasurer` | the fake measurer |
| `themeFile` | `~/Documents/ProPresenter/Themes/Basic theme/Theme` (only read) | the fixture theme in a temporary folder |
| `cacheFolder` | `~/Library/Caches/app.bibleslides.BibleSlides/` | a temporary folder |
| `preferences` | `UserDefaults.standard` | a `UserDefaults(suiteName:)` removed after the test |
| `exportFolder` | `~/Documents/BibleSlides/` | |
| `readTheme` | `ProThemeFile.readCopy` | a reader that blocks on a chosen file until released, or one that is refused |

### The workspace

`Workspace` is a plain value: what the operator made, and what undo restores. It holds the `Job` (the entries and the list's settings: mode, reference mode, verse numbers, whether the reference follows the text; [planning](planning.md#the-job)), `translationIDs` (language 1, and language 2 when chosen) and `typedInID` (the translation the list is typed in, IN-9; nil means language 1's). The selection, the inspector and the Paste screen's text are not part of it: undo never moves them.

The model starts on `screen == .paste` with an empty list and the remembered settings, starts reading the theme and plans the empty list (which loads the translations). `init` returns at once: the window never waits on the theme.

### Actions

| Action | What it does | Undo |
|---|---|---|
| `readList()` | `pasteText` becomes the entries, one per entry of the text with the parser's text; the screen becomes `.workspace`; the settings stay | clears both stacks |
| `newList()` | empty text, no entries, back to `.paste` | clears both stacks |
| `setTranslations(_:typedIn:)` | one or two IDs; `typedIn` counts only when it is one of them and not language 1 | a step |
| `setMode(_:)`, `setReferenceMode(_:)`, `setShowVerseNumbers(_:)`, `setReferenceFollowsText(_:)` | the list's settings (the last: each reference box moves up by the lines its verse box leaves empty, OUT-18; on by default) | a step |
| `fix(_:text:)` | the entry's new text; its ID, and the color and breaks that hang on it, stay | a step |
| `add(_:after:)` | the entries of the text (several lines add several) after the given entry, or at the end | a step |
| `remove(_:)` | the entry goes, and the selection with it if it was selected | a step |
| `setColor(_:for:)` | the entry's group color; nil takes the palette's | a step |
| `chooseThemeFile(_:)` | reads that file instead (see below) | not undone |
| `setExportFolder(_:)` | remembers the folder (used by the Export sheet, E06-T06) | not undone |
| `undo()`, `redo()` | restore the previous or next workspace | |

A step is the workspace as it was before the change. A change to the same value makes no step, and a new change after an undo drops the redo stack. Undo and redo restore the whole workspace, remember its settings and replan, so the output shown is the restored workspace's, never a stale one. `canUndo` and `canRedo` say whether a step is there.

### Planning, and the newest wins

Every change replans. The model numbers the change, captures the workspace and the theme, and runs the plan in a detached task, off the main actor. Plans may overlap: an older plan isn't interrupted (a build can't be), but when it ends its result is dropped unless its number is still the newest. So `output` always belongs to the newest change. `isPlanning` is true until the newest plan ends; `settled()` returns once no theme read and no plan is running (for tests and the screenshot walk).

The planner loads each translation once, under a lock, and keeps it for later plans. A plan sets three things:

- `output`: the job's `Job.Output`; nil before the first plan and while nothing can be planned.
- `problem`: why nothing can be planned, in one sentence: a translation that can't be loaded, the theme problem's sentence, or a build error (a theme without the Bible layouts, a font that isn't installed). The words are the error's own sentence, the one the command-line tool prints (`Explanation.sentence(of:themeFile:)`, [planning](planning.md#the-job)), with a capital first letter: `The font "X" of the theme file "Theme" is not installed on this Mac`. The entries stay editable, and the next change that can be planned clears it.
- `translations`: the chosen translations' `TranslationInfo`, in language order. The plan also keeps the translation the list is typed in, whose book names name an ambiguous book's candidates in the review rows. `translationsNumberDifferently` is true when the two number verses differently; only then is the typed-in choice offered.

### The theme copy (PL-2)

The theme file is never read in place: `readTheme` (`ProThemeFile.readCopy`) copies it into `<cacheFolder>/theme/`, replacing the older copy, and reads the copy.

**The read never blocks the window.** It runs off the main actor, like a plan: started from Finder, the first read of a theme under `~/Documents` waits on macOS's prompt for the Documents folder (the `.app` says why it asks: `NSDocumentsFolderUsageDescription`). While it runs, `isReadingTheme` is true, `theme` and `themeProblem` are nil, nothing is planned over a theme (a plan still loads the translations), `output` and `problem` are cleared, `Read the List` is off, and `themeReadingText` says `Reading the theme file "Theme"…`, on Paste beside the button and in the preview's empty text. When it ends the model sets `theme` or `themeProblem` and replans. Reads may overlap, numbered like plans: only the newest read is kept, so a file chosen while another is read wins whichever ends first. The file in use is `themeFile`: the chosen one, else the default. `theme` is the theme read; `themeProblem` says why it can't be: a `ThemeProblem` with the file it looked for and one sentence: the format module's (`ProThemeFile.readCopy`, [format](format.md)), capitalized: `Can't read the theme file "Theme"` (missing or unreadable) or `The theme file "Theme" can't be used: <why>` (not a theme). `shownPath` gives the file with the home folder as `~`.

`chooseThemeFile(_:)` reads the chosen file the same way and replans once it is read; the list stays as it is, and a file that can be read is remembered. So a theme problem is recovered from without a restart.

Opened from Finder, the app asks for itself whether it may read `~/Documents`: macOS shows its prompt for the Documents folder the first time the app copies the theme from there, and the read waits for the answer while the window stays usable. `Don't Allow` gives the theme problem `This app isn't allowed to read the theme file "Theme" or its folder; choosing the file with Choose Theme File… allows it`: a file chosen in the open panel may be read.

### Preferences

The settings are remembered in `preferences` (in the `.app`, the domain `app.bibleslides.BibleSlides`) on every change, and read at launch. The list is never stored.

| Key | Value |
|---|---|
| `translationIDs` | one or two distinct known IDs |
| `typedInTranslationID` | one of them |
| `splitMode` | `SplitMode`'s raw value |
| `referenceMode` | `ReferenceMode`'s raw value |
| `showVerseNumbers` | a Boolean |
| `referenceFollowsText` | a Boolean |
| `exportFolder` | an absolute path |
| `themeFile` | an absolute path, stored only when the file could be read |

A value that is missing, of the wrong type or unknown (an older or broken store) gives the default: language 1 is the first bundled translation, no language 2, the `Job`'s default settings, the default export folder and theme file.

### What the views read

Besides `screen`, `pasteText`, `workspace`, `output`, `isPlanning`, `problem`, `themeProblem`, `selection` and `inspectorIsOpen`, each with a test:

| Property | What it gives |
|---|---|
| `reviewRows` | per entry: its ID, its text as typed, its result in words (`2 slides`, or the outcome's or error's own sentence, capitalized: `No book called "Нечто"`, `"Jo" could be JOS, JOB, JOL, JON or Иоанна` by the typed-in translation's book names; nil while nothing is planned) and its status (`notPlanned`, `read`, `needsAttention`) |
| `reviewEmptyText` | `The list is empty. Add a reference below.` when there are no entries |
| `attentionCount`, `attentionText` | the entries the newest plan couldn't read or find; `1 needs attention`, `2 need attention`, nil at 0 |
| `previewGroups` | per group of the deck: its place, name, color, count (`4 slides`), slide labels and entry |
| `previewEmptyText` | `themeReadingText` while the theme is read, `Nothing planned yet.`, `No slides yet: the list is empty.` or `No entry of the list gives slides.`; nil when there are slides |
| `canReadList` | on Paste, with text that isn't blank, once the theme has been read |
| `isReadingTheme`, `themeReadingText` | the theme is being read; `Reading the theme file "Theme"…`, nil once read |
| `undoesTextEditing`, `undoIsOn`, `redoIsOn` | on Paste ⌘Z goes to the text being typed and the items stay on; in the workspace they go to the model and follow `canUndo`/`canRedo` |

## The window

One `Window` scene titled `Bible Slides`: ⌘N never opens a second one, and closing it quits the app. Its default size is 1280 × 800 and its smallest 1000 × 700 (the content's smallest height is 648, the window less its 52 pt toolbar). The pane in view follows `screen`: Paste, or the workspace.

**Toolbar.** At the leading edge `New List` and `Add` (`.navigation`), then the window's title; in the middle the attention count and `Next Issue` (`.principal`), shown only while `attentionCount` is above 0; at the trailing edge `Inspector` and `Export…` (`.automatic`, after a `Spacer` item, which becomes the toolbar's flexible space: without it they follow the middle items). The toolbar is attached over the inspector too, so the trailing items stay at the window's edge with the inspector open. Each button shows its name and its icon.

**Menus.** Every action, with its shortcut. The items whose ticket isn't built are there with their shortcut, and off.

| Menu | Item | Shortcut | Until then |
|---|---|---|---|
| File | `New List` (replaces the system's New) | ⌘N | |
| File | `Export…` (replaces the Save items) | ⌘E | off until E06-T06 (Export) |
| Edit | `Undo`, `Redo` | ⌘Z, ⇧⌘Z | |
| List | `Read the List` | ⌘↩ | |
| List | `Add` | ⌘L | off until E06-T03 (Review) and E06-T04 (the builder) |
| List | `Next Issue` | ⌘' | off until E06-T03 |
| View | `Show or Hide Inspector` | ⌥⌘I | |

The toolbar's `Add`, `Next Issue` and `Export…` are off the same way.

**Paste.** `Paste the list of references`, a text area with the caret in it and the placeholder `Ин 3:16; Притчи 9:1-6`, and `Read the List`, off while `canReadList` is false; while the theme is read a small spinner and `themeReadingText` sit beside it. A theme problem shows above it as a bar: the sentence, `Looked for <file>` and `Choose Theme File…` (an open panel; the file goes to `chooseThemeFile`). The translation and mode controls come with E06-T02 (Paste).

**Workspace.** A split view: Review on the left (300 to 560 pt wide; it opens at 300, since `HSplitView` ignores an ideal width), Preview on the right (at least 400).

- *Review* lists `reviewRows`, selectable, bound to `selection`: a check for a read entry, an orange warning for one that needs attention, with the reason under its text; the count on the right. At its foot an `Add a reference…` field, off. The real rows, the add field and `Next Issue` come with E06-T03, the builder with E06-T04.
- *Preview* lists `previewGroups`: each group's color dot, name and count, and its slide labels as text. The drawn slides come with E06-T05 (Preview). While `problem` is set a bar across its top says it, with `Looked for <file>` and `Choose Theme File…` when the theme is the problem.
- Each pane shows its empty text when it has one.

**Inspector** (⌥⌘I, 280 to 400 pt wide): a form with `Splitting` (`Join While They Fit`, `One Verse per Slide`), `Reference` (`This Slide's Verses`, `Whole Passage`), `Verse numbers` and, under it, `Reference follows the text`. Each change is a model action, so it replans and can be undone. The translations come with E06-T02.

## Pictures of the screens (`--screenshots`)

```
BibleSlides --screenshots <folder> [--theme <file>]
```

Started this way, the app walks through its states and writes a picture of the window in each into the folder, then quits with 0 (or 1, printing `error: the screenshots stopped: <why>`). `--theme` without `--screenshots` prints the usage and exits with 2; arguments that aren't the app's (LaunchServices and Xcode add some) are ignored.

In this mode the app is not a foreground app (no Dock icon, no menu bar, it never takes the keyboard), and its window's state isn't saved. The model has the app's own dependencies, except that the settings are kept in memory only and the cache folder is a temporary folder, removed at the end; the theme is the given file, else the default one, read through its copy. The app writes nothing outside the folder and that cache.

| Picture | State | Regions |
|---|---|---|
| `01-paste-empty` | Paste, empty | `toolbar`, `paste` |
| `02-paste-text` | Paste with the sample list (`Ин 3:16-17`, `Пс 22:1-6`, `Нечто 1:1`, `1. Ин 3:16`: a passage, a psalm, a book that doesn't exist, an ambiguous book) | `toolbar`, `paste` |
| `03-workspace` | the list read, its first entry selected | `toolbar`, `review`, `preview` |
| `03-workspace-dark` | the same, in dark mode | `toolbar`, `review`, `preview` |
| `04-workspace-inspector` | the inspector open | `toolbar`, `review`, `preview`, `inspector` |
| `05-nothing-planned` | a theme file that doesn't exist chosen: the problem bar | `toolbar`, `review`, `preview`, `problem` |
| `06-paste-no-theme` | `New List` with that theme: the problem on Paste | `toolbar`, `paste`, `problem` |

Before each picture the walk waits for `settled()`, sets the window back to 1280 × 800 and lets SwiftUI lay out. Each picture is `<name>.png` at the window's scale (2560 × 1600 on a Retina screen), and `<name>.regions.json` beside it:

```json
{ "size": [1280, 800], "scale": 2, "regions": { "toolbar": [0, 0, 1280, 52], "review": [0, 52, 300, 748], … } }
```

Frames are in points, origin at the window's top left. A view names its region with `.screenRegion("review")`: in this mode it puts an empty AppKit view behind itself, whose frame in the window is read when the picture is taken. `toolbar` is the part of the window above the content.

**How a picture is drawn.** The window's frame view draws itself with `cacheDisplay(in:to:)`, toolbar included, in the window's appearance, onto the window's background color. This needs no screen-recording permission and no window on screen. What it can't draw: the window server's materials (the toolbar's and the window's translucent backdrop come out as the flat background color), and an active window (the window is never key, so the traffic lights are gray and the toolbar looks inactive). A sheet is drawn from its own window once there is one (E06-T06).

## Building and launching the `.app`

```
Scripts/make-app.sh [debug|release]     # default release; OUT=<dir> to choose the folder
Scripts/check-app.sh [debug|release]    # builds into a temporary folder; OUT=<dir> keeps it
```

`make-app.sh` builds `BibleSlides` from its checkout and writes `<OUT>/Bible Slides.app`, replacing an older one. `OUT` defaults to the main checkout's gitignored `local/out/app/`; a folder inside ProPresenter's folders is refused (exit 2) by the check in `Scripts/lib/propresenter-folders.sh`, the one `make-user-folders.sh` makes ([cli](cli.md#the-folders-for-the-users-checks)).

```
Bible Slides.app/Contents/
  Info.plist        Bible Slides, app.bibleslides.BibleSlides, 0.1.0, LSMinimumSystemVersion 14.0,
                    NSHighResolutionCapable, NSPrincipalClass NSApplication,
                    NSDocumentsFolderUsageDescription (why it reads the theme under Documents)
  MacOS/BibleSlides
  Resources/        every resource bundle the build made: BibleVersesForProPresenter_SlidesCore.bundle
                    (the bundled translations and the book names), SwiftProtobuf_SwiftProtobuf.bundle
  _CodeSignature/
```

The app finds the core's bundle in `Contents/Resources`, its main bundle's resources ([translations](translations.md)). The script clears extended attributes, signs the nested bundles and then the app ad hoc (`codesign --force --sign -`), and fails unless `codesign --verify --deep --strict` passes.

`check-app.sh` is the check that the `.app` builds and launches, run by hand and by the epic's gate; `swift test` doesn't run it (a build inside a test run would wait on the build folder's lock). It makes the app, then starts it twice with `--screenshots`, and fails unless each run writes all seven pictures and their region files within 120 s:

1. the binary inside the bundle, which must end with 0;
2. the bundle through LaunchServices, as Finder opens it: `open -n -W "Bible Slides.app" --args --screenshots …`. An app opened this way answers for itself to macOS's privacy rules and would wait on the Documents folder's prompt, so this run gets only paths in a temporary folder: a copy of the theme and the pictures' folder, moved into the work folder afterwards.

The theme is the church's at its default path when it exists, only read (the first run reads it through the app's copy; the script checks its date and size haven't changed); without it, the pictures show the missing-theme states.

Copied to another Mac, the app is unsigned for Gatekeeper: macOS may block it once. `xattr -dr com.apple.quarantine "Bible Slides.app"`, or System Settings ▸ Privacy & Security ▸ `Open Anyway`, lets it open.

## Tests

- `AppModelTests`, `PlanningTests`, `ThemeTests`, `ThemeLoadingTests`, `PreferencesTests`, `ScreenTextTests`, `SentenceTests`: the model without any view: the theme read off the main actor (a reader that blocks until released: the model usable meanwhile, the result arriving, a later choice winning, a refused read's sentence), the sentences the screens show, every action and its undo and redo, the newest plan winning over a slower older one (a measurer that blocks until released), each theme problem and its recovery, the preferences round trip and broken stores, the list never stored, the theme read from the copy with its folder unchanged.
- `LaunchOptionsTests`, `ScreenshotWalkTests`: the command line, and the walk's dependencies (settings in memory, a temporary cache).
- `ScreenshotTests`: runs the built `BibleSlides` with `--screenshots` over the fixture theme (60 s at most) and checks the exit code, that the folder holds exactly the pictures and their region files, each picture's size (1280 × 800 times the scale), and that each named region holds drawn content, not one flat color. The check itself is tested on made-up pictures.
- `ResourceBundleTests` (in `SlidesCoreTests`): the core's bundle is found in an app's `Contents/Resources`.

The launch through LaunchServices is checked by `check-app.sh` only.

## Decisions

| What | Why |
|---|---|
| Undo is the model's own stack of `Workspace` values, not `UndoManager` steps | A plain value per step makes undo trivial to test, and restoring it replans like any change |
| An older plan runs to its end and is dropped, not cancelled | A build can't be interrupted; dropping by the change's number is enough to show only the newest output |
| The app writes pictures of its own screens | A screen capture needs a permission and a visible window; pictures written by the app work in any run, so every screen is checked every time |
| Screenshot mode keeps its settings in memory and its cache in a temporary folder | A run of the walk must leave the user's preferences and cache as they were |
