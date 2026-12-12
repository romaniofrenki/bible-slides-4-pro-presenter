---
status: done
pr: 74
depends_on: [E10-T03]
---

# E10-T04: The YouVersion provider

YouVersion's adapter, its configuration, its made-up fixture in the service's real shapes, the contract, and the opt-in live tests.

Covers: — (SRC-11's first provider)

## Acceptance

- [x] `Providers/YouVersion.swift` is the whole adapter, as the [design](../../designs/online-sources.md#youversion-providersyouversionswift) says: service, header, the three calls, the book-name rule, the HTML reading. No Bible ID or YouVersion name appears in another file of `OnlineSources` but `OnlineProviders.swift`.
- [x] Its fixture serves `OnlineFixtureBible` in YouVersion's JSON and HTML shapes (made-up words only; the shapes as the [research](../../research/2026-12-10-youversion-api.md) records them), and `ProviderContract` passes in one line.
- [x] Decoding tests: a Psalm's title in `d` as verse 0; a missing verse (`[21]`, no words) left out; notes, headings and labels giving nothing; `wj`, `nd`, `add`, `qs` giving their words; poetry lines joined with a space; a listing page with a next token; an abbreviation with `.` or `~` giving the title.
- [x] Live tests, only with `YOUVERSION_LIVE=1` and the key file in `YOUVERSION_ENV_FILE` (else skipped naming E10-T04): John 3:16, Psalm 3 and a range across a chapter's end in NIV (111) and НРП (143); shape only (verse 0 in NIV's Psalm 3, НРП's numbering `rsc` with the Romans correction, non-empty text), and every one of the 66 book names parsed back to its book by `BookNames`; nothing printed or saved.
- [x] `OnlineProviders.swift` is made here: `OnlineProviders.all` is `[YouVersion()]`.
- [x] The system doc describes the provider; no copyright holder's name or Bible text in the diff.

## Sub-tickets

- [x] The adapter and its decoding tests.
- [x] The fixture, the contract, the live tests; the docs.

## Notes

- **The listing has no notice.** The live listing (`GET /v1/bibles?language_ranges[]=…`) answers `copyright` and `promotional_content` as null for NIV and НРП; only `GET /v1/bibles/{id}` has them. The adapter reads them from the listing as the design says, so an online translation's `attribution` is nil today. The interface has no call for one Bible's details, so the fix is a design change (for example a details call, or the index carrying the notice); the live test `eachBibleHasItsCopyrightNotice` records it as a known issue and will report when it's fixed. The fixture still serves the notice in the listing, as the research recorded the shape.
- **Names outside the adapter.** The transport's guard reads `YOUVERSION_LIVE` (the live tests' switch, from E10-T02) and a few doc comments use YouVersion as their example; no Bible ID or configuration is outside `Providers/YouVersion.swift`.
- **Live run, 2026-12-10:** every shape check passed in NIV and НРП, all 66 names in each parse back; about ten requests a run.
- **Malformed HTML** (a stray `&`, an unclosed tag) is `unreadable`; the research found none.
- **Language tags, live:** `language_tag` is `en` for 111 and `ru` for 143 (two letters, no region); the adapter passes it on as given, and normalizing is the library's (E10-T08).
- **Verse counts:** a numbered chapter whose `verses` is empty or missing makes the book's `verseCounts` nil, so the library counts from the fetched text rather than taking 0.
- **One URL per call:** every call differs by its URL; only `authorize` adds a header (the key), so the cache, keyed by URL, never mixes two answers.
- **Classes seen in the recordings** (NIV and НРП: PSA.3, PSA.119, SNG.1, MAT.17, MRK.16, headings on and off): `p`, `q1`, `q2`, `d`, `iex`, `it`, `nd`, `wj`, `add`, `yv-v`, `yv-vlbl`. `iex` is NIV's manuscript note (a block between Mark 16:8 and 16:9) and would have ended verse 8, so it is silent, with the USFM editorial and label classes none of the recordings has (`qa`, `sp`, `ms`, `ms1`, `ms2`, `mr`, `r`, `sr`, `cl`, `cd`); `it` keeps its words.
