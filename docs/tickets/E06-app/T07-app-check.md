---
status: needs-user
depends_on: [E06-T06]
---

# E06-T07: The app check

Use the app once for real: the check that only you can do.

Covers: — (the app on the screen, and the file in ProPresenter)

## Acceptance

- [ ] The steps below are done on the MacBook, and the last three on the Mac mini.

## Sub-tickets

- [ ] Open `local/out/for-user/app/Bible Slides.app`. If macOS asks, allow it to open, and allow it to read the Documents folder (it reads the theme there).
- [ ] Paste the list in `local/out/for-user/app/list.txt`, press ⌘↩, and check that every entry reads as you meant it; fix the one the checklist names with the builder.
- [ ] Look through the preview: the slides look like ProPresenter's, and the marked ones are the ones the checklist names.
- [ ] Export, then drag the file from the sheet into ProPresenter's library. It imports without a warning and looks as the preview showed.
- [ ] On the Mac mini: copy the app there, open it, and repeat paste, preview and export with a short list.
- [ ] Tell which words on the screens you'd want different, and whether the app should speak Russian.

## Notes

- The folder is written by the script that builds the `.app`, when this epic closes.
