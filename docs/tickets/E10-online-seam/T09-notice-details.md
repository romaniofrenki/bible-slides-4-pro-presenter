---
status: in-progress
depends_on: [E10-T04]
---

# E10-T09: The copyright notice from a translation's details

An online translation carries the copyright notice its service gives, even when the service's listing leaves it out, so the copyright slide is never empty for a translation that has one.

Covers: — (SRC-11: "the copyright notice the service gives goes with the text")

## Acceptance

- [ ] A provider may give one more call, a translation's details (`OnlineCall<OnlineListing>`); a provider whose listing already holds everything gives none, and the three existing test providers change nowhere.
- [ ] When the provider gives it, `OnlineLibrary.load` makes the details call and the index call, not the listing; the translation's attribution, name and language come from the details. Without it, `load` works as today. Tested over `FakeTransport`: a notice only in the details reaches `OnlineTranslation`'s attribution; a 403 on the details is `notAvailable`; the cache and the cool-down apply as to every call.
- [ ] `ProviderContract` checks the details call when there is one: same translation as listed, notice kept.
- [ ] YouVersion gives it (`GET /v1/bibles/{id}`: `copyright`, else `promotional_content`, as plain text); its fixture serves it; its live test of the notice passes for NIV and НРП (no known issue left).
- [ ] The design's adapter interface, `docs/system/online-sources.md` and the research note's correction say so.

## Sub-tickets

- [ ] The optional call, the library's load, the contract; YouVersion's details, its fixture and live test; the docs.

## Notes

- Found in E10-T04: YouVersion's listing sends `copyright` and `promotional_content` as null, even when asked for them by `fields[]`; only `GET /v1/bibles/{id}` has them (checked 2026-12-10).
