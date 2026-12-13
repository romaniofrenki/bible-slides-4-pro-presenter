---
status: in-progress
depends_on: [E11-T02]
---

# E11-T04: The Translations sheet's online group

The Translations sheet gets an `Online` group: the key field, the state line, the key's translations with their numbering and notice; the pickers list them.

Covers: — (extends SRC-11 to the app's screen)

## Acceptance

- [ ] The group as the [design](../../designs/online-sources.md#the-translations-sheet) says, shaped with impeccable `shape` before the plan, following DESIGN.md and impeccable's craft floor.
- [ ] The key: a secure field with `Save`, then `Saved` with `Remove`, never the key shown; stored through `KeychainKeyStore.setKey`; saving or removing makes the planner try the online translations again. The view model is tested with a fake key store.
- [ ] The state line: no key, checking, the count, or the failure's sentence. Tested in the view model.
- [ ] The rows: name, abbreviation, language, the numbering picker, the notice in the secondary style. The pickers list the online translations after the others.
- [ ] The screenshots option writes the online group (a made-up provider's state with no key, and with made-up translations), light and dark; nothing clips.
- [ ] `docs/system/app.md` and DESIGN.md describe the group.

## Sub-tickets

- [ ] The view model (key, state, rows) and its tests.
- [ ] The views and the pickers; the screenshots; the docs.

## Notes

- A translation's notice comes from the loaded translation (`load` → `info.attribution`, the details call), not from the listing, which YouVersion sends without notices (E10-T09); `onlineEntries()` stays listing-only.
