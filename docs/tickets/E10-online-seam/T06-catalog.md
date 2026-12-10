---
status: in-progress
depends_on: [E10-T03]
---

# E10-T06: Online translations in the catalog

The catalog lists the key's online translations as a fourth group and loads them as verse sources, with their numbering kept like an installed Bible's.

Covers: — (SRC-11's catalog part)

## Acceptance

- [ ] `BibleSources` depends on `OnlineSources`; `TranslationCatalog.init` takes `online: [OnlineLibrary]` (default none).
- [ ] `entries()` adds the `.online` group as the [design](../../designs/online-sources.md#the-catalog) says (IDs `<service>:<translation>`, scheme, `schemeCanChange`, attribution); a failing listing gives no entries and its sentence in `onlineProblems`.
- [ ] `load` returns `any VerseSource`; an online ID loads through its library with the stored numbering; a failed online load doesn't mark the entry unavailable. Every caller is changed and its tests pass.
- [ ] `setScheme` keeps an online translation's numbering in the store's choices.
- [ ] Tests over a library with `FakeTransport` and the made-up Bible: the group and its order, load, numbering kept across catalogs, a listing that fails, no key, offline; the other groups unchanged.
- [ ] `docs/system/sources.md` describes the online group.

## Sub-tickets

- [ ] The dependency, `entries()`, `onlineProblems`.
- [ ] `load` and `setScheme`; the callers; the docs.

## Notes
