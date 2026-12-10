---
status: done
pr: 68
---

# E10-T01: Fetching verse sources in the core

A verse source can know its books now and fetch its text later: before a job is built, the text it will read is fetched, and the planner, the passage builder and numbering stay as they are.

Covers: — (the core's part of SRC-11)

## Acceptance

- [x] `FetchingVerseSource`, `Job.withText`, `TextFetchError`, `TransientError`, `Explanation.isTransient` and `VerseSource.hasVerse(at:)` (default `text(at:) != nil`) exist in SlidesCore as the [design](../../designs/online-sources.md#the-tension-and-the-answer-index-now-text-per-job) says; nothing in SlidesCore imports a network framework.
- [x] `Job.withText` with an in-memory fetching source asks for exactly the verses `build` reads: one verse, a range, a range to a chapter's end, a whole chapter, a range across chapters, a Psalm's verse 0, a missing verse, a reference mapped into a second translation of another scheme, and a typed-in translation that isn't shown. Tests check the recorded sets.
- [x] A translation both shown and typed in is fetched once, with both sets; non-fetching sources come back as the same values.
- [x] A failing fetch throws `TextFetchError` naming its translation, with the underlying error's sentence; `isTransient` sees through it to the underlying error.
- [x] A job built over `withText`'s result equals one built over the whole translation, for a list mixing all the cases above, in one and two languages.
- [x] `TranslationInfo.attribution` (optional) exists; the bundled files' bytes are unchanged (the existing byte tests pass).
- [x] Every existing test passes unchanged; `docs/system/translations.md` and `planning.md` describe the additions.

## Sub-tickets

- [x] `TranslationInfo.attribution`, `TransientError`, `FetchingVerseSource`.
- [x] The recording stand-in and `Job.withText`, with its tests.
- [x] The system docs.

## Notes

- **The stand-in records only verses inside the index** (each chapter's verse 0, and 1 up to its count, gaps included): a verse beyond it is answered nil as the fetched source would, so no chapter that doesn't exist is fetched.
- **The first failure is the first in order** (shown sources, then the typed-in one), not the first in time, so the error named is deterministic. Each fetch runs in its own unstructured task, awaited in that order, so a failure cancels none of the others.
- **Every fetching source is fetched, even for an empty set** (a list with nothing to read), so the result always holds fetched sources in their places.
- **Translations are matched by ID**: a shown and a typed-in source with the same ID are one translation, the first given standing for both.
- `Job.read` lost `private` so `withText` reads the list through it; `build` is unchanged.
- The in-memory fetching source in the tests keeps only the verses asked, not whole chapters, so the equality test is stricter than a real fetch.
- A test checks that no file of `Sources/SlidesCore` names `import Network`, `import CFNetwork`, `URLSession` or `URLRequest`.
