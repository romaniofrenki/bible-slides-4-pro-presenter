---
status: needs-user
depends_on: [E08-T04]
---

# E08-T05: The final check

Check the whole app once more, on the MacBook and the Mac mini: the check that only you can do.

Covers: — (the fit on the Mac mini, every import, and the look on screen)

## Acceptance

- [ ] Every step below is done, each folder's `CHECKLIST.md` is ticked, and whatever differs is written into this ticket's Notes.

## Sub-tickets

- [ ] On the MacBook, in the main checkout on `main` after E08-T04, run these two commands:

  ```sh
  Scripts/make-user-folders.sh
  OUT="$PWD/local/out/for-user/app" Scripts/make-app.sh
  ```

  They write `fit-check/`, `phase-1/`, `phase-2/`, `phase-4/` and `app/Bible Slides.app` under `local/out/for-user/`.
- [ ] **The Mac mini fit check:** copy `fit-check/` to the Mac mini and run it as its `README.md` says ([E01-T05](../E01-spikes/T05-mac-mini-fit-check.md)). Note the macOS and ProPresenter versions. Delete the folder from the Mac mini afterwards: it holds KJ21 text.
- [ ] **The imports:** `File ▸ Import ▸ File…` in ProPresenter, a library, no playlist, for `phase-1/phase-1-ru.pro`, `phase-2/phase-2-ru-en.pro`, `phase-4/phase-4-rst-kjv.pro` and `phase-4/phase-4-kj21.pro`. Each imports without a warning; tick each folder's checklist ([E04-T05](../E04-slides-cli/T05-import-check.md) and [E05-T06](../E05-two-languages/T06-import-check.md) say what to look at in the first two).
- [ ] **ProPresenter's Bibles:** in `phase-4-rst-kjv.pro`, the Russian text of each slide is the text ProPresenter's own Bible tool shows for those verses, apart from the cleaner's changes (dashes for `--`, curly quotes, no `^^`); each reference ends with `(RST)` or `(KJV)`; Psalm 22's title is a unit of its own, over its English title. In `phase-4-kj21.pro`, only the last slide has a reference, ending with `(KJ21)`.
- [ ] **The app:** open `app/Bible Slides.app`, then `Translations…`. Both installed Bibles are listed as usable, the RST numbered `Synodal (rsc)` and the KJ21 `English (eng)`. Choose the KJ21 for language 2 and check that its row then names its two verses given twice. Choose the RST for language 1, paste `phase-4/list.txt`, turn `Translation name` on, look through the preview, export, and drag the file into ProPresenter's library. It looks as the preview showed.
- [ ] **Importing:** on the sheet, `Import…` `phase-4/import/kjv-test.json`, keep its proposal, `Add`. It appears under `Imported` and in the pickers; choose it for language 2 and see the slides. Choose another translation, then `Remove…` it.
- [ ] **On the Mac mini:** copy `app/` there, open the app, check that `Translations…` lists the Bibles installed on that Mac, and make one short list with an installed Bible and the translation name on. Export it and import it there. Delete the copied folder afterwards.
- [ ] **The look on screen:** on the MacBook and on the Mac mini's output screen, the slides with a translation name read well and nothing overlaps.
- [ ] Tell which words on the screens you'd want different, whether the slides should show the church's short book names for an installed Bible, and whether the Synodal's abbreviation should stay `Синод.`.
- [ ] Delete the imported test presentations from ProPresenter. The folders hold KJ21 text: they stay in the gitignored `local/out/for-user/` and are never committed.

## Notes
