---
status: needs-user
depends_on: [E05-T03, E05-T05]
---

# E05-T06: The two-language import check

Import the two-language presentation into ProPresenter and look at it: the check that only you can do.

Covers: — (the look on screen of two languages, the moved reference box and a split verse)

## Acceptance

- [ ] The files in `local/out/for-user/phase-2/` import without a warning, and the checklist there is ticked.

## Sub-tickets

- [ ] `File ▸ Import ▸ File…`, choose `phase-2-ru-en.pro` from that folder, a library, no playlist.
- [ ] The slides look like `BibleVerses Double Lang`: Russian on top, English below, each with its own reference and its own verse numbers (`Псалом 22:1` over `Psalm 23:1`).
- [ ] On slides with short text, each reference sits right under its verse text, and nothing overlaps.
- [ ] The verse that was split (the checklist names it) continues on the next slide in both languages, and no slide shows the yellow overflow rectangle except the ones the checklist names.
- [ ] Delete the imported presentation afterwards.

## Notes

- The folder and its checklist are written by the script that E05-T03 extends.
