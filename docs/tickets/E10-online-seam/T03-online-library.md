---
status: in-progress
depends_on: [E10-T02]
---

# E10-T03: The online library

The library that runs any provider (calls, cool-down, statuses, verse sources) on E10-T02's parts, tested with a fake transport and a minimal test provider, and the provider contract.

Covers: — (the shared part of SRC-11 and SRC-12)

## Acceptance

- [ ] `OnlineLibrary` lists every page of every language, loads with the numbering rule, and runs every call as the [design](../../designs/online-sources.md#the-library-onlinelibrary) says: key (none is `noKey`, unless the service needs none), cache, host check, at most 4 requests at once, one request per chapter however many ask, each status and transport failure to its `OnlineError`, `TextCleaner.online`. A test per rule.
- [ ] The 30 s cool-down after a failed request (`offline`, `connectionFailed`, `rateLimited`, `serviceFailed`, `badKey`), ended by a new key; a test clock.
- [ ] `OnlineTranslation` answers names and counts from the index (`unknownVerseCount`, 300, per chapter where the index has none), `hasVerse` from the index, and `withText` gives every fetched verse, verse 0, nil for a missing verse, padded chapters; counts from the chapters where the index had none.
- [ ] TestSupport has `OnlineFixtureBible` and `ProviderContract`; the contract runs against the minimal test provider of this ticket's tests.
- [ ] `docs/system/sources.md` gets an "Online sources" section (or a new `docs/system/online-sources.md` if it earns its place).

## Sub-tickets

- [ ] `OnlineLibrary` and its tests.
- [ ] `OnlineTranslation`, the fixture Bible and the contract; the docs.

## Notes
