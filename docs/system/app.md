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
| `translations` (each a `TranslationChoice`: ID and name), `loadTranslation` | `BundledTranslations.ids` with `BundledTranslations.names`, `BundledTranslations.load` | made-up translations in memory, and `broken`, which can't be loaded |
| `measurer` | `TextKitMeasurer` | the fake measurer |
| `themeFile` | `~/Documents/ProPresenter/Themes/Basic theme/Theme` (only read) | the fixture theme in a temporary folder |
| `cacheFolder` | `~/Library/Caches/app.bibleslides.BibleSlides/` | a temporary folder |
| `preferences` (a `SettingsStore`) | `UserDefaults.standard` | `MemorySettings`, in memory: no test touches the user's preferences |
| `exportFolder` | `~/Documents/BibleSlides/` | |
| `readTheme` | `ProThemeFile.readCopy` | a reader that blocks on a chosen file until released, or one that is refused; the test harness waits for reads still running before it removes its folder |

### The workspace

`Workspace` is a plain value: what the operator made, and what undo restores. It holds the `Job` (the entries and the list's settings: mode, reference mode, verse numbers, whether the reference follows the text; [planning](planning.md#the-job)), `translationIDs` (language 1, and language 2 when chosen) and `typedInID` (the translation the list is typed in, IN-9; nil means language 1's). The selection, the inspector and the Paste screen's text are not part of it: undo never moves them.

The model starts on `screen == .paste` with an empty list and the remembered settings, starts reading the theme and plans the empty list (which loads the chosen translations). `init` returns at once: the window never waits on the theme.

### Actions

| Action | What it does | Undo |
|---|---|---|
| `readList()` | `pasteText` becomes the entries, one per entry of the text with the parser's text; the screen becomes `.workspace`; the settings stay. Nothing while `canReadList` is false (blank text, the theme still read, or the workspace open: reading again would drop its edits) | clears both stacks |
| `requestNewList()` | `New List` (⌘N): on Paste or with no entries, `newList()` at once; otherwise sets `pendingNewList`, and the window asks `Start a new list?` (`The current list will be cleared.`, `New List`, `Cancel`), answered by `confirmNewList()` or `cancelNewList()` | |
| `newList()` | empty text, no entries, back to `.paste` | clears both stacks |
| `setTranslations(_:typedIn:)` | one or two IDs (a repeated one counts once); `typedIn` counts only when it is one of them and not language 1 | a step |
| `language1ID`, `language2ID`, `typedInChoiceID` (settable, for the pickers) | language 1's translation (choosing language 2's leaves language 2 at none); language 2's, nil for none (choosing language 1's is none); the translation the list is typed in, language 1's unless language 2's is chosen. Each goes through `setTranslations`, so a typed-in translation no longer chosen goes back to language 1 | a step |
| `setMode(_:)`, `setReferenceMode(_:)`, `setShowVerseNumbers(_:)`, `setReferenceFollowsText(_:)` | the list's settings (the last: each reference box moves up by the lines its verse box leaves empty, OUT-18; on by default) | a step |
| `fix(_:text:)` | the entry's new text; its ID, and the color and breaks that hang on it, stay | a step |
| `add(_:after:)` | the entries of the text (several lines add several) after the given entry, or at the end | a step |
| `remove(_:)` | the entry goes, and the selection with it if it was selected | a step |
| `setColor(_:for:)` | the entry's group color; nil takes the palette's | a step |
| `dropFile(_:)` | a file dropped on Paste, or chosen with `Open List…`: its text replaces `pasteText`, or `pasteNotice` says why not and the text stays (see below). Nothing while `canOpenList` is false (the workspace), nor for a link that isn't to a file (a web page's link dropped on the window) | not a model step |
| `chooseThemeFile(_:)` | reads that file instead (see below) | not undone |
| `setExportFolder(_:)` | remembers the folder (used by the Export sheet, E06-T06) | not undone |
| `undo()`, `redo()` | restore the previous or next workspace | |

Each step is also registered with the window's `UndoManager` (`undoManager`, set from the view's environment): the standard Edit ▸ Undo and Redo go to a focused text field's typing, else to the window's manager, which calls the model's `undo()` or `redo()` (each registers the way back, so redo works too). `readList()` and `newList()` clear the manager's actions, the Paste screen's typing included. One exception, on purpose: `New List` on Paste (no question is asked there) empties the text area as one change of the text view's own, registered after the clearing, so ⌘Z brings the text back. That step lives only in the AppKit text view's undo, which no test here reaches. A step is the workspace as it was before the change. On Paste a change of the settings is remembered and replans but makes no step: there is no list yet, and the next `readList()` would clear it anyway. A change to the same value makes no step, and a new change after an undo drops the redo stack. Undo and redo restore the whole workspace, remember its settings and replan, so the output shown is the restored workspace's, never a stale one. `canUndo` and `canRedo` say whether a step is there.

### Planning, and the newest wins

Every change replans. The model numbers the change, captures the workspace and the theme, and runs the plan in a detached task, off the main actor. Plans may overlap: an older plan isn't interrupted (a build can't be), but when it ends its result is dropped unless its number is still the newest. So `output` always belongs to the newest change. `isPlanning` is true until the newest plan ends; `settled()` returns once no theme read and no plan is running (for tests and the screenshot walk).

The planner loads a translation when it is first chosen, once, under a lock, and keeps it, or why it couldn't be loaded, for later plans (a loaded one stays in memory, the KJV's 4.6 MB included, so choosing it again replans at once). A translation never chosen is never loaded: the pickers' names come with the dependencies. A plan sets three things:

- `output`: the job's `Job.Output`; nil before the first plan and while nothing can be planned.
- `problem`: why nothing can be planned, in one sentence: a chosen translation that can't be loaded, the theme problem's sentence, or a build error (a theme without the Bible layouts, a font that isn't installed). The words are the error's own sentence, the one the command-line tool prints (`Explanation.sentence(of:themeFile:)`, [planning](planning.md#the-job)), with a capital first letter: `The font "X" of the theme file "Theme" is not installed on this Mac`. The entries stay editable, and the next change that can be planned clears it.
- `translations`: the chosen translations' `TranslationInfo`, in language order (the typed-in choice's choices). The plan also keeps the translation the list is typed in, whose book names name an ambiguous book's candidates in the review rows. `translationsNumberDifferently` is true when the two number verses differently; only then is the typed-in choice offered.

### The theme copy (PL-2)

The theme file is never read in place: `readTheme` (`ProThemeFile.readCopy`) copies it into a folder of its own, `<cacheFolder>/theme/<UUID>/`, and reads the copy; the folder is removed when the read ends (the theme read is kept in memory). Reads may overlap, so no read touches another's copy.

**The read never blocks the window.** It runs off the main actor, like a plan: started from Finder, the first read of a theme under `~/Documents` waits on macOS's prompt for the Documents folder (the `.app` says why it asks: `NSDocumentsFolderUsageDescription`). While it runs, `isReadingTheme` is true, `theme` and `themeProblem` are nil, nothing is planned over a theme (a plan still loads the translations), `output` and `problem` are cleared, `Read the List` is off, and `themeReadingText` says `Reading the theme file "Theme"…`, on Paste beside the button and in the preview's empty text. When it ends the model sets `theme` or `themeProblem` and replans. Reads may overlap, numbered like plans: only the newest read is kept, so a file chosen while another is read wins whichever ends first. The file in use is `themeFile`: the chosen one, else the default. `theme` is the theme read; `themeProblem` says why it can't be: a `ThemeProblem` with the file it looked for and one sentence: the format module's (`ProThemeFile.readCopy`, [format](format.md)), capitalized: `Can't find the theme file "Theme"` (missing), `Can't read the theme file "Theme"` (there but unreadable) or `The theme file "Theme" can't be used: <why>` (not a theme). `shownPath` gives the file with the home folder as `~`.

`chooseThemeFile(_:)` reads the chosen file the same way and replans once it is read; the list stays as it is, and a file that can be read is remembered. So a theme problem is recovered from without a restart.

Opened from Finder, the app asks for itself whether it may read `~/Documents`: macOS shows its prompt for the Documents folder the first time the app copies the theme from there, and the read waits for the answer while the window stays usable. `Don't Allow` gives the theme problem `Not allowed to read the theme file "Theme". Choose it with Choose Theme File… to allow it.` (the format module's sentence, then the app's own): a file chosen in the open panel may be read.

### A dropped file

`dropFile(_:)` reads the file at once (`DroppedFile.text(of:)`, on the main actor: it is at most 1 MB). A link (a symbolic link) is followed to its file. The sentences share one voice: each names the file as dropped, in straight quotes, without a full stop. Each refusal adds one to `refusalCount`. Taken: UTF-8 with or without its byte order mark, and UTF-16 with its mark; `\r\n` and `\r` become `\n`. Refused, with the text left as it was:

| The file | `pasteNotice` |
|---|---|
| a word processor's document or a PDF: `.rtf`, `.rtfd`, `.doc`, `.docx` or `.pdf` by its name, or text that starts with `{\rtf` whatever its name | `The file "notes.rtf" isn't plain text: paste the list instead` |
| missing, a folder, a link to nothing, or unreadable | `Can't read the file "list.txt"` |
| larger than 1 MB (1 048 576 bytes) | `The file "list.txt" is larger than 1 MB: too large for a list` |
| holds a NUL byte, or is neither UTF-8 nor marked UTF-16 | `The file "list.txt" isn't text` |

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
| `translationChoices` | every translation that can be chosen for language 1 and 2, by ID and name (`TranslationChoice`), from the start: the dependencies' `translations`, none loaded. A chosen one that can't be loaded stays chosen, and `problem` says why |
| `reviewRows` | per entry: its ID, its text as typed, its result in words (`2 slides`, or the outcome's or error's own sentence, capitalized: `No book called "Нечто"`, `"Jo" could be JOS, JOB, JOL, JON or Иоанна` by the typed-in translation's book names; nil while nothing is planned) and its status (`notPlanned`, `read`, `needsAttention`) |
| `reviewEmptyText` | `The list is empty. Add a reference below.` when there are no entries |
| `attentionCount`, `attentionText` | the entries the newest plan couldn't read or find; `1 needs attention`, `2 need attention`, nil at 0 |
| `previewGroups` | per group of the deck: its place, name, color, count (`4 slides`), slide labels and entry |
| `previewEmptyText` | `themeReadingText` while the theme is read; `No slides until the theme file can be read.` with a theme problem; `No slides until the problem above is solved.` with another problem; `Nothing planned yet.`, `No slides yet: the list is empty.` or `None of the entries gives slides. Fix or remove the marked ones.`; nil when there are slides |
| `problemNotice` | the bar for `problem`: its sentence, `Looked for <file>` and whether `Choose Theme File…` is offered (both only when the theme file is the problem); nil without a problem |
| `pendingNewList` | the window asks before a new list clears the entries |
| `inspectorMenuTitle` | `Show Inspector` or `Hide Inspector` |
| `canReadList` | on Paste, with text that isn't blank, once the theme has been read |
| `canOpenList` | on Paste: `Open List…` is on, and `dropFile` takes a file |
| `pasteNotice` | why the file dropped on Paste wasn't taken, in one sentence; cleared by the next edit of `pasteText` or the next drop |
| `refusalCount` | how many dropped or opened files were refused; the view announces `pasteNotice` each time it grows, so a second refusal with the same sentence is heard too |
| `isReadingTheme`, `themeReadingText` | the theme is being read; `Reading the theme file "Theme"…`, nil once read |

## The window

The look and the words of every screen follow [DESIGN.md](../../DESIGN.md): its tokens, components and rules, and its checklist for adding a screen.

One `Window` scene titled `Bible Slides` (the name the Window menu shows; the toolbar doesn't: `.unified(showsTitle: false)`): ⌘N never opens a second one, and closing it quits the app. Its default size is 1280 × 800 and its smallest 1000 × 700 (the content's smallest height is 648, the window less its 52 pt toolbar). The pane in view follows `screen`: Paste, or the workspace.

**Toolbar.** At the leading edge `New List` and `Add` (`.navigation`); in the middle the warning mark, the attention count in the primary color and `Next Issue` on one baseline (`.principal`), shown only while `attentionCount` is above 0; at the trailing edge `Inspector` and `Export…` (`.automatic`, after a `Spacer` item, which becomes the toolbar's flexible space: without it they follow the middle items). The toolbar is attached over the inspector too, so the trailing items stay at the window's edge with the inspector open. Each button shows its name and its icon (`.labelStyle(.titleAndIcon)` on each button, so the style doesn't reach the panes). `New List` asks first when the workspace has entries (`requestNewList`): a standard confirmation dialog, `Start a new list?`, `The current list will be cleared.`, `New List` / `Cancel`.

**One warning mark.** `WarningMark` is the system's `exclamationmark.triangle.fill` as a palette: the triangle in the system orange, its `!` in white (against the window's background 2.1:1 in light mode and 6.6:1 in dark; the multicolor yellow was 1.4:1 in light mode, and a hierarchical orange's pale fill 1.2:1), 18 pt wide, with an accessibility label: in the problem bar, the review rows and the toolbar's count. Every row's mark takes the same 18 pt, so read and attention rows start their text at the same x.

**Menus.** Every action, with its shortcut. The items whose ticket isn't built are there with their shortcut, and off.

| Menu | Item | Shortcut | Until then |
|---|---|---|---|
| File | `New List` (replaces the system's New) | ⌘N | |
| File | `Open List…`: the standard open panel for one file of any kind, as a sheet on the window; the file goes to `dropFile`, as a dropped one does, which says why when it can't be taken | ⌘O | on while `canOpenList` (Paste) |
| File | `Export…` (replaces the Save items) | ⌘E | off until E06-T06 (Export) |
| Edit | `Undo`, `Redo`: the system's items | ⌘Z, ⇧⌘Z | |
| List | `Read the List` (the Paste screen's button has ⌘↩ too, see below) | ⌘↩ | |
| List | `Add` | ⌘L | off until E06-T03 (Review) and E06-T04 (the builder) |
| List | `Next Issue` | ⌘' | off until E06-T03 |
| View | `Show Inspector` / `Hide Inspector` | ⌥⌘I | |

The toolbar's `Add`, `Next Issue` and `Export…` are off the same way.

**Paste** (`PasteView`). Top to bottom: the problem bar when there is one (from `problemNotice`, inset with rounded corners: the sentence, `Looked for <file>` and `Choose Theme File…`, an open panel whose file goes to `chooseThemeFile`); `Paste the list of references`; the text area, which takes the space; `pasteNotice` with the warning mark, when a dropped file wasn't taken; and one row: the list's settings (`Language 1`, `Language 2`, `List numbered as` while `translationsNumberDifferently`, `Verses per slide`) and, at the trailing edge, `⌘↩` in the secondary color, tertiary while `canReadList` is false (hidden from VoiceOver; the button's help says it) and `Read the List` (prominent, the regular control size like the row, off while `canReadList` is false), with a small spinner and `themeReadingText` before them while the theme is read. The button carries ⌘↩ itself as well as the List menu's item: the window takes the key before the menu, and the text view doesn't, so ⌘↩ reads the list with the caret in the text area (checked once by hand-built key events in a walk: the window took it and the workspace opened). The problem bar's `Looked for <file>` is in the primary color (the secondary was too faint on the yellow tint), can be selected, and has the whole path as its help, for when the line shortens it. `pasteNotice` is announced to VoiceOver on every refusal (`refusalCount`), the same sentence again included. The settings row starts at the text area's leading edge and the button ends at its trailing edge; in a narrow window, or beside the inspector, the settings wrap into more rows (`FlowLayout`) and the button stays on the last one's baseline. (`ViewThatFits` was tried there: with the inspector open on a 1000-pt window it sent the window's layout round in a loop until AppKit stopped the app.)

- *The text area* (`PasteTextArea`) is the system's plain text view in its scroll view, in the body text style (`NSFont.preferredFont(forTextStyle: .body)`), nothing corrected or replaced as you type, with the caret in it when the screen appears (taken a run-loop turn after it comes into the window, once SwiftUI has set the window's first responder). Tab and Shift-Tab move to the next and previous control instead of typing a tab: a list never needs one. They go through the window's key view loop, and when it doesn't move on from the area, to the area's own next or previous valid key view. With the system's Keyboard navigation off, Tab moves only between text fields, so from the area it reaches no pop-up or button; with it on, Tab goes to `Language 1` and Shift-Tab back to a button (checked once with hand-built key events in a walk on a Mac with it on: the loop moved on by itself, and no tab was typed). Its placeholder, `PasteTextArea.example` (`Ин 3:16; Притчи 9:1-6`), shows only while the text is empty, in line with the text, and is hidden from VoiceOver; the area is named `List of references`, with the hint `For example: ` and the same example. Its typing is undone by the window's undo manager; a text set by the model (a dropped file, `New List` on Paste) replaces the whole text as one undoable change.
- *A dropped file.* The whole screen takes a file dropped on it. The system's text view would type a dropped file's path, so the text area hands a dragged file to `dropFile` itself (`FileDropTextView`); text dragged in is typed as usual. While a file is over the screen, the text area's border is the system's focus ring color, 3 pt wide.

**Workspace.** A split view: Review on the left (300 to 560 pt wide; it opens at 300, since `HSplitView` ignores an ideal width), Preview on the right (at least 340, so the workspace fits beside the inspector at the window's smallest width).

- *Review* lists `reviewRows`, selectable, bound to `selection`, and takes the focus when the workspace appears (the arrows move through it at once): a check for a read entry, the warning mark for one that needs attention, with the reason under its text; the count on the right. At its foot an `Add a reference…` field, off. The real rows, the add field and `Next Issue` come with E06-T03, the builder with E06-T04.
- *Preview* lists `previewGroups`: each group's color dot, name and count, and its slide labels as text. The drawn slides come with E06-T05 (Preview). While `problem` is set a bar across its top, edge to edge with a divider under it and its content 20 pt in (in line with the group headers), shows `problemNotice`.
- Each pane shows its empty text when it has one.

**Inspector** (⌥⌘I, 360 to 420 pt wide, opening at 360): a form with `Translations` (`Language 1`, `Language 2`, and `List numbered as` while the two number verses differently) and `Slides` (`Verses per slide`: `As Many as Fit`, `One`; `Reference`: `This Slide's Verses`, `Whole Passage`, `Last Slide Only`, `None`; `Verse numbers`; `Reference follows the text`). At 360 its longest row, `List numbered as` with `Синодальный перевод`, fits whole; so the window's content is at least 640 wide (1000 less 360), and at the smallest window the inspector is 360 on Paste and in the workspace alike. Each change is a model action, so it replans and, in the workspace, can be undone.

**One set of settings controls.** `ListSettingsControls(rows:)` is every control over the list's settings, with its labels and choices. The labels are in sentence case (`Verses per slide`, `List numbered as`, `Verse numbers`); the choices, like buttons and menu items, in title case (`As Many as Fit`, `This Slide's Verses`): `.translations` (the two languages, from `translationChoices`, language 2 with `None` first; the typed-in choice, from `translations`, only while `translationsNumberDifferently`), `.mode`, and `.slideText` (the reference, verse numbers, reference follows the text). It gives its controls without a container: Paste lays `[.translations, .mode]` out in its row, the inspector `.translations` and `[.mode, .slideText]` in its form. So a change in either place shows in the other: both read the same model. The language pickers have all their choices from the first instant, so each pop-up has its width (its longest name) from the start.

## Pictures of the screens (`--screenshots`)

```
BibleSlides --screenshots <folder> [--theme <file>]
```

Started this way, the app walks through its states and writes a picture of the window in each into the folder, then quits with 0 (or 1, printing `error: the screenshots stopped: <why>`). `--theme` without `--screenshots` prints the usage and exits with 2; arguments that aren't the app's (LaunchServices and Xcode add some) are ignored.

In this mode the app is not a foreground app (no Dock icon, no menu bar, it never takes the keyboard), and its window's state isn't saved. The model has the app's own dependencies, except that the settings are kept in memory only and the cache folder is a temporary folder, removed at the end; the theme is the given file, else the default one, read through its copy. The app writes nothing outside the folder and that cache.

| Picture | State | Regions |
|---|---|---|
| `01-paste-empty` | Paste, empty | `toolbar`, `paste`, `paste.text`, `paste.settings`, `paste.read` |
| `02-paste-text` | Paste with the sample list (`Ин 3:16-17`, `Пс 22:1-6`, `Нечто 1:1`, `1. Ин 3:16`: a passage, a psalm, a book that doesn't exist, an ambiguous book) | the same |
| `02b-paste-two-languages` | the same with the KJV as language 2: it numbers verses differently from the Synodal, so `List numbered as` shows | the same |
| `02c-paste-inspector` | the same with the inspector open | the same and `inspector` |
| `02c-paste-inspector-smallest` | the same at the smallest window, 1000 × 700: the guard against the settings row's old layout loop, and the check that the inspector's names fit | the same |
| `07-paste-file-refused`, `-dark` | language 2 back to none (on Paste that is no undo step), the inspector closed, and an RTF file (written in the walk's temporary folder) dropped: the text stays, `The file "Notes.rtf" isn't plain text: paste the list instead` under it | those of `01-paste-empty` and `paste.notice` |
| `03-workspace` | the list read, its first entry selected | `toolbar`, `review`, `preview`, each row `review.row.<n>` (from 1), each group `preview.group.<n>` |
| `03-workspace-dark` | the same, in dark mode | the same |
| `04-workspace-inspector` | the inspector open | the same and `inspector` |
| `05-nothing-planned`, `-dark` | a theme file that doesn't exist chosen: the problem bar | `toolbar`, `review`, `preview`, `problem`, `review.row.<n>` |
| `06-paste-no-theme`, `-dark` | `New List` with that theme: the problem on Paste | those of `01-paste-empty` and `problem` |

Before each picture the walk waits for `settled()`, then for six turns of 100 ms, keeping the window at its size (1280 × 800, or 1000 × 700 for `-smallest`) and laying it out: SwiftUI applies a change on a later turn of the run loop and the inspector slides in on its own clock, and an off-screen window gives no signal that both are done, so a fixed wait it is. Each picture is `<name>.png` at scale 2 whatever screen the window is on (2560 × 1600 for the default size), and `<name>.regions.json` beside it. The walk first puts the window on the screen with the highest scale: a Mac may have a 1x and a 2x screen, and the window lands on either (this one has a 1x main screen and a 2x built-in one). The picture is drawn into the walk's own scale-2 bitmap, so its size never depends on the screen; on a 2x screen it is sharp, on a Mac with only 1x screens its controls come out soft:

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

`check-app.sh` is the check that the `.app` builds and launches, run by hand and by the epic's gate; `swift test` doesn't run it (a build inside a test run would wait on the build folder's lock). It makes the app, then starts it twice with `--screenshots`, and fails unless each run writes all fourteen pictures and their region files within 120 s:

1. the binary inside the bundle, which must end with 0;
2. the bundle through LaunchServices, as Finder opens it: `open -n -W "Bible Slides.app" --args --screenshots …`. An app opened this way answers for itself to macOS's privacy rules and would wait on the Documents folder's prompt, so this run gets only paths in a temporary folder: a copy of the theme and the pictures' folder, moved into the work folder afterwards.

The theme is the church's at its default path when it exists, only read (the first run reads it through the app's copy; the script checks its date and size haven't changed); without it, the pictures show the missing-theme states.

Copied to another Mac, the app is unsigned for Gatekeeper: macOS may block it once. `xattr -dr com.apple.quarantine "Bible Slides.app"`, or System Settings ▸ Privacy & Security ▸ `Open Anyway`, lets it open.

## Tests

- `AppModelTests`, `PlanningTests`, `ThemeTests`, `ThemeLoadingTests`, `PreferencesTests`, `ScreenTextTests`, `SentenceTests`: the model without any view: the theme read off the main actor (a reader that blocks until released: the model usable meanwhile, the result arriving, a later choice winning, a refused read's sentence), the sentences the screens show, every action and its undo and redo, the newest plan winning over a slower older one (a measurer that blocks until released), each theme problem and its recovery, the preferences round trip and broken stores, the list never stored, the theme read from the copy with its folder unchanged.
- `PasteTests`, `NewListAndUndoTests`: the Paste screen's rules: the translation choices from the start and a chosen one that can't be loaded, the typed-in choice going back to language 1, blank text not read, a setting on Paste remembered but no undo step, each kind of dropped file (a document, a link, a web link), `canOpenList`; the new-list question and the window's undo manager.
- `ReferenceModeModelTests`: the reference modes `last` and `none` through the model: each replans (`Ин 3:16-17`, one verse a slide: the whole reference on the last slide only, or on none; the group name unchanged), is undone and redone as one step, and is remembered by the next model.
- `LaunchOptionsTests`, `ScreenshotWalkTests`: the command line, and the walk's dependencies (settings in memory, a temporary cache).
- `ScreenshotTests`: runs the built `BibleSlides` with `--screenshots` over the fixture theme (60 s at most) and checks the exit code, that the folder holds exactly the pictures and their region files, each picture's size (1280 × 800, or 1000 × 700 for `-smallest`, at scale 2), that each named region is at least 10 × 10 points (one line of text is) and holds drawn content, not one flat color, looked at pixel by pixel; in the workspace's pictures each of the sample list's four rows and two groups is a region of its own, so a list or a preview that drew nothing fails. The check itself is tested on made-up pictures.
- `ResourceBundleTests` (in `SlidesCoreTests`): the core's bundle is found in an app's `Contents/Resources`.

The launch through LaunchServices is checked by `check-app.sh` only. What no test here drives: a real drag from Finder onto the text area or the screen, a real ⌘↩ or Tab pressed while the caret is in the text area, the open panel of `Open List…`, and VoiceOver's announcement. In the walk the app is never active, and there SwiftUI doesn't refresh the main menu from the model (an item's title and on/off stay as at launch); whether the active app refreshes it is looked at by hand.

## Decisions

| What | Why |
|---|---|
| Undo is the model's own stack of `Workspace` values, not `UndoManager` steps | A plain value per step makes undo trivial to test, and restoring it replans like any change |
| An older plan runs to its end and is dropped, not cancelled | A build can't be interrupted; dropping by the change's number is enough to show only the newest output |
| The app writes pictures of its own screens | A screen capture needs a permission and a visible window; pictures written by the app work in any run, so every screen is checked every time |
| Screenshot mode keeps its settings in memory and its cache in a temporary folder | A run of the walk must leave the user's preferences and cache as they were |
