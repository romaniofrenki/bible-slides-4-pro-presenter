---
status: done
pr: 96
depends_on: [E13-T02, E13-T03, E13-T04, E13-T05, E13-T06]
---

# E13-T07: `DESIGN.md` from the built app, and the last look against the mockup

`DESIGN.md` describes the built new look, and the walk's `80-new-look` is compared with the mockup at the same size, with what is materially off fixed ([design](../../designs/new-look.md)).

Covers: —

## Acceptance

- [x] `80-new-look` and the mockup are compared side by side at 1400 × 860; what is materially off is fixed; what still differs is listed in the notes with why.
- [x] `DESIGN.md` is written again from the built app: its tokens, components and rules.
- [x] The design's open questions are left for the user; the design is deleted only after asking.
- [x] `swift test` and `Scripts/check-app.sh` pass.

## Sub-tickets

- [x] The comparison and the fixes.
- [x] `DESIGN.md`.

## Notes

- **The comparison.** `80-new-look` (2800 × 1720 at 2x) scaled to 1400 × 860 beside the mockup's window cut from its 1440 × 900 page at 20, 20, then part by part enlarged: the toolbar, the Review column and its foot, the grid's top (headers, label bars, ring), the strip, the status bar, the right column's preview and the Inspector. The picture and the crops are in the worktree's `local/out/` (not committed). The columns sit where the mockup puts them, to the point: Review 0 to 256, the grid 257 to 1023, the right column 1024 to 1400 (376 wide), the status bar 32 high, the issue capsule 28 high, the right column's slide 344 wide at 16 in, its label bar 24.
- **No fix was needed.** Nothing was a wrong token, a wrong size, a missing part or a misalignment the design specifies; every difference below is a justified departure, the walk's drawing, or the data. So this ticket changes no code: `DESIGN.md`, this ticket and one line of `docs/system/app.md`.
- **`DESIGN.md`** is written again from the code (`Views/Look.swift`, the views, `SlidePaint`, `Palette.standard`): the tokens with their values in the front matter (the colors now included: the app has literal values in one place), type, spacing, corners, the components and the rules; E13-T01's note at the top is gone. Behaviour that `docs/system/app.md` already holds (what each sheet does, word for word) is no longer repeated there; the look of each part is. `docs/system/app.md` no longer says the new look "is replacing" `DESIGN.md`. No system doc linked to `designs/new-look.md`; `designs/app.md` still does, which goes with the design's deletion.
- **The design is not deleted and its open questions are untouched**, for the user.
- **What still differs from the mockup, and why** (for the user to decide on each):
  - *The inspector's rows are 8 apart, not the mockup's 12.* New here. The mockup's Inspector has five pop-ups; the built one has thirteen rows and three rules under the entry's title (the entry's own settings first, the checkboxes, `Translations…`, `Theme…` and the presets), and at 12 apart they would take about 65 pt more under the preview. Not changed: the design gives no row spacing, and the denser rows keep more of the list's settings in view at 1280 × 800.
  - *The thumbnails are 200 wide at first, not three to a row (about 237 at this size),* and the grid's edges and gap across are 20, not 16 and 12: the join handle needs the 20 pt gap (E13-T04).
  - *No window title in the toolbar:* a shown title goes after `Undo | Redo` and at 1000 wide pushes `Export…` into the overflow menu (E13-T02).
  - *The toolbar's shared capsules, the blue `Export…`, the prominent buttons' accent, the selected row's blue and the white ring are not in the picture:* the walk draws a window that is never key; on screen they are the system's (E13-T02, T03, T04, T06).
  - *The capsules' short straight end in the picture* (the add field's and each group header's leading end): the walk's bitmap draws a layer's rounded border with a flat end; SwiftUI's own renderer draws the curve (E13-T03).
  - *The add field stands at the column's foot, not under the last row:* moving it into the list would change the list's focus and keys (E13-T03).
  - *The Review text starts 4 pt further right:* the mark column stays 18 so the warning mark and the square line up the text alike (E13-T03).
  - *The Inspector:* `Inspector` is a fixed heading, the selected entry's settings come first, and every setting stays (checkboxes, `Translations…`, `Theme…` with the presets) where the mockup shows five pop-ups (E13-T05).
  - *The label bar's words are 12 pt, not 11:* the user's floor (E13-T04).
  - *The join handles between slides:* the mockup has none; the grid draws one in each gap before a slide that can join the one before it (PRV-3), and on a wrapped row's first slide it sits in the grid's 20 pt edge (E13-T04).
  - *The data, not the look:* the bundled Synodal writes `Иоанна`, `Псалом` and `Римлянам` where the mockup has `От Иоанна`, `Псалтирь` and `К Римлянам`; the slide's label and the right column's group are the reading (`Иоанна 3:16-17`), not the typed `Ин 3:16`; the list's mode at launch (`As Many as Fit`) puts Ин 3:16-17 on one slide and Пс 22:1-6 on four (the mockup: two and three, 9 slides in all, here 8); the strip's sentence is the model's (`No book called "Нечто"`, without the mockup's second sentence); the slide pictures are the church's theme, drawn from the real slide.
- **The impeccable skill's `document` flow** asks the user for its descriptive words and writes a `.impeccable/design.json` sidecar; this run had no user to ask (the North Star, "The booth companion", is taken from the design's own words) and wrote no sidecar: the project had none, and its HTML snippets don't fit a SwiftUI app.
- **The exit gate:** `swift test` passes, no failure; every skip is for data, a key or a switch not on this machine (the eBible Synodal and KJV sources and the nida tables, the live YouVersion key, the oracle files and `Generated Bible Test.pro`, the installed `rst-ru.rvbible`, and the two tests that run only when asked: `PIN_TABLE=1` and `check-app.sh`'s made-up Bibles). `Scripts/check-app.sh release` passes, both runs.
- **Untested here:** the look on a live, key window, as the earlier tickets say.
