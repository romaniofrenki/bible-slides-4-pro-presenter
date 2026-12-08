---
status: done
depends_on: [E08-T02]
---

# E08-T03: The Translations sheet

The screen for SRC-4 and SRC-5: the pickers' three groups and the Translations sheet, over the catalog.

Covers: — (the screen for the two new sources; their rows belong to E08-T01 and E08-T02)

## Acceptance

- [x] The app takes the catalog as its dependency in place of `translations` and `loadTranslation`; the model's tests give one over temporary folders with made-up Bibles and files.
- [x] The pickers show `Bundled`, `ProPresenter` and `Imported` groups with the available sources, as the [design](../../designs/references-and-verses.md#the-catalog-the-app-and-the-command-line-tool) says: the bundled group from the start, the others when the listing ends; a remembered choice from those groups shows its ID until then and falls back if it isn't found. Any source can be chosen for either language and as the list's numbering, and its book names can be typed (IN-9).
- [x] The sheet is as the [design](../../designs/app.md#the-translations-sheet-src-4-src-5) says: the three sections with each source's name, abbreviation, language, numbering and state; the folders it looked in; notes once a source has been loaded; `Import…` with its import step; `Remove…`, asking first and off for a translation the list uses; `Done`.
- [x] It opens from the inspector's `Translations…` row and from the app menu.
- [x] Each state of the design shows as it says: no Bible installed, a Bible that can't be read, one that failed when loaded, a loaded one with notes, nothing imported, an import refused, an ID already used (`Add` off), the app's folder refused, the listing still running.
- [x] A numbering chosen on the sheet replans when the list uses that translation; importing, removing and choosing a numbering aren't undone. The sheet's logic is the state model's and is tested there; nothing is written outside the app's own folder and the cache, and nothing in ProPresenter's folders is touched.
- [x] The screenshots option writes the sheet with a readable made-up Bible, one in the newer format, one with notes, the empty ProPresenter group, the import step with a draft, a draft whose ID is used, a refused file, and the list with an imported translation.
- [x] The UI review of this ticket found nothing left to fix, and its findings are in the ticket's Notes. (No review of this ticket alone; the epic gate's UI pass covers it.)
- [x] `docs/system/` describes the sheet and the pickers' groups; DESIGN.md has the sheet's components.

## Sub-tickets

- [x] The catalog in the model; the pickers' groups and the remembered choices.
- [x] The sheet's model and its states.
- [x] The sheet, the import step and `Remove…`.
- [x] The UI review; the `system/` docs and DESIGN.md.

## Notes
- The catalog is `Dependencies.makeCatalog`, called once by `AppModel.init`; `live()` reads and writes nothing. Building the real catalog removes the copies a crash left in the app's cache, so tests and the screenshot walk replace it with one over temporary folders. `BibleSlidesUI` now depends on `BibleSources` (`Package.swift`).
- The design gave no sentence for a remembered choice the first listing doesn't find; the model says `Can't find the translation "propresenter:gone": using "Синодальный перевод" instead` in the problem bar's place, while there is no problem. Only the first listing falls back.
- The refusal of a file chosen for `Import…` is under the list, not under the `Import…` button as the design said: `Import…` is the list's last row and scrolls out of view with many Bibles, and a refusal must stay in view. Said in [app](../../system/app.md#the-translations-sheet-src-4-src-5).
- The app menu's `Translations…` has ⌥⌘L (the design named no shortcut); the inspector's row is a plain button.
- The pictures `50` to `57` (`-dark` too) need made-up Bibles: `--bibles <folder>` (`ScreenshotTests` builds them with `RVBibleFixture`; `check-app.sh` runs without, so its pictures show the empty ProPresenter group). `ScreenshotTests` keeps its pictures when `BIBLE_SLIDES_PICTURES=<absolute folder>` is set, to look at them (the folder is made if missing and only the pictures the walk writes are replaced; a relative path fails the test).
- Looked at in the pictures: nothing clips at 1280 × 800 in light and dark; the sheet is 640 wide and about 600 high, so it fits the 1000 × 700 window. A list that scrolls (many Bibles) was not pictured.
- Doubts: a refusal or a failure repeated with the same sentence isn't announced again (the view watches the sentence, not a counter, as the theme and Export sheets do); an `Add` in flight when the sheet closes still writes the file.
- Hand checks left for the user (nothing here can do them): a real import from Finder (the open panel for a file, a ZIP and a folder), a real listing of ProPresenter's installed Bibles on the church's Mac, and VoiceOver on the sheet (each row's name, the numbering pop-up, `Remove…` and its help, the refusals announced).
