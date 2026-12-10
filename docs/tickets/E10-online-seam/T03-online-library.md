---
status: done
pr: 71
depends_on: [E10-T02]
---

# E10-T03: The online library

The library that runs any provider (calls, cool-down, statuses, verse sources) on E10-T02's parts, tested with a fake transport and a minimal test provider, and the provider contract.

Covers: — (the shared part of SRC-11 and SRC-12)

## Acceptance

- [x] `OnlineLibrary` lists every page of every language, loads with the numbering rule, and runs every call as the [design](../../designs/online-sources.md#the-library-onlinelibrary) says: key (none is `noKey`, unless the service needs none), cache, host check, at most 4 requests at once, one request per chapter however many ask, each status and transport failure to its `OnlineError`, `TextCleaner.online`. A test per rule.
- [x] The 30 s cool-down after a failed request (`offline`, `connectionFailed`, `rateLimited`, `serviceFailed`, `badKey`), ended by a new key; a test clock.
- [x] `OnlineTranslation` answers names and counts from the index (`unknownVerseCount`, 300, per chapter where the index has none), `hasVerse` from the index, and `withText` gives every fetched verse, verse 0, nil for a missing verse, padded chapters; counts from the chapters where the index had none.
- [x] TestSupport has `OnlineFixtureBible` and `ProviderContract`; the contract runs against the minimal test provider of this ticket's tests.
- [x] `docs/system/sources.md` gets an "Online sources" section (or a new `docs/system/online-sources.md` if it earns its place).

## Sub-tickets

- [x] `OnlineLibrary` and its tests.
- [x] `OnlineTranslation`, the fixture Bible and the contract; the docs.

## Notes

- **The numbering guess moved to SlidesCore** (`Numbering.guessed(language:)`), replacing `TranslationImport.guessedScheme`, so the import and the online library share one rule; its test moved with it.
- **`TextCleaner.online` is in SlidesCore**, not beside the other sets in `BibleSources`, which `OnlineSources` can't see.
- **`now` and `sleep` are public `init` parameters with the system's defaults**, so `ProviderContract` (in `TestSupport`, outside the target) can run 5xx cases without waiting.
- **One request per URL, not only per chapter:** the sharing sits under every call, so the listing and the index get it too with no extra code.
- **A 403 on the listing is `badKey`:** there's no translation to name in `notAvailable`. A 404 on it is `notFound(what: "translations in en")`; on the index `notFound(what: "translation 7")`.
- **`unreadable`'s reason:** a provider's own `OnlineError.unreadable` reason is kept; `DecodingError`s give `no "key"`, `unexpected "path"` or `not JSON`; anything else `an unexpected answer`. Never the bytes.
- **A transport's own `OnlineError` (`networkInTests`) and a cancellation pass through**; every other non-`URLError` failure (a `FakeTransport.Unanswered` too) is `connectionFailed`.
- **A request that isn't `https`** is `notAllowedHost` with `http://host` as the host, so the sentence says what was wrong.
- **Paging stops when a page token comes again**, so a provider's slip can't loop forever.
- **A fetched chapter keeps the index's count**; a verse past it is left out, since the job's stand-in asked only up to that count.
- **`ProviderContract.failures(of:serving:)` returns sentences** instead of recording issues, so `TestSupport` doesn't import a test framework; a provider's test is `#expect(await ProviderContract.failures(…) == [])`. It finds the provider's index and chapter requests by watching one load and one fetch, so it needs no path from the provider; a call the provider answers itself has no status cases.
- **A request waiting for one of the 4 turns checks the cool-down again when it gets one**, so a 429 isn't followed by the requests queued behind it; the 5xx retry is checked the same way. Tested deterministically with `FakeTransport`'s `hold` and `release`.
- **A key changed while a request is open:** requests are shared per URL and key, and an answer or failure that comes back under the old key reaches its callers but is neither kept nor allowed to start the cool-down for the new key.
- **The concurrency tests use no clock:** `FakeTransport` holds a path's requests until released, and the tests wait on counts (`Tally`) of open requests and key reads.
- **`ProviderContract` takes `withVerseCounts`:** when the fixture's index has verse counts, a provider that drops them (giving 300s) fails the contract.
- **`hasVerse` answers true up to 300** for a chapter whose count the index lacks, per the design; for a service without counts, IN-10's reference builder (E10-T04 and later) will list 300 verses for such a chapter until it is fetched.
- **The design isn't trimmed** to its open part here, as E10-T02 left it whole; the built part is in [online sources](../../system/online-sources.md).
- **Untested here:** nothing outside a fake transport; the real network is E10-T04's live tests.
