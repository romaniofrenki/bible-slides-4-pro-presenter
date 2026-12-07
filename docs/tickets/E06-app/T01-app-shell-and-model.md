---
status: in-progress
depends_on: [E05-T03]
---

# E06-T01: The app's shell and its state model

Give the package an app that builds into a `.app` and launches, with one state model that every screen will read, and a way to get pictures of its screens without a person.

Covers: PL-1

## Acceptance

- [x] An app target builds, and a script wraps it into `Bible Slides.app` with its resources, signs it ad hoc, and the app launches from Finder and from the command line on macOS 14 or later.
- [x] The app's state model holds the job, the loaded translations and theme, the last output and the selection. Its actions (read a list, change a setting, fix, add, remove, set a color) are tested without any view, and every change gives a new output. Every change can be undone and redone, and the tests show it.
- [x] When nothing can be planned (a font that isn't installed, a theme without the Bible layouts), the model holds the reason in words and keeps the list editable.
- [x] Planning runs off the main thread; a newer change replaces an older plan still running, and the output shown is always the newest one's.
- [x] The theme is read from a copy in the app's cache folder; when it can't be found or read, the model says which file it looked for, and a chosen file is used instead.
- [x] The last translations, mode, options and export folder are remembered between launches; the list is not.
- [x] Every error and outcome explains itself in one plain sentence where it is defined: the core's in the core, the format module's in the format module. The command-line tool prints those and keeps no wording of its own; its tests still pass with the same text.
- [x] Started with a screenshots option and a folder, the app walks through the states it has and writes a picture of each window and sheet into the folder, drawn by the window itself with its toolbar, and each sheet by its own window (no screen recording), then quits. A test runs this and checks, for each picture, its size and that each named region of it (toolbar, left pane, right pane) holds drawn content and not one flat color.
- [x] The app has one window (⌘N starts a new list in it, never a second window), with its skeleton: the toolbar, the two panes, the inspector and the empty states, following the [design](../../designs/app.md#screens).
- [x] `docs/system/` describes the app's structure, the model and how to build and launch the `.app`.

## Sub-tickets

- [x] The app target, the packaging script, the launch.
- [x] The state model and its tests; the shared sentences.
- [x] The window's skeleton and the screenshots option.
- [x] The `system/` doc and the scope's `where` column.

## Notes

- **How the pictures are drawn:** the window's frame view draws itself with `cacheDisplay(in:to:)`, toolbar included, onto the window's background color in its appearance. It needs no screen recording and no window on screen. It can't draw the window server's materials (the toolbar's and the window's translucent backdrop come out flat), and the window is never key, so every picture shows an inactive window (gray traffic lights, a dimmed toolbar). No sheet exists yet; the Export sheet (E06-T06) is drawn from its own window.
- **The list pane opens at 300 pt wide,** its smallest: `HSplitView` ignores an ideal width. The divider moves it up to 560.
- **Closing the inspector widened the window by about 21 pt** while the toolbar sat in the content's section (inside `.inspector`), its items needing more width than the content had. Attached over the inspector, the toolbar no longer does it: measured at 1280 pt six times after the inspector closes, with and without the title. The walk still sets the window back to 1280 × 800 before each picture, as a guard.
- **Checked by `Scripts/check-app.sh`, not by `swift test`:** that the `.app` builds, is signed and launches through LaunchServices (`open -n -W`, as Finder opens it) as well as from its binary, and finds its resources inside the bundle. A build inside a test run would wait on the build folder's lock. An app opened by LaunchServices answers for itself to the Documents folder's privacy prompt, so the script gives that run only temporary paths (a copy of the theme); the real app asks once, the first time it reads the theme under `~/Documents`. The launch on macOS 14 and on the Mac mini is untested here (this Mac runs a later macOS).
- **Screenshot mode keeps its settings in memory** and its cache in a temporary folder removed at the end, so a run never touches the user's preferences or cache.
- **Every error's sentence lives on its type** (`sentence`, or `sentence(themeFile:)` for an `ExplainedError`, `sentence(bookNamesFrom:)` for an outcome, `sentence(file:home:)` for a refusal): a sentence that names the theme file, a book or a path takes it as an argument. The tool's printed texts are unchanged (its report and binary tests pass as they were); the unit tables that pinned `DeckPrinter.problem` and `.words` moved to the core's and the format module's sentence tests, and those two pass-throughs are gone. The tool adds only its labels and one hint of its own (`; keep the .bundle folders next to slides-cli` after the missing-resources sentence). The screens show the same sentences with a capital first letter.
- **The Documents folder's prompt.** Started from Finder, the app's first read of a theme under `~/Documents` waits on macOS's prompt; the `.app` says why it asks (`NSDocumentsFolderUsageDescription`). The read runs off the main actor, so the window shows at once: Paste stays usable, `Read the List` is off with `Reading the theme file "Theme"…` beside it, and the list is planned once the read ends. `Don't Allow` gives the theme problem `Not allowed to read the theme file "Theme". Choose it with Choose Theme File… to allow it.` (a file picked in the open panel may be read). The prompt itself is untested here: the tests stand in for it with a reader that blocks until released, and `check-app.sh` gives the LaunchServices run only temporary paths.
- **Two theme reads may overlap** (one waiting on the prompt, a later choice): the newer is kept. Each read copies into a folder of its own under `<cache>/theme/`, removed when it ends, so neither can touch the other's copy. The tests' harness waits for reads still running before it removes its folder, and keeps the settings in memory (`MemorySettings`): no test writes to `~/Library/Preferences`.
- **The toolbar's trailing items** need a `Spacer` item before them: SwiftUI gives the toolbar no flexible space of its own, and `.primaryAction` sits at the leading side on macOS. The title is hidden with `.windowToolbarStyle(.unified(showsTitle: false))`, which macOS 14 has (`.toolbar(removing: .title)` needs macOS 15).
- **Undo by focus.** The model's steps are registered with the window's `UndoManager`, and Edit ▸ Undo and Redo are the system's: a focused text field undoes its typing, otherwise the model's step. `Read the List` and `New List` clear all the manager's actions, the Paste screen's typing included, since that text view's steps make no sense on the next screen. Tested with a real `UndoManager` (no window); the focus routing itself is AppKit's, untested here.
- **The pictures wait a fixed six turns of 100 ms** after `settled()`: an off-screen window gives no signal that SwiftUI has applied a change and that the inspector's slide has ended.
- **The preview's text with a problem:** `No slides until the theme file can be read.` for a theme problem; for any other (a translation that can't be loaded, a font) `No slides until the problem above is solved.`, since the theme file isn't the cause.
- **UI review 1:** toolbar title, new-list question, undo by focus, one warning mark, edge-to-edge problem bar, list focus, wording — fixed.
- **The ProPresenter-folder check of the scripts** is in `Scripts/lib/propresenter-folders.sh`, which `make-app.sh` and `check-app.sh` source; it is a copy of the one in `make-user-folders.sh`, left alone here because another ticket changes that script. That script can source it too.
