---
status: in-progress
---

# E10-T01: Fetching verse sources in the core

A verse source can know its books now and fetch its text later: before a job is built, the text it will read is fetched, and the planner, the passage builder and numbering stay as they are.

Covers: — (the core's part of SRC-11)

## Acceptance

- [ ] `FetchingVerseSource`, `Job.withText`, `TextFetchError`, `TransientError`, `Explanation.isTransient` and `VerseSource.hasVerse(at:)` (default `text(at:) != nil`) exist in SlidesCore as the [design](../../designs/online-sources.md#the-tension-and-the-answer-index-now-text-per-job) says; nothing in SlidesCore imports a network framework.
- [ ] `Job.withText` with an in-memory fetching source asks for exactly the verses `build` reads: one verse, a range, a range to a chapter's end, a whole chapter, a range across chapters, a Psalm's verse 0, a missing verse, a reference mapped into a second translation of another scheme, and a typed-in translation that isn't shown. Tests check the recorded sets.
- [ ] A translation both shown and typed in is fetched once, with both sets; non-fetching sources come back as the same values.
- [ ] A failing fetch throws `TextFetchError` naming its translation, with the underlying error's sentence; `isTransient` sees through it to the underlying error.
- [ ] A job built over `withText`'s result equals one built over the whole translation, for a list mixing all the cases above, in one and two languages.
- [ ] `TranslationInfo.attribution` (optional) exists; the bundled files' bytes are unchanged (the existing byte tests pass).
- [ ] Every existing test passes unchanged; `docs/system/translations.md` and `planning.md` describe the additions.

## Sub-tickets

- [ ] `TranslationInfo.attribution`, `TransientError`, `FetchingVerseSource`.
- [ ] The recording stand-in and `Job.withText`, with its tests.
- [ ] The system docs.

## Notes
