---
status: in-progress
depends_on: [E11-T02]
---

# E11-T04: The Translations sheet's online group

The Translations sheet gets an `Online` group: the key field, the state line, the key's translations with their numbering and notice; the pickers list them.

Covers: — (extends SRC-11 to the app's screen)

## Acceptance

- [x] The group as the [design](../../designs/online-sources.md#the-translations-sheet) says, shaped with impeccable `shape` before the plan, following DESIGN.md and impeccable's craft floor.
- [x] The key: a secure field with `Save`, then `Saved` with `Remove`, never the key shown; stored through `KeychainKeyStore.setKey`; saving or removing makes the planner try the online translations again. The view model is tested with a fake key store.
- [x] The state line: no key, checking, the count, or the failure's sentence. Tested in the view model.
- [x] The rows: name, abbreviation, language, the numbering picker, the notice in the secondary style. The pickers list the online translations after the others.
- [x] The screenshots option writes the online group (a made-up provider's state with no key, and with made-up translations), light and dark; nothing clips.
- [x] `docs/system/app.md` and DESIGN.md describe the group.

## Sub-tickets

- [x] The view model (key, state, rows) and its tests.
- [x] The views and the pickers; the screenshots; the docs.

## Notes

- A translation's notice comes from the loaded translation (`load` → `info.attribution`, the details call), not from the listing, which YouVersion sends without notices (E10-T09); `onlineEntries()` stays listing-only.
- The notice is shown for the translations the list uses, from the newest plan's loaded `TranslationInfo`; the sheet loads nothing and makes no request per row, so an online row the list doesn't use shows none (as the design's Attribution says). Loading the rows in view on demand was left out: it would mean a details request per row shown.
- `TranslationCatalog.OnlineEntries.problems` holds the `OnlineError` instead of its sentence, so the sheet can tell a refused key (no `Check Again`) from a failure that may pass with time; `onlineServices` names the catalog's services for the key row. The key is saved through `WritableKeyStore` (`KeychainKeyStore`, `MemoryKeyStore`).
- `Check Again` within the library's 30 s cool-down after the failure gets the same failure without a request.
- The sheet opens scrolled to `Online` when no key is saved and the list uses an online translation (the polish item, small enough to take here).
- Untested here: `KeychainKeyStore` saving and removing for real (by hand at the app gate); ↩ in the key field saving without `Done` firing, and the VoiceOver reading, are view behaviour no test reaches.
