---
status: needs-user
depends_on: [E04-T04]
---

# E04-T05: The phase 1 import check

Import the presentations the tool wrote into ProPresenter and look at them: the check that only you can do.

Covers: — (the open parts of S1 and S4)

## Acceptance

- [ ] The files in `local/out/for-user/phase-1/` import without a warning, and the checklist there is ticked.

## Sub-tickets

- [ ] `File ▸ Import ▸ File…`, choose `phase-1-ru.pro` from that folder, a library, no playlist.
- [ ] Each group has its name and color; two groups with the same name stay two groups, and recoloring one leaves the other alone.
- [ ] The slides look like `BibleVerses Regular`: the verse numbers small and raised, the reference right-aligned below; joined verses read as one paragraph.
- [ ] No slide shows the yellow overflow rectangle, except the ones the checklist names as flagged.
- [ ] Edit one slide's text, save, close and reopen the presentation: it opens as saved.
- [ ] Drag the same file from Finder onto the library: it imports the same way.
- [ ] Delete the imported presentations afterwards.

## Notes

- The folder is written by `Scripts/make-user-folders.sh` ([cli](../../system/cli.md)); run it again to refresh the files. Its `CHECKLIST.md` repeats these steps and names the slides the tool flagged.
