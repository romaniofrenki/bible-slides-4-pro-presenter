# App

`Bible Slides` is a SwiftUI app with one window over one state model. This doc covers its shell: the targets, the model, the window, the Review list (IN-6), the Preview pane (PRV-1, PRV-2), the Export sheet, the pictures it writes of its own screens, and how the `.app` is built and launched (PL-1; PL-2: the theme copy and the refusal of ProPresenter's folders; PL-3's version line). The screens still to build are in the [app design](../designs/app.md#screens).

## Where it lives

| Target | What it holds |
|---|---|
| `BibleSlidesUI` (`Sources/BibleSlidesUI/`) | `Model/`: `AppModel`, `Workspace`, the planner, the theme copy, the preferences and the texts the screens show. `Preview/`: the preview's state (`PreviewModel`), a slide's marks (`SlideMarks`), its picture (`SlideRenderer`) and the slide's colors (`SlidePaint`). `Views/`: the scene, the menus and the views. `Screenshots/`: the walk that writes the pictures and the region markers. `LaunchOptions.swift`: the command line. Depends on `SlidesCore` and `ProPresenterFormat`; no SwiftProtobuf, no schema types ([0005](../decisions/0005-domain-model-and-one-format-module.md)) |
| `BibleSlides` (`Sources/BibleSlides/main.swift`) | The executable: only calls `BibleSlidesApp.main()` |
| `BibleSlidesUITests` | The model's tests, without any view, and the screenshot test that runs the built binary. Depends on `BibleSlides` so the binary is built before the tests |

## The model

`AppModel` is `@MainActor @Observable`. Views read its properties and call its actions; no view computes anything. It is made from `AppModel.Dependencies`:

| Dependency | `live()` | Tests |
|---|---|---|
| `translations` (each a `TranslationChoice`: ID and name), `loadTranslation` | `BundledTranslations.ids` with `BundledTranslations.names`, `BundledTranslations.load` | made-up translations in memory, and `broken`, which can't be loaded |
| `measurer` | `TextKitMeasurer` | the fake measurer |
| `renderer` (internal) | a `SlideRenderer` over the same `TextKitMeasurer`, so the preview lays text out as the planner measured it | a `SlideRenderer` with real fonts, on purpose: the model's tests plan with the fake measurer and count slides and marks; the drawing has tests of its own |
| `themeFile` | `~/Documents/ProPresenter/Themes/Basic theme/Theme` (only read) | the fixture theme in a temporary folder |
| `cacheFolder` | `~/Library/Caches/app.bibleslides.BibleSlides/` | a temporary folder |
| `preferences` (a `SettingsStore`) | `UserDefaults.standard` | `MemorySettings`, in memory: no test touches the user's preferences |
| `exportFolder` | `~/Documents/BibleSlides/` | a folder in a temporary folder |
| `presets` (a [`PresetStore`](model.md#the-presets-store-presetstore-th-4)), `presetsProblem` | `~/Library/Application Support/Bible Slides/`; should that folder be refused (inside ProPresenter's folders), a temporary store and the refusal's sentence, capitalized, as `presetsProblem` | by default a store in a new temporary folder (holding nothing until a preset is saved); the preset tests give one in the harness's folder; the screenshot walk a temporary one. No test reaches the app's own presets |
| `exporting` (an `ExportSheet.Dependencies`): `home`, `now`, `installedVersion`, `presentationData`, `showInFinder` | the home folder (where ProPresenter's folders are), the clock, `ProPresenterVersion.check()`, `ProPresentationFile.data`, Finder (`NSWorkspace.activateFileViewerSelecting`) | a made-up home in a temporary folder with ProPresenter's two per-user folders, a fixed day, a chosen version check, a writer whose file the validator refuses, a recorder instead of Finder |
| `readTheme` | `ProThemeFile.readCopy` | a reader that blocks on a chosen file until released, or one that is refused; the test harness waits for reads still running before it removes its folder |

### The workspace

`Workspace` is a plain value: what the operator made, and what undo restores. It holds the `Job` (the entries and the list's settings: mode, reference mode, verse numbers, whether the reference follows the text; [planning](planning.md#the-job)), `translationIDs` (language 1, and language 2 when chosen), `typedInID` (the translation the list is typed in, IN-9; nil means language 1's), and `presetID1` and `presetID2`: the saved preset for one language and for two, by `StoredPreset.id` (TH-4; nil means the built-in one, see [below](#the-presets-in-use-th-4)). The selection, the inspector and the Paste screen's text are not part of it: undo never moves them.

The model starts on `screen == .paste` with an empty list and the remembered settings, starts reading the theme and plans the empty list (which loads the chosen translations). `init` returns at once: the window never waits on the theme.

### Actions

| Action | What it does | Undo |
|---|---|---|
| `readList()` | `pasteText` becomes the entries, one per entry of the text with the parser's text; the screen becomes `.workspace`; the settings stay. Nothing while `canReadList` is false (blank text, the theme still read, or the workspace open: reading again would drop its edits) | clears both stacks |
| `requestNewList()` | `New List` (⌘N): reads an edit in progress first; on Paste or with no entries, `newList()` at once; otherwise sets `pendingNewList`, and the window asks `Start a new list?` (`The current list will be cleared.`, `New List`, `Cancel`), answered by `confirmNewList()` or `cancelNewList()` | |
| `newList()` | empty text, no entries, back to `.paste` | clears both stacks |
| `setTranslations(_:typedIn:)` | one or two IDs (a repeated one counts once); `typedIn` counts only when it is one of them and not language 1 | a step |
| `language1ID`, `language2ID`, `typedInChoiceID` (settable, for the pickers) | language 1's translation (choosing language 2's leaves language 2 at none); language 2's, nil for none (choosing language 1's is none); the translation the list is typed in, language 1's unless language 2's is chosen. Each goes through `setTranslations`, so a typed-in translation no longer chosen goes back to language 1 | a step |
| `setMode(_:)`, `setReferenceMode(_:)`, `setShowVerseNumbers(_:)`, `setReferenceFollowsText(_:)` | the list's settings (the last: each reference box moves up by the lines its verse box leaves empty, OUT-18; on by default) | a step |
| `fix(_:text:)` | the entry's new text; its ID, and the color and breaks that hang on it, stay | a step |
| `add(_:after:)` | the entries of the text (several lines add several) after the given entry, or at the end; returns their IDs | a step |
| `remove(_:)` | the entry goes, and the selection with it if it was selected | a step |
| `setColor(_:for:)` | the entry's group color; nil takes the palette's | a step |
| `setPreset(_:languages:)` | the preset for one language or for two, by ID; nil takes the built-in one | a step |
| `setOverrides(_:for:)` (internal) | the entry's breaks set by hand; the screenshot walk forces a join with it until breaks can be set in the preview (PRV-3) | a step |
| `dropFile(_:)` | a file dropped on Paste, or chosen with `Open List…`: its text replaces `pasteText`, or `pasteNotice` says why not and the text stays (see below). Nothing while `canOpenList` is false (the workspace), nor for a link that isn't to a file (a web page's link dropped on the window) | not a model step |
| `chooseThemeFile(_:)` | reads that file instead (see below) | not undone |
| `setExportFolder(_:)` | remembers the folder files are exported to; the Export sheet calls it when a file is saved there | not undone |
| `openExport()`, `closeExport()` | `Export…` (⌘E): reads an edit in progress (`commitEditing`), then opens the Export sheet (`exportSheet`) in the workspace, nothing on Paste or while a sheet is open (`canOpenExport`); `Cancel`, `Done` and ⎋ close it. While it is open `New List` is off too (`canStartNewList`; `requestNewList` does nothing) | not a model step |
| `goTo(_:)` | an item of the sheet's "Before you save": closes the sheet and goes to its place (`reveal`, as `Next Issue` does): its entry, or for a slide's item that slide in the preview with its entry, scrolled to | not a model step |
| `undo()`, `redo()` | restore the previous or next workspace | |
| the Review list's: `chooseCandidate`, `beginEditing`, `commitEditing`, `cancelEditing`, `focusAddField`, `commitAdd`, `cancelAdd`, `removeSelection`, `nextIssue`, `handleListKey`, `reviewAppeared`, `reviewFocusChanged` | [below](#the-review-list) | a step each that changes the list |

Each step is also registered with the window's `UndoManager` (`undoManager`, set from the view's environment): the standard Edit ▸ Undo and Redo go to a focused text field's typing, else to the window's manager, which calls the model's `undo()` or `redo()` (each registers the way back, so redo works too). `readList()` and `newList()` clear the manager's actions, the Paste screen's typing included. One exception, on purpose: `New List` on Paste (no question is asked there) empties the text area as one change of the text view's own, registered after the clearing, so ⌘Z brings the text back. That step lives only in the AppKit text view's undo, which no test here reaches. A step is the workspace as it was before the change. On Paste a change of the settings is remembered and replans but makes no step: there is no list yet, and the next `readList()` would clear it anyway. A change to the same value makes no step, and a new change after an undo drops the redo stack. Undo and redo restore the whole workspace, remember its settings and replan, so the output shown is the restored workspace's, never a stale one. `canUndo` and `canRedo` say whether a step is there.

### Planning, and the newest wins

Every change replans. The model numbers the change, captures the workspace and the theme, and runs the plan in a detached task, off the main actor. Plans may overlap: an older plan isn't interrupted (a build can't be), but when it ends its result is dropped unless its number is still the newest. So `output` always belongs to the newest change. `isPlanning` is true until the newest plan ends; `settled()` returns once no theme read and no plan is running (for tests and the screenshot walk).

The planner loads a translation when it is first chosen, once, under a lock, and keeps it, or why it couldn't be loaded, for later plans (a loaded one stays in memory, the KJV's 4.6 MB included, so choosing it again replans at once). A translation never chosen is never loaded: the pickers' names come with the dependencies. A plan sets three things:

- `output`: the job's `Job.Output`; nil before the first plan and while nothing can be planned.
- `problem`: why nothing can be planned, in one sentence: a chosen translation that can't be loaded, the theme problem's sentence, or a build error (a theme without the Bible layouts, a font that isn't installed). The words are the error's own sentence, the one the command-line tool prints (`Explanation.sentence(of:themeFile:)`, [planning](planning.md#the-job)), with a capital first letter: `The font "X" of the theme file "Theme" is not installed on this Mac`. The entries stay editable, and the next change that can be planned clears it.
- `translations`: the chosen translations' `TranslationInfo`, in language order (the typed-in choice's choices). The plan also keeps the translation the list is typed in, whose book names name an ambiguous book's candidates in the review rows. `translationsNumberDifferently` is true when the two number verses differently; only then is the typed-in choice offered.

### The presets in use (TH-4)

The presets come from the `presets` store and are read afresh whenever they are needed (`PresetChoice.swift`). `languages` is 1 or 2; anything else is a precondition failure. `presetsProblem` says why the store isn't the app's own, for the theme sheet to show; nil when it is.

- `presetsOffered(languages:)` (1 or 2): the store's presets for the theme file in use (`themeFile`), the built-ins first; the built-ins belong to `Basic theme`'s file only. The same file through a link or in other letter case counts.
- `presetInUse(languages:)`: the chosen preset when it is offered, else the built-in one, and `fellBack`. Nothing chosen gives the built-in with `fellBack` false, and so does a built-in chosen by its ID, on any theme. An ID that isn't offered gives the built-in with `fellBack` true: another Mac's, a deleted preset's (an undo back to one included), one made for another theme file or for the other language count. Nothing crashes on an ID the store doesn't have.
- Every plan takes the presets in use for one language and for two into `Job.Resources`; the deck uses the one for the chosen languages.
- `problemNotice.offersMapping` is true when the newest plan failed on the mapping: its build threw a `SlotPresetError` (a layout or box of the preset in use not found, or found twice) or `SlidePlannerError.noBox` (no box for a language). So it is on a theme the built-in preset doesn't fit, or where a saved one no longer fits, and never for another problem, such as a translation that can't be loaded. `Edit Mapping…` comes with the theme sheet (E07-T08); until then no view shows it.
- Choosing another theme file keeps the chosen IDs: on a theme they weren't made for they fall back, and choosing the first file again brings them back.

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
| `presetID1`, `presetID2` | a `StoredPreset` ID as text; missing for the built-in |
| `exportFolder` | an absolute path |
| `themeFile` | an absolute path, stored only when the file could be read |
| `thumbnailWidth` | the preview's thumbnail width in points, a number; kept within 120 to 480 |

A value that is missing, of the wrong type or unknown (an older or broken store) gives the default: language 1 is the first bundled translation, no language 2, the `Job`'s default settings, the default export folder and theme file, no chosen presets (a value that isn't a UUID counts as none), and thumbnails 200 wide.

### Exporting (the Export sheet)

`ExportSheet` (`Model/ExportSheet.swift`) is the sheet's state, an `@Observable` class the model owns while it is open (`exportSheet`). It reads the model's newest plan while it is open, so a plan still running when the sheet opens is the one written once it ends: `Save` is off until then.

| Property | What it gives |
|---|---|
| `name` | the presentation's name, as typed; at opening `Bible Verses ` and the day as `yyyy-MM-dd` (`exporting.now`, this Mac's time zone). The file's presentation gets it with its spaces trimmed; the workspace's job keeps its own name, so saving is no undo step. Another name checks the folder again, so a refusal of the old file's own path goes |
| `fileName` | the file's name made from `name` in one way: the spaces around it trimmed, a `.pro` at its end (any case) dropped, each `/` and `:` as `-`, the dots and spaces at its start dropped (no hidden file: `. .x` gives `x.pro`), then `.pro`. Nil when nothing is left: `Save` is off |
| `folder`, `chooseFolder(_:)` | the remembered export folder, else the default one; `Choose…` sets it |
| `folderPath`, `shownFolder` | the folders the path control shows, outermost first: from the home folder when the folder is under it, else from `/`; the whole path with the home folder as `~`, its help |
| `summary` | `2 groups, 3 slides`; nil with nothing to export |
| `nothingToExport` | with no group to write: the problem bar's sentence when nothing can be planned (`Can't find the theme file "Theme"`), else `Nothing to export: no entry of the list gives slides`; nil otherwise |
| `needsALook` | the items of "Before you save": each entry not read or found (its text as typed and its review sentence), then each slide with an overflow (its label and the core's sentence for the issue, `SlideIssue.sentence(in:languages:)` over the group's layout and, with two translations, the plan's box languages (`Job.Resources.boxLanguages`): the box as the theme names it, its language with two, then `overflow`, capitalized as the app shows the core's sentences: `Reference overflow`, `Reference_main (language 1) overflow`). Each `Item` has a `Place` (a `ListPlace`, the place `Next Issue` goes to as well): `.entry(id)`, or `.slide(entry:index:)`, the slide's entry and its place in the entry's group, and a `help`: `Show this entry in the list`, `Show this slide in the preview` |
| `asksToLeaveOut`, `leaveOutConfirmed` | entries would be left out: `Save` is off until `Leave these entries out` is ticked (IN-6). The tick confirms the entries left out when it was set: another set of them (an undo through the window's menu while the sheet is open) unticks it. Overflowing slides don't ask |
| `folderRefusal` | the core's refusal of the folder (PL-2), capitalized: `Refused: "Sunday.pro" would be inside ~/Documents/ProPresenter, and nothing is ever written into ProPresenter's folders`; nil when it may be written |
| `versionLine`, `versionWarning` | `ProPresenterVersion.Check.sentence`, capitalized: `Writes for ProPresenter 21.2; installed: the same`, `…; warning: the installed ProPresenter is 22.1` or `…; no ProPresenter is installed on this Mac` (PL-3), checked when the sheet opens; `versionWarning` when the installed one differs |
| `saveHold`, `saveHelp` | the one thing that holds `Save`, in this order: `The slides are still being planned` (a plan or the theme read running), `Nothing to export`, `Type a name for the file`, `Choose a folder outside ProPresenter's folders`, `Tick "Leave these entries out" to save without them`; nil when nothing does. `saveHelp` is it, else `Save the file (↩)` |
| `canSave` | nothing holds it (`saveHold` is nil), no question is open, nothing is saved yet |
| `announcement`, `announcementCount` | what VoiceOver says next: a refusal when a folder is chosen or the save finds one, every failure (the same one again too), and `Saved "Sunday.pro"`; the count grows with each, and the view announces on its change |
| `pendingReplace`, `replaceQuestion` | a file of that name is there: the window asks `Replace "Sunday.pro"?` before writing; `confirmReplace()` or `cancelReplace()` answers |
| `failure` | why the last save failed, in one sentence (below); nil otherwise |
| `saved`, `showInFinder()` | the file written; Finder shows it selected (`exporting.showInFinder`) |

**The refusal (PL-2)** is `OutputLocation.check(_:home:)` with `exporting.home`, the one the command-line tool asks ([cli](cli.md#safety-pl-2)); the app has no path rule of its own. It is asked when the sheet opens and whenever a folder is chosen, before anything is created (the default folder included), and again on the file's whole path when saving: a folder that became a link into ProPresenter's folders since is refused then, and nothing is written. A folder reached through a link, `..`, other letter case or `/System/Volumes/Data` is refused like the folder itself.

**Saving** (`save()`), in this order, stopping at the first that fails: the check again; a file of that name asks first (`pendingReplace`; cancelling leaves the old file as it was); the bytes from `exporting.presentationData`, `ProPresentationFile.data` over the theme read, which returns only bytes the validator passes ([format](format.md#writing-a-presentation-propresentationfile)); the folder created with its parents; the bytes written atomically (a temporary file moved into place, so a replaced file is a new file and a failed write leaves none). Then `saved` is set and the folder remembered (`setExportFolder`). On a failure the sheet stays open with `failure`, and no file is left:

- the format module's sentence, capitalized; for a file the validator refused, its issues and then the line `This is a defect in the app, so nothing was written`;
- the disk's refusal: `Can't write "Sunday.pro": ` and the system's reason, in straight quotes and without its full stop. A folder the save created for the file stays (only the file is never left).

**Going to an item** (`goTo`) closes the sheet and goes to the item's place (`reveal(_:)`, the one way `Next Issue` goes too): an entry is selected; a slide is selected with its entry and scrolled to (`preview.reveal`).

### What the views read

Besides `screen`, `pasteText`, `workspace`, `output`, `isPlanning`, `problem`, `themeProblem`, `selection` and `inspectorIsOpen`, each with a test:

| Property | What it gives |
|---|---|
| `translationChoices` | every translation that can be chosen for language 1 and 2, by ID and name (`TranslationChoice`), from the start: the dependencies' `translations`, none loaded. A chosen one that can't be loaded stays chosen, and `problem` says why |
| `reviewRows` | per entry, a `ReviewRow` ([below](#the-review-list)) |
| `reviewEmptyText` | `The list is empty. Add a reference below.` when there are no entries |
| `attentionCount`, `attentionText` | the entries the newest plan couldn't read or find; `1 needs attention`, `2 need attention`, nil at 0 |
| `preview` | the Preview pane's state, a `PreviewModel` ([below](#the-preview)) |
| `previewEmptyText` | `themeReadingText` while the theme is read; `No slides until the theme file can be read.` with a theme problem; `No slides until the problem above is solved.` with another problem; `Nothing planned yet.`, `No slides yet: the list is empty.` or `None of the entries gives slides. Fix or remove the marked ones.`; nil when there are slides |
| `problemNotice` | the bar for `problem`: its sentence, `Looked for <file>` and whether `Choose Theme File…` is offered (both only when the theme file is the problem), and `offersMapping` ([above](#the-presets-in-use-th-4)); nil without a problem |
| `presetsOffered(languages:)`, `presetInUse(languages:)`, `presetsProblem` | the presets for the theme file in use, the one the list uses with whether it fell back, and why the store isn't the app's own ([above](#the-presets-in-use-th-4)) |
| `pendingNewList` | the window asks before a new list clears the entries |
| `inspectorMenuTitle` | `Show Inspector` or `Hide Inspector` |
| `canReadList` | on Paste, with text that isn't blank, once the theme has been read |
| `canOpenList` | on Paste: `Open List…` is on, and `dropFile` takes a file |
| `pasteNotice` | why the file dropped on Paste wasn't taken, in one sentence; cleared by the next edit of `pasteText` or the next drop |
| `refusalCount` | how many dropped or opened files were refused; the view announces `pasteNotice` each time it grows, so a second refusal with the same sentence is heard too |
| `isReadingTheme`, `themeReadingText` | the theme is being read; `Reading the theme file "Theme"…`, nil once read |
| `canOpenExport`, `exportSheet` | `Export…` is on (the workspace, no sheet open); the Export sheet while it is open (above) |

### The Review list

The Review pane's state and actions (IN-6), in `Model/ReviewRow.swift` and `Model/ReviewList.swift`, with view-free tests (`ReviewListTests`).

**A row** (`ReviewRow`, one per entry, in list order):

| Field | What it holds |
|---|---|
| `id`, `text` | the entry's ID and its text as typed |
| `status` | `notPlanned` (nothing is planned: none yet, or nothing can be), `read` (it gives slides), `needsAttention` (not read or not found) |
| `title` | the reference as read, in language 1's book name: its group's name (`Иоанна 3:16-17`); the typed text while it gives no slides |
| `typedText` | the typed text, when its numbers (the runs of digits) aren't the title's: `Ин 3:16-16` read as `Иоанна 3:16`, a list typed in language 2's numbering; nil otherwise. A shortened book name is the same reference: `Ин` under `Иоанна` isn't shown |
| `result`, `slideCount`, `message` | the result in words: `2 slides` (`slideCount`, for a read row), or the outcome's or error's own sentence, capitalized (`message`, for a row that needs attention): `No book called "Нечто"`, `"Jo" could be JOS, JOB, JOL, JON or Иоанна` (by the typed-in translation's book names), `No verse 40 in Иоанна 3: the chapter ends at verse 20` (`PassageError.sentence(chapterEndsFrom:)`, [bible](bible.md)); nil while nothing is planned |
| `color` | its group's color in the deck; nil while it gives no slides |
| `candidates` | an ambiguous book's candidates (`Candidate`): `number` from 1 (its digit; `keySymbol` the SF Symbol `1.square`, nil from 10 on, which no digit chooses), `name` (the typed-in translation's name for the book, its code where it lacks it), `text` (the entry's text with the typed name replaced by `name`: `1. Ин 3:16` → `Иоанна 3:16`), `label` (`Read it as Иоанна`, VoiceOver's name), `hint` (`Press 1`), `help` (`Read it as Иоанна (1)`) |
| `isEditing` | its text is being edited in place |

The entry's slide marks are the preview's (`preview.markCounts(for:)`).

**Focus.** `reviewFocus` says which part of the pane has the keys: `list`, `addField`, `editing` (the row's field), or nil (neither: the preview, the inspector). The pane reports each part taking or losing the window's focus with `reviewFocusChanged(_:isFocused:)`: the part that takes it has the keys; a loss counts only for the part that has them (another may have taken them first). Leaving the row's field reads the edit and claims no focus, so whatever took it (a slide, the inspector) keeps it. `reviewAppeared()` gives the focus to the list, or to the add field when there is no entry. The status mark's VoiceOver name is the status's `spokenLabel` (`Was read`, `Needs attention`).

**Announcements.** Each change of the list made in the pane sets `reviewAnnouncement` and adds one to `reviewAnnouncementCount`, so the same words are said again: `Added Притчи 9:1`, `Added 2 entries`, `Changed to Иоанна 3:16` (a candidate chosen, an edit read; an edit that changes nothing says nothing), `Removed Ин 3:16`.

**Keys** (`handleListKey(_:)`, a `ListKey` made from the character typed): they act only while `reviewFocus` is `list`, and then every plain key is the list's, so the list never selects a row by typing. A digit (`digit(n)`) chooses the selected row's candidate `n` and does nothing on a row without one; ⌫ (`delete`, from the list's delete command, not from a typed character) is `removeSelection()`; ↩ (`return`) is `beginEditing` on the selected row; any other letter, digit, punctuation or space (`other`) does nothing. It returns false elsewhere, so in a field the key types. The arrows, Tab and Esc make no `ListKey`: the list moves its selection itself (and scrolls to it), and the preview follows it.

**Actions.** Each change of the list is one undo step; the focus, the selection and the fields' texts are not undone.

| Action | What it does |
|---|---|
| `chooseCandidate(_:for:)` | the entry's text becomes the candidate's `text` (`fix`); nothing for a number that is no candidate. An edit of that entry in progress ends unread first: its old text would be read back over the choice |
| `beginEditing(_:)` | `editingEntry` is the entry, `editText` its text, the row selected, `reviewFocus` `editing`; another entry being edited is committed first |
| `commitEditing()` | ↩ in the row's field, or the field left: the text is read. The entry keeps its ID, color and breaks (breaks the new reference lacks are ignored by the planner, kept in the entry, and in play again after undo). Several references in the text: the first is the entry's, the others are added after it, in the same step. Blank text leaves the entry as it was |
| `cancelEditing()` | Esc: the entry keeps its text |
| `focusAddField()` | ⌘L: `reviewFocus` `addField` (in the workspace: `canAddReference`) |
| `commitAdd()` | ↩ in the add field: the entries of `addText` (several lines, or several on a line) after the selected entry, or at the end; the last one added selected, `addText` emptied, the focus kept in the field. Blank text adds nothing |
| `cancelAdd()` | Esc in the add field: `addText` emptied; in an empty field, the list takes the focus back |
| `removeSelection()` | the selected entry goes and the next is selected, the previous at the end; with none left, the add field takes the focus. `canRemoveSelection` while an entry is selected |
| `undo()`, `redo()` (the selection) | when the selected entry is gone after the step (an addition undone), the nearest entry before it that is still there is selected (`reselect`) |
| `nextIssue()` | ⌘': the next stop after the selected entry and its selected slide, in list order, round to the first after the last, gone to with `reveal(_:)` (a `ListPlace`, as the Export sheet's items): an entry that needs attention is selected and the list takes the keys, so a digit chooses at once; a slide with a mark is selected with its entry, the preview scrolls to it and takes the keys (`preview.requestFocus()`, its `focusRequestCount`). An edit in progress is read first. Nothing without a stop (`canGoToNextIssue`; `hasIssues` says whether there is any) |

Nothing changes the list behind the open Export sheet, which reads it: while `exportSheet` is set, `canAddReference`, `canRemoveSelection` and `canGoToNextIssue` are false (as `canStartNewList`), and `focusAddField`, `removeSelection`, `nextIssue` and `handleListKey` do nothing.

## The window

The look and the words of every screen follow [DESIGN.md](../../DESIGN.md): its tokens, components and rules, and its checklist for adding a screen.

One `Window` scene titled `Bible Slides` (the name the Window menu shows; the toolbar doesn't: `.unified(showsTitle: false)`): ⌘N never opens a second one, and closing it quits the app. Its default size is 1280 × 800 and its smallest 1000 × 700 (the content's smallest height is 648, the window less its 52 pt toolbar). The pane in view follows `screen`: Paste, or the workspace.

**Toolbar.** At the leading edge `New List` and `Add` (`.navigation`; `Add` puts the caret in the add field, on in the workspace); in the middle on one baseline (`.principal`) the warning mark (hidden from VoiceOver) and the attention count in the primary color while `attentionCount` is above 0, and `Next Issue` (`nextIssue()`) while there is any issue (`hasIssues`: slides with marks alone too), off while `canGoToNextIssue` is false; at the trailing edge `Inspector` and `Export…` (`.automatic`, after a `Spacer` item, which becomes the toolbar's flexible space: without it they follow the middle items). The toolbar is attached over the inspector too, so the trailing items stay at the window's edge with the inspector open. Each button shows its name and its icon (`.labelStyle(.titleAndIcon)` on each button, so the style doesn't reach the panes). `New List` asks first when the workspace has entries (`requestNewList`): a standard confirmation dialog, `Start a new list?`, `The current list will be cleared.`, `New List` / `Cancel`.

**One warning mark.** `WarningMark` is the system's `exclamationmark.triangle.fill` as a palette: the triangle in the system orange, its `!` in white (against the window's background 2.1:1 in light mode and 6.6:1 in dark; the multicolor yellow was 1.4:1 in light mode, and a hierarchical orange's pale fill 1.2:1), 18 pt wide, with an accessibility label: in the problem bar, the review rows and the toolbar's count. Every row's mark takes the same 18 pt, so read and attention rows start their text at the same x.

**Menus.** Every action, with its shortcut. The items whose ticket isn't built are there with their shortcut, and off.

| Menu | Item | Shortcut | Until then |
|---|---|---|---|
| File | `New List` (replaces the system's New) | ⌘N | |
| File | `Open List…`: the standard open panel for one file of any kind, as a sheet on the window; the file goes to `dropFile`, as a dropped one does, which says why when it can't be taken | ⌘O | on while `canOpenList` (Paste) |
| File | `Export…` (replaces the Save items): opens the Export sheet | ⌘E | on while `canOpenExport` (the workspace) |
| Edit | `Undo`, `Redo`: the system's items | ⌘Z, ⇧⌘Z | |
| Edit | `Delete`: the system's item; the Review list's delete command (`.onDeleteCommand`) removes the selected entry, with ⌫ too, only while the list has the focus. The app adds no item of its own | ⌫ (the list's) | on while the list has the focus |
| List | `Read the List` (the Paste screen's button has ⌘↩ too, see below) | ⌘↩ | |
| List | `Add Reference`: the caret to the add field (`focusAddField`) | ⌘L | on in the workspace while the Export sheet isn't open (`canAddReference`) |
| List | `Next Issue` (`nextIssue`) | ⌘' | on while `canGoToNextIssue` (not while the sheet is open) |
| View | `Show Inspector` / `Hide Inspector` | ⌥⌘I | |
| View | `Larger Slides`, `Smaller Slides`: the thumbnails' size, as the slider sets it; ⌘= works as ⌘+ (an invisible button in the pane carries it: a menu item holds one shortcut) | ⌘+, ⌘− | on while the grid shows slides, within the size's bounds |
| View | `Show Slide Large` / `Show All Slides` (`largeSlideMenuTitle`) | ⌘Y | on while there are slides |

The toolbar's `Add`, `Next Issue` and `Export…` are on and off with the menu's items.

**Paste** (`PasteView`). Top to bottom: the problem bar when there is one (from `problemNotice`, inset with rounded corners: the sentence, `Looked for <file>` and `Choose Theme File…`, an open panel whose file goes to `chooseThemeFile`); `Paste the list of references`; the text area, which takes the space; `pasteNotice` with the warning mark, when a dropped file wasn't taken; and one row: the list's settings (`Language 1`, `Language 2`, `List numbered as` while `translationsNumberDifferently`, `Verses per slide`) and, at the trailing edge, `⌘↩` in the secondary color, tertiary while `canReadList` is false (hidden from VoiceOver; the button's help says it) and `Read the List` (prominent, the regular control size like the row, off while `canReadList` is false), with a small spinner and `themeReadingText` before them while the theme is read. The button carries ⌘↩ itself as well as the List menu's item: the window takes the key before the menu, and the text view doesn't, so ⌘↩ reads the list with the caret in the text area (checked once by hand-built key events in a walk: the window took it and the workspace opened). The problem bar's `Looked for <file>` is in the primary color (the secondary was too faint on the yellow tint), can be selected, and has the whole path as its help, for when the line shortens it. `pasteNotice` is announced to VoiceOver on every refusal (`refusalCount`), the same sentence again included. The settings row starts at the text area's leading edge and the button ends at its trailing edge; in a narrow window, or beside the inspector, the settings wrap into more rows (`FlowLayout`) and the button stays on the last one's baseline. (`ViewThatFits` was tried there: with the inspector open on a 1000-pt window it sent the window's layout round in a loop until AppKit stopped the app.)

- *The text area* (`PasteTextArea`) is the system's plain text view in its scroll view, in the body text style (`NSFont.preferredFont(forTextStyle: .body)`), nothing corrected or replaced as you type, with the caret in it when the screen appears (taken a run-loop turn after it comes into the window, once SwiftUI has set the window's first responder). Tab and Shift-Tab move to the next and previous control instead of typing a tab: a list never needs one. They go through the window's key view loop, and when it doesn't move on from the area, to the area's own next or previous valid key view. With the system's Keyboard navigation off, Tab moves only between text fields, so from the area it reaches no pop-up or button; with it on, Tab goes to `Language 1` and Shift-Tab back to a button (checked once with hand-built key events in a walk on a Mac with it on: the loop moved on by itself, and no tab was typed). Its placeholder, `PasteTextArea.example` (`Ин 3:16; Притчи 9:1-6`), shows only while the text is empty, in line with the text, and is hidden from VoiceOver; the area is named `List of references`, with the hint `For example: ` and the same example. Its typing is undone by the window's undo manager; a text set by the model (a dropped file, `New List` on Paste) replaces the whole text as one undoable change.
- *A dropped file.* The whole screen takes a file dropped on it. The system's text view would type a dropped file's path, so the text area hands a dragged file to `dropFile` itself (`FileDropTextView`); text dragged in is typed as usual. While a file is over the screen, the text area's border is the system's focus ring color, 3 pt wide.

**Workspace.** A split view: Review on the left (300 to 560 pt wide; it opens at 300, since `HSplitView` ignores an ideal width), Preview on the right (at least 340, so the workspace fits beside the inspector at the window's smallest width).

- *Review* is the Review list ([below](#the-review-pane)).
- *Preview* shows the slides ([below](#the-preview)). While `problem` is set a bar across its top, edge to edge with a divider under it and its content 20 pt in (in line with the group headers), shows `problemNotice`.
- Each pane shows its empty text when it has one.

**Export sheet** (`ExportSheetView`, `SavedFileView`), a `.sheet` on the window, 560 pt wide. Before saving: the heading `Export the presentation` (a header for VoiceOver); a form in columns (`.formStyle(.columns)`): `Name` (a text field); `Folder`: the system's path control of `folderPath` (not editable, never takes the focus; each folder with its icon, the generic folder's for one that doesn't exist yet; `shownFolder` as its help) and `Choose…`, the standard open panel for one folder, as a sheet on the sheet, starting in the folder in use. The panel can't make a folder: its `New Folder` would make one anywhere, inside ProPresenter's folders too, before the sheet's check (PL-2); a folder is made in Finder, or by saving into one that doesn't exist yet, after the check. Then the refusal under it with the warning mark; `Contents` (`summary`, or `nothingToExport` with the warning mark); `Before you save` while there are items: each the warning mark, the entry's text or the slide's label as a link button that calls `goTo` (with the item's `help`), and its sentence under it in the secondary color, in a scroll area of about five items (230 pt at most; more scroll), then the tick `Leave these entries out`, outside the scroll area, while `asksToLeaveOut`; and `ProPresenter` (the version line in the secondary color, or in the primary one after the warning mark when it warns). Every mark is 8 pt from its text. Then `failure` with the warning mark, selectable; and one row: `saveHold` in the secondary color at the leading edge, `Cancel` (⎋) and `Save` (↩, off while `canSave` is false, `saveHelp` as its help) at the trailing one. A refusal, a failure and nothing to export are each one sentence in the sheet, never an alert, each one VoiceOver stop (the mark's label and the sentence); `announcementCount` posts `announcement`. Replacing asks in a confirmation dialog on the sheet: `replaceQuestion`, `The file already in this folder will be replaced.`, `Replace` / `Cancel`. After saving, the same sheet shows `Saved` (a header), the file's 64 pt icon and name and `Drag the file into ProPresenter's library or a playlist.` (callout, primary); the icon and name drag into another app as that file (`onDrag` with `NSItemProvider(contentsOf:)`; nothing once the file is gone); `Show in Finder` at the leading edge and `Done` (↩) at the trailing one; ⎋ closes it too, through a hidden button that takes no focus.

**Inspector** (⌥⌘I, 360 to 420 pt wide, opening at 360): a form with `Translations` (`Language 1`, `Language 2`, and `List numbered as` while the two number verses differently) and `Slides` (`Verses per slide`: `As Many as Fit`, `One`; `Reference`: `This Slide's Verses`, `Whole Passage`, `Last Slide Only`, `None`; `Verse numbers`; `Reference follows the text`). At 360 its longest row, `List numbered as` with `Синодальный перевод`, fits whole; so the window's content is at least 640 wide (1000 less 360), and at the smallest window the inspector is 360 on Paste and in the workspace alike. Each change is a model action, so it replans and, in the workspace, can be undone.

**One set of settings controls.** `ListSettingsControls(rows:)` is every control over the list's settings, with its labels and choices. The labels are in sentence case (`Verses per slide`, `List numbered as`, `Verse numbers`); the choices, like buttons and menu items, in title case (`As Many as Fit`, `This Slide's Verses`): `.translations` (the two languages, from `translationChoices`, language 2 with `None` first; the typed-in choice, from `translations`, only while `translationsNumberDifferently`), `.mode`, and `.slideText` (the reference, verse numbers, reference follows the text). It gives its controls without a container: Paste lays `[.translations, .mode]` out in its row, the inspector `.translations` and `[.mode, .slideText]` in its form. So a change in either place shows in the other: both read the same model. The language pickers have all their choices from the first instant, so each pop-up has its width (its longest name) from the start.

## The Review pane

`ReviewPane` shows the Review list ([the model's part](#the-review-list)): a `List` of `reviewRows` named `List of references`, selectable, bound to `selection`, and under it, after a divider, the add field. When the workspace appears the list takes the focus, or the add field when there is no entry (`reviewAppeared`); with no entry the list's place shows `reviewEmptyText`.

**A row** (`ReviewRowView`): the status mark in an 18 pt column (a check for a read entry, its VoiceOver name `Was read`; the warning mark for one that needs attention; a blank while nothing is planned), the title and after it the entry's marks (`preview.markCounts(for:)`: each kind's icon at the small image scale, so the row's line keeps its height, and its number only above 1, `rowNumber`: a bare `1` would read as part of the reference); at the trailing edge the slide count and a 10 pt dot of the group's color. Under the title, in the callout style: the typed text when it wasn't read as typed, in the secondary color, and why the entry needs attention, in the primary color (it is what to act on). An ambiguous book's candidates follow as small bordered buttons, each its key as the SF Symbol `N.square` (`keySymbol`; none from the tenth on) and the book's name (`[1] Иоанна`), wrapping in a narrow pane; a click chooses one. VoiceOver names it `Read it as Иоанна` with the hint `Press 1` (the symbol is hidden from it); its tooltip is `Read it as Иоанна (1)`. A row reads as one element for VoiceOver, unless it has buttons or a field to reach. Each change made in the pane is announced (`reviewAnnouncement`, posted each time `reviewAnnouncementCount` grows).

**Editing in place.** While an entry is edited its title is an `EntryTextField` (`Reference` for VoiceOver) with the caret after the text: ↩ reads it (`commitEditing`), Esc gives the text back (`cancelEditing`), and leaving the field reads it too. The field takes the title's place with negative padding (3 above and below, 4 at the leading edge), so the row keeps its height.

**The add field** (`EntryTextField`, placeholder `Add a reference…`, `Add a reference` for VoiceOver, tooltip `Add references after the selected entry (⌘L)`): ↩ adds its references after the selected entry (`commitAdd`) and keeps the caret; Esc empties it, and in an empty field gives the list the focus (`cancelAdd`). ⌘L (`Add Reference`, the toolbar's `Add`) puts the caret in it.

**`EntryTextField`** is the system's text field (an `NSTextField` in a representable): ↩ and Esc are handed to the model, and pasted lines keep their line breaks (not single-line mode, which turns them into spaces: checked once with a pasteboard read into a field), so a pasted list adds an entry per line; spelling correction and substitutions are off, the body text style, the caret after the text when it takes it. It takes the caret whenever the model's focus turns to it, and tells the model when it took the caret (a click, Tab) and when it lost it. Its typing is undone by the window's undo manager. The builder (E06-T04) writes into the same fields.

**Keys.** The list's `onKeyPress` makes a `ListKey` of each plain key (none with ⌘, ⌃ or ⌥) and hands it to `handleListKey`, which acts only while the list has the focus; ⌫ is the list's delete command (`.onDeleteCommand`, also the system's Edit ▸ Delete), handed over as `delete`; the arrows are the list's own, so ↑ and ↓ move the selection and the preview follows it. When the model moves the selection (`Next Issue`, a removal), the list scrolls to it. The pane keeps the model's `reviewFocus` and the window's focus in step: the list and each field report taking or losing the focus (`reviewFocusChanged`), the model's turning it to the list gives the list the focus, and the preview takes it when its `focusRequestCount` grows (`Next Issue` went to a slide). Checked once with hand-built key events in a walk (not kept): `a` and `3` on the ambiguous row changed nothing and selected no other row, `1` chose its first candidate; ↩ opened the field with the caret after the text, `5` and ⌫ typed into it and removed no entry, Esc gave the text back and the list the focus; ⌫ on the list removed the selected entry; ⌘L's action put the caret in the add field, where typing and ⌫ edited the text and ↩ added the entry and kept the caret; `Add Reference` while a row was edited read the edit first. Checked again after the reviews, the same way: ⌫ on the list removed the selected entry through the delete command (the Edit menu holds the system's `Delete`), ⌫ in a row's field typed; the preview taking the focus while a row was edited read the edit and left the focus with the preview; from the add field, `Next Issue` to a slide gave the preview the focus, and to an entry gave the list the focus.

## The preview

The Preview pane shows every slide as ProPresenter will show it (PRV-1) and marks the ones worth a look (PRV-2). Its state is `PreviewModel` (`AppModel.preview`), with view-free tests; the views read it and call its actions.

**What a slide is drawn from.** The deck and the theme alone: `SlideRenderer.picture(of:layout:size:scale:)` draws each box the slide has text for, in its frame (the deck's moved frame when the planner moved a reference box, OUT-18, else the layout's), on black. Its text is laid out once, at full size, by the core's `TextKitMeasurer.layout` (the very layout `measure` reads its fit from, [planning](planning.md#the-layout-of-a-boxs-text)) and drawn through a scaling transform, verse numbers raised. The preview never lays text out itself, so the lines break where the fit check says they break, at any size. The renderer is pure and runs off the main actor; its pictures are kept in an `NSCache` keyed by all they depend on: the slide, the layout, the size in pixels and the scale.

**Marks** (`SlideMarks`, from the slide's issues). One per issue, each naming its box by its slot (`Language 2 verse box: no counterpart`, `Verse box: overflow, 2 lines hidden`; one language: `Verse box`; a box without a slot: its name in the layout). Only an overflow is drawn on the picture: a red outline just around the box (kept on the slide when the box reaches its edge) and the lines that won't show drawn dimmed, never cut off. Their count is the renderer's own: the lines of the core's layout that don't lie whole between the box's margins, worked out only for a box that overflows. The other marks never cover the slide:

- under each thumbnail, at the trailing end of its label line, each kind's icon once (`MarkCounts.kinds` order: overflow, tight, split, no counterpart), a part with its place (`2/3`);
- under the large slide, each mark in words;
- in a marked group's header, a second line: each kind's icon and its count in words (`1 slide overflows`, `2 slides are a tight fit`, `3 slides hold a part of a verse`, `1 slide has a verse without a counterpart`), counted by slides;
- on the entry's Review row, an icon and a number per kind.

**The grid.** The groups in list order in one lazy scrolling column, each header pinned while its slides scroll under it; the slides flow in rows (`LazyVGrid`, columns exactly `thumbnailWidth` wide: the gaps take what is left of a row). A header: the color well, the group's name (one line, truncated in the middle), `4 slides`, and the marks' line when there are marks. A thumbnail: the picture at the slide's proportions with a 1 pt separator edge, the label (truncated in the middle) and the marks under it, and a bar of the group's color under those. The selected slide has a ring, in the accent color while the pane has the focus, gray otherwise. A picture is asked for when its thumbnail comes into view (`task(id:)`), drawn off the main actor, and shown when ready; until then the thumbnail is the black slide shape. A request replaced meanwhile (a new size, the thumbnail gone) is cancelled: its picture, if drawn, is never shown, and one not yet started isn't drawn.

**Sizes.** `thumbnailWidth`: 120 to 480 points, 200 at first, remembered (`thumbnailWidth` preference); the slider under the slides sets it, and the View menu's `Larger Slides` / `Smaller Slides` change it by 40. A thumbnail is never wider than the pane less its 20 pt edges (`thumbnailWidth(inPane:)`).

**Selection and keys.** A click on a slide selects it and its entry (`select`); selecting an entry in the list selects its first slide and scrolls to its group (`scrollTarget`: a group to the top, a slide by way of its group, then only as far as it takes); a plan that brings the slides of an entry selected before it had any does the same. The pane's keys act only while it has the focus (a click on a slide gives it; taking it selects the first slide when none is): Space shows the selected slide large or the grid again (`toggleLargeSlide`), ← and → move from slide to slide across groups (`selectNextSlide`, `selectPreviousSlide`), Esc goes back to the grid. A double click, or VoiceOver's `Show Large`, shows a slide large (`showLarge`).

**The large slide.** In place of the grid, as large as the pane allows at the slide's proportions; under it its label, `Slide 2 of 3`, and each mark in words. ← and → move on; Space, Esc, a double click, `Show All Slides` (under it) or the View menu go back, and the grid scrolls to the slide.

**The color well.** A menu showing the group's color: the palette's eight by name (`Blue`, `Orange`, `Green`, `Purple`, `Red`, `Teal`, `Yellow`, `Pink`), `Automatic` (the palette's color for the group's place: `setColor(nil)`), then `Other…`, the system's color panel (the color applies when a pick ends, so one pick is one undo step). A check mark is on the group's own choice (`colorName`: a palette name, `Automatic` or `Custom`, also VoiceOver's value; the well is named `Group color`). Each choice is an undo step, stays with its entry through fixes and replans, and is the color written to the file.

**The model** (`PreviewModel`): `groups` (per entry: its name, color, `colorName`, `slideCount`, `markCounts`, and its slides, each with its number in the deck, label, marks and what its picture is drawn from); `slide(_:)`, `group(_:)`, `position(of:)` (`Slide 2 of 3`), `markCounts(for:)`; `thumbnailWidth`, `setThumbnailWidth`, `enlargeThumbnails`, `shrinkThumbnails`, `canEnlargeThumbnails`, `canShrinkThumbnails`, `thumbnailWidth(inPane:)`; `selectedSlide`, `select`, `selectNextSlide`, `selectPreviousSlide`, `focused`; `largeSlide`, `toggleLargeSlide`, `showLarge`, `closeLargeSlide`, `canToggleLargeSlide`, `largeSlideMenuTitle`; `scrollTarget`, `scrolled`; `picture(of:width:scale:)`. `AppModel` hands it every plan (with each box's slot and the entries' own colors) and every change of the entry selection; selecting a slide selects its entry back. Building its state for a deck is linear and draws nothing.

**Measured** (debug build, 300 distinct two-language slides): building the state 2.4 ms on the main actor; one thumbnail's layout and drawing 0.9 ms off it (all 300: 260 ms, but only those in view are drawn); 24 visible thumbnails redrawn after a size step 23 ms; a large slide about 3 ms. So no layout is cached across sizes.

## Pictures of the screens (`--screenshots`)

```
BibleSlides --screenshots <folder> [--theme <file>]
```

Started this way, the app walks through its states and writes a picture of the window in each into the folder, then quits with 0 (or 1, printing `error: the screenshots stopped: <why>`). `--theme` without `--screenshots` prints the usage and exits with 2; arguments that aren't the app's (LaunchServices and Xcode add some) are ignored.

In this mode the app is not a foreground app (no Dock icon, no menu bar, it never takes the keyboard), and its window's state isn't saved. The model has the app's own dependencies, except that the settings are kept in memory only, the cache folder is a temporary folder, removed at the end, and the presets store is in another temporary folder (never written: the walk saves no preset); the theme is the given file, else the default one, read through its copy. The app writes nothing outside the folder and that cache.

| Picture | State | Regions |
|---|---|---|
| `01-paste-empty` | Paste, empty | `toolbar`, `paste`, `paste.text`, `paste.settings`, `paste.read` |
| `02-paste-text` | Paste with the sample list (`Ин 3:16-17`, `Пс 22:1-6`, `Нечто 1:1`, `1. Ин 3:16`: a passage, a psalm, a book that doesn't exist, an ambiguous book) | the same |
| `02b-paste-two-languages` | the same with the KJV as language 2: it numbers verses differently from the Synodal, so `List numbered as` shows | the same |
| `02c-paste-inspector` | the same with the inspector open | the same and `inspector` |
| `02c-paste-inspector-smallest` | the same at the smallest window, 1000 × 700: the guard against the settings row's old layout loop, and the check that the inspector's names fit | the same |
| `07-paste-file-refused`, `-dark` | language 2 back to none (on Paste that is no undo step), the inspector closed, and an RTF file (written in the walk's temporary folder) dropped: the text stays, `The file "Notes.rtf" isn't plain text: paste the list instead` under it | those of `01-paste-empty` and `paste.notice` |
| `03-workspace` | the list read, its first entry selected | `toolbar`, `review`, `preview`, each row `review.row.<n>` (from 1); the preview's `preview.grid`, `preview.footer`, and per group (from 1) `preview.header.<n>` and `preview.group.<n>` (its slides), per slide (numbered across the deck) `preview.slide.<n>`: the picture alone |
| `03-workspace-dark` | the same, in dark mode | the same |
| `04-workspace-inspector` | the inspector open | the same and `inspector` |
| `05-nothing-planned`, `-dark` | a theme file that doesn't exist chosen: the problem bar | `toolbar`, `review`, `preview`, `problem`, `review.row.<n>` |
| `06-paste-no-theme`, `-dark` | `New List` with that theme: the problem on Paste | those of `01-paste-empty` and `problem` |
| `08-preview-one-language`, `-dark` | the theme back, the sample list read again, the psalm's second slide selected | those of `03-workspace` |
| `09-preview-two-languages`, `-dark` | a new list with the KJV as language 2: `Пс 50:1-3` (a slide with a verse without a counterpart) and `Нав 21:42` (the Synodal's longest verse, cut into 3 parts), its second part selected | `toolbar`, `review`, `preview`, two rows, two groups, `preview.slide.1` to `.4` |
| `09-preview-two-languages-inspector-smallest` | the same beside the inspector at 1000 × 700: one thumbnail a row | the first group's and `inspector` |
| `10-preview-marks`, `-dark` | the sample list with the psalm's verses joined by force (`setOverrides`): one slide that overflows. No sample gives a tight fit cheaply, so no picture shows one | those of `03-workspace` |
| `11-preview-large`, `-dark` | the cut verse's second part shown large | `toolbar`, `review`, `preview`, two rows, `preview.large`, `preview.footer` |
| `12-export`, `-dark` | after `04`, the inspector closed, the two entries that need attention removed: the Export sheet over the workspace, its folder `Exports` in the walk's temporary folder, nothing holding `Save`. The sheet is closed and the two entries undone back | `review`, `preview`, `review.row.1`, `review.row.2`, the preview's grid, footer, headers, groups and first slides, and `export`, `export.name`, `export.folder`, `export.summary`, `export.version`, `export.buttons` (not `toolbar`: with the sheet open and no count every item in it is off and faint within the check's tolerance, so it passed only when the window happened to be key) |
| `12b-export-items` | the psalm's verses joined by force (`setOverrides`, as in `10-preview-marks`), and the sheet again: the two entries left out and the psalm's overflowing slide as items, the tick set. The join stays for the export pictures after it | those of `03-workspace`, the sheet's and `export.look`, `export.item.1` to `.3` |
| `12c-export-failure` | a folder that is a file chosen and `Save`: the disk's refusal under the form | the same and `export.failure` |
| `12d-export-replace` | `Exports` back, a file of that name written there first, and `Save`: the replace question over the sheet | those of `03-workspace` and `export`, `export.buttons` |
| `13-export-refused`, `-smallest` | the question cancelled, the folder `/Library/Application Support/RenewedVision/Exports` chosen: refused, with the core's sentence (only checked: nothing is written or created there) and `saveHold`; the second at 1000 × 700 | those of `12b` and `export.refusal`, `export.hold` |
| `14-export-saved`, `-dark` | `Exports` back, saved and replaced there: the file, `Show in Finder`, `Done`; the sheet is then closed | those of `03-workspace` and `export`, `export.file`, `export.buttons` |
| `12e-export-many-smallest` | sixteen more entries that can't be read added, at 1000 × 700: the items scroll, the tick and the buttons stay in view; then undone | `toolbar`, `review`, `preview`, `export`, `export.look`, `export.item.1`, `export.hold`, `export.buttons` |
| `15-review-states`, `-dark` | a new list, one language: `Ин 3:16-17` (read), `Пс 22:1-6` (read, its verses joined by force: a slide that overflows, counted on its row), `Нечто 1:1` (no such book), `1. Ин 3:16` (ambiguous, its candidates; selected), `Ин 3:40` (past the chapter's end, which the sentence names) | `toolbar`, `review`, `preview`, `review.add`, `review.row.1` to `.5` |
| `15-review-states-inspector-smallest` | the same beside the inspector at 1000 × 700 | the same and `inspector` |
| `16-review-editing`, `-dark` | the third row edited in place | the same as `15-review-states` |
| `17-review-empty`, `-dark` | every entry removed one by one (`removeSelection`): the list's empty text, the add field with the caret | `toolbar`, `review`, `preview`, `review.add` |
| `15b-review-dense` | a new list with the KJV as language 2, one verse a slide, at the pane's 300 pt: `Ин 3:16-16` (read as `Иоанна 3:16`, the typed text under it), `Пс 50:1-12` (12 slides, verses without a counterpart), `Нав 21:42` (cut into 3 parts), `Jo 3:16` (five candidates, wrapping; selected), `Ин 3:16-20` (joined by force: a slide that overflows) | those of `15-review-states` |
| `16b-review-adding` | the same, the add field holding `Притчи 9:1-6` with the caret | the same |

Before each picture the walk waits for `settled()`, brings the window to its size (1280 × 800, or 1000 × 700 for `-smallest`) until its frame view has that size, then, every 100 ms, lays the window out (and from the fourth time on draws it): at least six times, and on until the last three drawings are byte for byte the same and so are the named parts' frames (at most 30 times; then it keeps the last and says so on standard error, naming the picture). The first drawings don't count because an animation can hold still before it moves the frames: once, the inspector's picture was two equal drawings of the Paste screen at full width under the inspector. Only the picture kept is encoded; a drawing takes about 45 ms. SwiftUI applies a change on a later turn of the run loop, the inspector slides in on its own clock, a busy Mac makes both slower, and an off-screen window gives no signal that either is done: a fixed number of turns once drew the Paste screen shifted while the inspector was still settling. Each picture is `<name>.png` at scale 2 whatever screen the window is on (2560 × 1600 for the default size), and `<name>.regions.json` beside it. The walk first puts the window on the screen with the highest scale: a Mac may have a 1x and a 2x screen, and the window lands on either (this one has a 1x main screen and a 2x built-in one). The picture is drawn into the walk's own scale-2 bitmap, so its size never depends on the screen; on a 2x screen it is sharp, on a Mac with only 1x screens its controls come out soft:

```json
{ "size": [1280, 800], "scale": 2, "regions": { "toolbar": [0, 0, 1280, 52], "review": [0, 52, 300, 748], … } }
```

Frames are in points, origin at the window's top left. A view names its region with `.screenRegion("review")`: in this mode it puts an empty AppKit view behind itself, whose frame in the window is read when the picture is taken. `toolbar` is the part of the window above the content.

**How a picture is drawn.** The window's frame view draws itself with `cacheDisplay(in:to:)`, toolbar included, in the window's appearance, onto the window's background color. This needs no screen-recording permission and no window on screen. What it can't draw: the window server's materials (the toolbar's and the window's translucent backdrop come out as the flat background color), and an active window (the window is not key, so the traffic lights are gray and the toolbar looks inactive; while a sheet opens the window can become key, and its traffic lights then come out in color). A sheet is a window of its own (`window.attachedSheet`, and a question asked on it is that sheet's own `attachedSheet`): each frame view is drawn the same way, the one on top last, at scale 2, onto the window's background color where it sits on the window, and its named parts are placed on the window, so a picture with a sheet shows it over the workspace at the window's size. The sheet's own window backdrop and shadow aren't drawn.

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

`check-app.sh` is the check that the `.app` builds and launches, run by hand and by the epic's gate; `swift test` doesn't run it (a build inside a test run would wait on the build folder's lock). It makes the app, then starts it twice with `--screenshots`, and fails unless each run writes all forty-two pictures and their region files within 120 s:

1. the binary inside the bundle, which must end with 0;
2. the bundle through LaunchServices, as Finder opens it: `open -n -W "Bible Slides.app" --args --screenshots …`. An app opened this way answers for itself to macOS's privacy rules and would wait on the Documents folder's prompt, so this run gets only paths in a temporary folder: a copy of the theme and the pictures' folder, moved into the work folder afterwards.

The theme is the church's at its default path when it exists, only read (the first run reads it through the app's copy; the script checks its date and size haven't changed); without it, the pictures show the missing-theme states.

Copied to another Mac, the app is unsigned for Gatekeeper: macOS may block it once. `xattr -dr com.apple.quarantine "Bible Slides.app"`, or System Settings ▸ Privacy & Security ▸ `Open Anyway`, lets it open.

## Tests

- `ReviewListTests`: the Review list's rows (the title, the typed text, the sentences, the chapter's last verse, the candidates), choosing, editing in place (the ID, color and breaks kept), adding one or several lines after the selection, removing and the selection after it, every key with each focus, `Next Issue` over entries and slides, and the undo of each; `Next Issue` and the Export sheet's links going one way (`reveal`); nothing changing the list while the sheet is open; after the reviews: choosing a candidate of the row being edited, an edit read before the sheet, `New List` and `Next Issue`, the focus reported by each part (a blur reading the edit without taking the focus), `Next Issue` giving the keys to the list or the preview, the selection after undoing an addition, `Next Issue` for marked slides alone, each announcement, a candidate's key symbol, label and hint, each status's VoiceOver name, a row's mark numbers, Esc in an empty add field.
- `AppModelTests`, `PlanningTests`, `ThemeTests`, `ThemeLoadingTests`, `PreferencesTests`, `ScreenTextTests`, `SentenceTests`: the model without any view: the theme read off the main actor (a reader that blocks until released: the model usable meanwhile, the result arriving, a later choice winning, a refused read's sentence), the sentences the screens show, every action and its undo and redo, the newest plan winning over a slower older one (a measurer that blocks until released), each theme problem and its recovery, the preferences round trip and broken stores, the list never stored, the theme read from the copy with its folder unchanged.
- `PasteTests`, `NewListAndUndoTests`: the Paste screen's rules: the translation choices from the start and a chosen one that can't be loaded, the typed-in choice going back to language 1, blank text not read, a setting on Paste remembered but no undo step, each kind of dropped file (a document, a link, a web link), `canOpenList`; the new-list question and the window's undo manager.
- `PresetChoiceTests`, with a made-up home folder holding `Basic theme` at its place and the second fixture theme elsewhere, and a store in the harness's folder: the presets offered per theme file and language count; the built-ins in use with nothing chosen and when chosen by ID; the chosen preset planned (the deck on `Scripture`, and on `Scripture Two` with two languages); `offersMapping` on a theme the built-in doesn't fit, not on one it fits, with a missing theme, nor for a translation that can't be loaded on such a theme; another theme file falling back and the first one bringing the choice back; falling back for an ID not in the store, a preset made for another theme file or language count, an undo back to a deleted preset (and redo); the same theme file through a link; one undo step, no step for the same choice; remembered by the next model, and a broken stored ID as none; the walk's store in a temporary folder and not `live()`'s, `live()`'s folder ending in `Application Support/Bible Slides` (the path only), and a refused folder giving a temporary store and its sentence as `presetsProblem`.
- `ExportSheetTests`: the Export sheet without any view, writing only into a temporary folder, with a made-up home whose ProPresenter folders are temporary folders: opening only in the workspace; the default name (a fixed day) and the default and remembered folder; the summary; the items and their sentences, the tick, nothing to export (and the theme problem's sentence); slides that overflow; `goTo` for an entry and a slide; the file written (it validates, its groups and slide counts are the deck's, its name is the sheet's, no undo step); the folder created and remembered; `Show in Finder`; the file name made safe while the presentation keeps the typed name; replacing only after asking (cancelled: the old bytes; confirmed: a new file); each refusal (a chosen folder in each per-user folder and the system-wide one, through a link, `..` and other letter case, the `/System/Volumes/Data` alias, the default folder inside, a folder that became a link before saving), nothing created; the validator's refusal, a read-only folder (the system's reason in straight quotes) and a folder that is a file, no file left and the sheet open; the newest plan written. After the reviews: `. .x` as a file name; `Export…` and `New List` off while the sheet is open; the tick going when the entries left out change (an added entry, an undo) and staying when they don't; a refusal of the file's own path going with another name; `saveHold` for each reason in its order and `saveHelp`; the announcements (a failure twice, a refusal, the saved file); `folderPath` and `shownFolder` inside and outside the home folder; each item's `help` and the overflow's core sentence, naming the box's language with two translations; a slide's item selecting that slide in the preview.
- `ReferenceModeModelTests`: the reference modes `last` and `none` through the model: each replans (`Ин 3:16-17`, one verse a slide: the whole reference on the last slide only, or on none; the group name unchanged), is undone and redone as one step, and is remembered by the next model.
- `PreviewModelTests`, `PreviewInTheModelTests`, `SlideMarksTests`, `SlideRendererTests`, `PreviewScaleTests`: the preview without any view: groups, numbers, marks and their words and counts, color names, sizes and their bounds, the walk across groups, the large slide, selection both ways and the scroll targets, a cancelled picture request, a color through fixes, replans, undo and into the written file; each mark's box and hidden lines (lines of unequal height included); the lines drawn equal the measurer's own layout at full size and the planner's fit at thumbnail scales 0.1, 0.25 and 0.6 (verse numbers, two languages, a cut verse, a moved reference box); text inside each box and black elsewhere; the overflow's dimmed lines and its outline, kept on the slide; the cache; 300 slides built without drawing, in linear time, one slide within 50 ms.
- `LaunchOptionsTests`, `ScreenshotWalkTests`: the command line, and the walk's dependencies (settings in memory, a temporary cache).
- `ScreenshotTests`: runs the built `BibleSlides` with `--screenshots` over the fixture theme (60 s at most) and checks the exit code, that the folder holds exactly the pictures and their region files, each picture's size (1280 × 800, or 1000 × 700 for `-smallest`, at scale 2), that each named region is at least 10 × 10 points (one line of text is) and holds drawn content, not one flat color, looked at pixel by pixel; in the workspace's pictures each of the sample list's four rows and two groups is a region of its own, and so is each slide's picture, so a list or a preview that drew nothing, or a slide left black, fails. The check itself is tested on made-up pictures.
- `ResourceBundleTests` (in `SlidesCoreTests`): the core's bundle is found in an app's `Contents/Resources`.

The launch through LaunchServices is checked by `check-app.sh` only. What no test here drives: a real key typed into the Review list or its fields (checked once by hand-built events, [above](#the-review-pane)), a click on a row or a candidate, a real paste into the add field, Edit ▸ `Delete` and `Add Reference` from the menus, holding a key down on the list (the list's keys take key-down presses only), clicking a slide while a row is edited, a real drag from Finder onto the text area or the screen, a real ⌘↩ or Tab pressed while the caret is in the text area, the open panels of `Open List…` and the Export sheet's `Choose…`, dragging the saved file into another app, ⎋ on the sheets, Finder itself (`Show in Finder` is tested through its recorder), VoiceOver's announcements, the preview's keys (Space, ←, →, Esc) and ⌘=, the system color panel, and scrolling to a slide far off. Whether the preview looks as ProPresenter shows the slides is E06-T07's check. In the walk the app is never active, and there SwiftUI doesn't refresh the main menu from the model (an item's title and on/off stay as at launch); whether the active app refreshes it is looked at by hand.

## Decisions

| What | Why |
|---|---|
| Undo is the model's own stack of `Workspace` values, not `UndoManager` steps | A plain value per step makes undo trivial to test, and restoring it replans like any change |
| An older plan runs to its end and is dropped, not cancelled | A build can't be interrupted; dropping by the change's number is enough to show only the newest output |
| The app writes pictures of its own screens | A screen capture needs a permission and a visible window; pictures written by the app work in any run, so every screen is checked every time |
| Screenshot mode keeps its settings in memory and its cache in a temporary folder | A run of the walk must leave the user's preferences and cache as they were |
| The preview draws the core's layout, made at full size, scaled; it never lays text out | Laying text out again at thumbnail size could break lines elsewhere than the fit check says |
| Nothing but the overflow is drawn on a slide's picture | Badges on the slide covered its text; the overflow is the one mark that is about the picture itself |
| An overflow's hidden lines are counted from the layout, for overflowing boxes only | One count, the one the picture dims; the model lays out only those boxes, so building the preview stays cheap |
| No layout cache across thumbnail sizes | Measured: a thumbnail takes under a millisecond, and only those in view are drawn |
| The Export sheet reads the newest plan while it is open, and `Save` waits for a running plan | ⌘E right after an edit must never write the deck before the edit |
| The export folder is remembered when a file is saved there, not when it is chosen | The next export starts where the last file went, not at a folder that was only tried |
| The sheet's name goes into the file only; the job's name is untouched | Saving then is no change of the list: no undo step and no replan |
| The validator's refusal is shown, never worked around | A file ProPresenter would half-read costs most on a Sunday morning; the sentence says it is a defect in the app |
