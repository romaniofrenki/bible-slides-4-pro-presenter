---
status: in-progress
depends_on: [E10-T03]
---

# E10-T06: Online translations in the catalog

The catalog lists the key's online translations as a fourth group and loads them as verse sources, with their numbering kept like an installed Bible's.

Covers: — (SRC-11's catalog part)

## Acceptance

- [x] `BibleSources` depends on `OnlineSources`; `TranslationCatalog.init` takes `online: [OnlineLibrary]` (default none).
- [x] `onlineEntries()` gives the `.online` group as the [design](../../designs/online-sources.md#the-catalog) says (IDs `<service>:<translation>`, scheme, `schemeCanChange`, attribution); a failing listing gives no entries and its sentence in its `problems`; `entries()` stays local (SRC-6).
- [x] `load` returns `any VerseSource`; an online ID loads through its library with the stored numbering; a failed online load doesn't mark the entry unavailable. Every caller is changed and its tests pass.
- [x] `setScheme` keeps an online translation's numbering in the store's choices.
- [x] Tests over a library with `FakeTransport` and the made-up Bible: the group and its order, load, numbering kept across catalogs, a listing that fails, no key, offline; the other groups unchanged.
- [x] `docs/system/sources.md` describes the online group.

## Sub-tickets

- [x] The dependency, `onlineEntries()` and its problems.
- [x] `load` and `setScheme`; the callers; the docs.

## Notes

- At the batch review, `entries()` was kept local (SRC-6) and the online group became `onlineEntries() -> OnlineEntries` (`entries`, `problems` by service ID) instead of an `onlineProblems` member: one call gives the sheet both, with no state between calls. The app merges the two; this ticket wires no library into the app or the CLI (`online: []` everywhere; E11).
- The `<service>:<translation>` form is built and read only by `OnlineService.translationID(_:)` and `translation(in:)`; `OnlineService.numbering(for:)` is the one rule for a listed translation's numbering when none is chosen (the library's and the entry's scheme).
- A chosen numbering is passed to the library as the service's own `Numbering` when the choice is its scheme (its corrections kept, e.g. НРП's Romans doxology), else the chosen scheme without corrections; no choice passes nil.
- `PlainJSONProvider` and `PlainJSONFixture` moved to `TestSupport` (still test-only) so the catalog's tests reuse them; the provider takes an optional `id` and `name` for a second service.
- The pickers' `Group.title` has `Online`; the pickers' order, `group(ofUnlisted:)` (an online ID would show as imported until listed) and `remove` of an online ID (`unknownID`, not `notImported`) are left for the app's ticket.
