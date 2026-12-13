---
status: done
pr: 83
depends_on: [E11-T04]
---

# E11-T06: Polish from the reviews

The small fixes the epic's reviews and the UI audit left, none of which changes what the epic delivers.

Covers: —

## Acceptance

- [x] The app check's time limit is 180 s: the walk writes about 113 pictures, which takes about 123 s.
- [x] `TranslationCatalog.Entry.attribution` is gone (nothing reads it: the sheet shows the loaded translation's notice), with its tests and docs.
- [x] A test that left temporary folders behind (E11-T04 review) removes them.
- [x] The screenshot walk writes one Export-sheet picture with the copyright sentence over a made-up translation and notice (`12f-export-copyright`), light and dark; the app check requires the sentence's region.
- [x] The roadmap marks the online-sources phase as built.
- [x] VoiceOver says each end of the key's check and each failure again when it repeats (a second refused `Save`, `Check Again` getting the same failure): a counter in the model.
- [x] The sheet scrolls to `Online` once: at once and again after the first layout, with no fixed wait; `opensAtOnline` is cleared after, so the import step's `Cancel` never scrolls again. Picture `70` is taken with the model computing `opensAtOnline`.
- [x] `Done` keeps ↩ once a key is saved or removed: the focus moves to `Remove` or to the field.
- [x] The buttons stay in view at the smallest window with two notices under the list (`76-translations-online-notices-smallest`). A flexible list height (`minHeight` 220, `idealHeight` 440) was tried and dropped: the sheet then opened at 220 pt, so the list stays 440. A store problem plus a failure together is not pictured (the walk can't set the store's refusal).
- [x] The language headings are `.subheadline`, regular, secondary, no larger than the group title.
- [x] The ask for a key is primary text; the other secondary text stays the system's secondary label.

## Sub-tickets

- [x] The five items above.
- [ ] The UI audit's fixes, as they come (below).

## Notes

- The online-sources design stays until the user decides to delete it ([rules](../../README.md#designs)).
