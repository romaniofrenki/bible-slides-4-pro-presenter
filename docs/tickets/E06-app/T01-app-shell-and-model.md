---
status: in-progress
depends_on: [E05-T03]
---

# E06-T01: The app's shell and its state model

Give the package an app that builds into a `.app` and launches, with one state model that every screen will read, and a way to get pictures of its screens without a person.

Covers: PL-1

## Acceptance

- [ ] An app target builds, and a script wraps it into `Bible Slides.app` with its resources, signs it ad hoc, and the app launches from Finder and from the command line on macOS 14 or later.
- [ ] The app's state model holds the job, the loaded translations and theme, the last output and the selection. Its actions (read a list, change a setting, fix, add, remove, set a color) are tested without any view, and every change gives a new output. Every change can be undone and redone, and the tests show it.
- [ ] When nothing can be planned (a font that isn't installed, a theme without the Bible layouts), the model holds the reason in words and keeps the list editable.
- [ ] Planning runs off the main thread; a newer change replaces an older plan still running, and the output shown is always the newest one's.
- [ ] The theme is read from a copy in the app's cache folder; when it can't be found or read, the model says which file it looked for, and a chosen file is used instead.
- [ ] The last translations, mode, options and export folder are remembered between launches; the list is not.
- [ ] Every error and outcome explains itself in one plain sentence where it is defined: the core's in the core, the format module's in the format module. The command-line tool prints those and keeps no wording of its own; its tests still pass with the same text.
- [ ] Started with a screenshots option and a folder, the app walks through the states it has and writes a picture of each window and sheet into the folder, drawn by the window itself with its toolbar, and each sheet by its own window (no screen recording), then quits. A test runs this and checks, for each picture, its size and that each named region of it (toolbar, left pane, right pane) holds drawn content and not one flat color.
- [ ] The app has one window (⌘N starts a new list in it, never a second window), with its skeleton: the toolbar, the two panes, the inspector and the empty states, following the [design](../../designs/app.md#screens).
- [ ] `docs/system/` describes the app's structure, the model and how to build and launch the `.app`.

## Sub-tickets

- [ ] The app target, the packaging script, the launch.
- [ ] The state model and its tests; the shared sentences.
- [ ] The window's skeleton and the screenshots option.
- [ ] The `system/` doc and the scope's `where` column.

## Notes
