---
status: done
pr: 94
depends_on: [E13-T01]
---

# E13-T06: Paste, the builder and the sheets in the new look

The Paste screen, the builder panel, the problem bar, the Export sheet and the Translations sheet take the dark world and its tokens; the theme sheet takes the tokens only ([design](../../designs/new-look.md#paste-and-the-sheets)).

Covers: —

## Acceptance

- [x] Paste, the builder, the problem bar, the Export sheet and the Translations sheet use the tokens: groups on `raised` with 8 corners, refusals and warnings with the amber mark; their layout, words and controls stay.
- [x] The theme sheet changes only through the shared tokens: its layout is untouched.
- [x] If E12-T02 (the built-in YouVersion key) is merged first, this ticket is rebased onto it.
- [x] `swift test` and `Scripts/check-app.sh` pass.

## Sub-tickets

- [x] Paste, the builder and the problem bar.
- [x] The Export and Translations sheets.

## Notes

- **`Look.corner` everywhere:** after the rebase onto E13-T04, the Review row's tint and the no-slides strip take `Look.corner` too; no view writes `cornerRadius: 8`.
- **Rebase:** E12-T02 (the built-in YouVersion key) was already on `main` when this branch was cut (`f6fa763`), so the branch is on it; nothing to rebase.
- **Two small styles in `Look`, no new tokens.** `lookSheet()` gives every sheet the dark world's ground, `pane` (`presentationBackground`): the Export, theme and Translations sheets and the preset name's sheet. `lookGroup()` is a sheet's group: its content 12 in, on `raised`, with `Look.corner` (8) corners. It is tested by drawing it (`LookTests`: raised inside and at its edge, the corner cut by a radius of 8). `lookSheet()` has no test of its own: a presentation background draws only in a presented sheet; the walk's sheet pictures show it.
- **What is a group.** The Export sheet's form, its saved file (icon, name and hint) and the import step's form are each wrapped in `lookGroup()`. The Translations list is the sheet's one group: the inset list with its own ground hidden, on `raised`, clipped to 8 corners; its rows, insets and title rows are unchanged, so the opening scroll to `Online` still lands (`70` to `77`, and `73` names `translations.row.madeup:1`). Its 1 pt separator border is gone: the raised ground on the pane draws the edge.
- **Amber words.** A notice line (`NoticeLine`: refusals, failures, `Nothing to export`, a source that can't be used, the key's failure) writes its sentence in `amber` after the amber mark. Being shared, the theme sheet's notices take it too, which is the "through the shared tokens" change. The Export sheet's "Before you save" items write why in amber (was secondary), and the version line is amber when it warns (was primary). Paste's refused file is now a `NoticeLine` too (it was the same mark and text by hand, 6 pt apart instead of 8).
- **Prominent buttons.** `Save` and the saved sheet's `Done` in the Export sheet, `Done` in the Translations sheet, as the design says; also the import step's `Add`, the step's own `Save`. In the walk's pictures they are grey: the window drawn is never key (as E13-T02 found for `Export…`); on screen they take the accent.
- **Paste** sits on `pane`; the text area on `ground` with 8 corners and a `rule` edge (was the text background with 6 corners and the separator). The drop highlight is unchanged.
- **The builder** takes `pane`, `rule` lines between its line and columns and under the column names, and `control` for a number cell's fill (was `.quaternary`). The edge above it stays the system's divider: it is between panes.
- **The problem bar** keeps both places; over the grid, its line under it is now `amberEdge` (was a divider), the inset bar's edge color.
- **Pictures looked at** (1280 × 800 unless named): `02-paste-text`, `02c-paste-inspector-smallest`, `05-nothing-planned`, `06-paste-no-theme`, `07-paste-file-refused`, `12-export`, `12b-export-items`, `12c-export-failure`, `12e-export-many-smallest`, `14-export-saved`, `19-builder-chapter`, `30-theme-built-in`, `52-translations-notes`, `54-translations-import-step`, `70-translations-online-no-key`, `74-translations-online-bad-key`, `76-translations-online-notices-smallest`, and `80-new-look` (unchanged by this ticket).
- **Paste's pop-ups cut to a letter, fixed: a real bug, not only the pictures.** In `01`, `02`, `02b` and `02c` the pop-ups `Language 1`, `Language 2` and `Verses per slide` showed `(`, `N`, `A`; in E11-T07's pictures they were whole. What was found, step by step:
  - The settings row's region gives the size: `paste.settings` was 397.5 pt wide in `01`, 773.5 in E11-T07's.
  - Built today, E11-T07's tree (`e1acefc`) and E12-T02's (`c6cec00`) give 773.5; E13-T01's (`3f2f4a8`) gives 397.5. Within E13-T01, putting back the old `InspectorView` or taking out dark always didn't change it. What did change is the walk: before E13-T01, `prepare` set the window's appearance to light, and that change of appearance made SwiftUI measure the pop-ups again. E13-T01 removed the light pictures, so nothing measured them again.
  - The pop-ups' own measures, logged in `FlowLayout` (109, 111, 137 pt: their labels and a bare pop-up), stay narrow from the first layout until a pop-up's choice changes (`Language 2` to the KJV gives 255).
  - Narrow only when the window opens at a frame macOS saved (`NSWindow Frame main` in the app's defaults domain, written by every launch). The bundle with a fresh bundle ID gives 773.5. The same bundle with only that key written gives 397.5. The bare binary `swift test` runs has no saved frame and gives 773.5, which is why `ScreenshotTests` never saw it. A frame given as a launch argument doesn't trigger it.
  - The real app (window mode, with this Mac's saved frame), logged the same way, shows it too: `Language 2` and `Verses per slide` stay narrow at launch. So it is a real bug, and it is fixed in the view.
  - **The fix:** `PasteView` builds the settings row again once the screen has appeared (`.id` on a flag `onAppear` sets). Logged in the real app afterwards: 253, 255 and 225 pt. In the walk: 773.5. The first layout may still measure them narrow for a moment before the first appearance; nothing showed it in the pictures.
  - **The checks:** `check-app.sh` fails when `paste.settings` in `01` or `02` is under 600 pt. On this Mac, where the bundle opens at a saved frame, it failed on the pictures made before the fix (397.5) and passes after (773.5). `ScreenshotTests` checks the same (`minimumWidths`), but its bare binary never opens at a saved frame, so it only guards other ways of cutting the row; a test that writes into the user's defaults to reproduce the saved frame was not written.
- **Still differs from the design, and why:** the mockup draws no sheet, Paste or builder, so these follow the design's words only. `DESIGN.md` still describes the old colors for these parts (the paste area's 6 corners and separator, the yellow bar, the `.quaternary` cell, the list's border); E13-T07 rewrites it from the built app, so it is left for that ticket.
- **Untested here:** the look on a live, key window (the prominent buttons' accent, the sheet's ground under the system's sheet chrome on screen), and VoiceOver reading the notice lines (unchanged elements, new color only).

