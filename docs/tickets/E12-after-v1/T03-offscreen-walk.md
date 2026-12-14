---
status: done
pr: 86
---

# E12-T03: The screenshot walk's window stays off the visible screen

The screenshot walk (`BibleSlides --screenshots <folder>`, run by `Scripts/check-app.sh` and by the screenshot test in `swift test`) runs without its window showing on the user's screen, so the Mac can be used while it runs.

Covers: —

## Acceptance

- [x] During the walk, nothing of the app's windows can be seen on any screen (fully transparent, and clicks pass through), and the app still never becomes the foreground app or takes the keyboard. Literally off every screen was dropped: AppKit pulls a window with a sheet back onto a screen (Notes).
- [x] Every picture comes out the same as before: the same pixel size and the same regions file. A walk before and after the change is compared, and the notes say how; any picture that differs is explained, with whether the difference matters.
- [x] The smallest-window pictures and the dark pictures still come out right.
- [x] `Scripts/check-app.sh` and `swift test` pass (`swift test`: 2003 tests passed, the skips being the usual ones for files not on this Mac; but see the flake of `73` below).
- [x] [The app's system doc](../../system/app.md#pictures-of-the-screens---screenshots) says where the window sits during the walk.

## Sub-tickets

- [x] The window and its sheets kept out of sight, and their tests.
- [x] The before-and-after comparison, and the docs.

## Notes

- **Out of sight, not off the screens.** The window stays where the walk puts it (the sharpest screen's bottom left) but is fully transparent (`alphaValue` 0) and lets clicks through (`ignoresMouseEvents`): `OutOfSight`. It is hidden when SwiftUI puts the first marked part into it, which is before it shows; each sheet or question, a window of its own, is hidden as it is begun (`NSWindow.willBeginSheetNotification`), before it shows. So the first acceptance point is met as "nothing of the window can be seen on any screen", not literally: the window's frame is still on a screen, invisible. Accepted as meeting the point's aim: the user asked not to see the walk on their screen.
- **Why not beyond the screens.** Tried first, in a probe: a titled window is pulled back onto a screen when it is moved, resized or ordered in (`constrainFrameRect(_:to:)`, which SwiftUI's window class overrides); with that overridden, each sheet still pulls its parent back onto a screen (AppKit keeps a sheet on a screen whatever that method says), and dozens of the walk's pictures have a sheet. Off every screen, the window's scale would also depend on no screen, which a Mac with a 1x main screen could make 1x.
- **Checked by the window server.** The screenshot test asks the window server every 50 ms while the walk runs which of the app's windows are ordered in, not fully transparent and on an active display (`ShownWindows`; frames and alpha need no screen-recording permission), and whether the app is active; either fails it. Before the change it failed with the window at alpha 1 on the screen, and the app was never active. The check is itself tested on a made-up window list.
- **The pictures, compared.** Two walks before the change (`before`, `before2`) and two after (`after`, `after2`), each kept with `BIBLE_SLIDES_PICTURES`, compared by a script that decodes every PNG to RGBA and compares every pixel, and every regions file byte for byte. All 236 files have the same names and every PNG the same pixel size in all four. What differs, after against before, differs as much between the two walks before:
  - `05`, `06`, `30` to `32g` (17 PNGs): one line of text, the theme file's path, which holds the walk's temporary folder (a new UUID each run). Doesn't matter.
  - `12e-export-many-smallest` (PNG and regions): the toolbar's count sits 3 pt further right (`toolbar.issues` at 445.5 instead of 442.5); `before` is the odd one out, `before2`, `after` and `after2` agree. A layout flake of the toolbar at the smallest window. Doesn't matter here.
  - `73-translations-online`, `-dark`, `-smallest`: in one walk of each pair (`before2`, `after2`) the sheet opens with its online rows missing and scrolled to its end, and the screenshot test fails (`no region translations.row.madeup:1`). A race in the sheet's scroll to its `Online` group (E11-T04's two run-loop turns), there before the change; not fixed here. In `before` against `after`, the PNGs are the same and the regions file differs only in two rows below the list's visible part (`translations.row.madeup:7` and `:8`, at 630 and 676 pt under a list that ends at 618 pt) that `before` names and `after` doesn't: the list prepared rows out of view in one run and not the other (perhaps because the window was visible). Not in the picture; doesn't matter.
  - Every other picture, smallest-window and dark ones included, is the same pixel for pixel in all four walks.
- **Not looked at:** whether the window shows in Mission Control or App Exposé during the walk (it is an accessory app's window at alpha 0), and a Mac with a 1x screen attached: only the built-in 2x screen was connected. Neither changes the pictures.
