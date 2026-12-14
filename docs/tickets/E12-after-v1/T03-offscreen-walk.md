---
status: in-progress
---

# E12-T03: The screenshot walk's window stays off the visible screen

The screenshot walk (`BibleSlides --screenshots <folder>`, run by `Scripts/check-app.sh` and by the screenshot test in `swift test`) runs without its window showing on the user's screen, so the Mac can be used while it runs.

Covers: —

## Acceptance

- [ ] During the walk, no part of the app's window is on any visible screen area, and the app still never becomes the foreground app or takes the keyboard.
- [ ] Every picture comes out the same as before: the same pixel size and the same regions file. A walk before and after the change is compared, and the notes say how; any picture that differs is explained, with whether the difference matters.
- [ ] The smallest-window pictures and the dark pictures still come out right.
- [ ] `Scripts/check-app.sh` and `swift test` pass.
- [ ] [The app's system doc](../../system/app.md#pictures-of-the-screens---screenshots) says where the window sits during the walk.

## Sub-tickets

- [ ] The window placed off every screen, and its test.
- [ ] The before-and-after comparison, and the docs.

## Notes
