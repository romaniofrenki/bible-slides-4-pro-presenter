---
status: in-progress
depends_on: [E11-T04]
---

# E11-T06: Polish from the reviews

The small fixes the epic's reviews and the UI audit left, none of which changes what the epic delivers.

Covers: —

## Acceptance

- [ ] The app check's time limit is 180 s: the walk writes about 113 pictures, which takes about 123 s.
- [ ] `TranslationCatalog.Entry.attribution` is gone (nothing reads it: the sheet shows the loaded translation's notice), with its tests and docs.
- [ ] A test that left temporary folders behind (E11-T04 review) removes them.
- [ ] The screenshot walk writes one Export-sheet picture with the copyright sentence over a made-up translation and notice (`12f-export-copyright`), light and dark; the app check requires the sentence's region.
- [ ] The roadmap marks the online-sources phase as built.

## Sub-tickets

- [x] The five items above.
- [ ] The UI audit's fixes, as they come.

## Notes

- The online-sources design stays until the user decides to delete it ([rules](../../README.md#designs)).
