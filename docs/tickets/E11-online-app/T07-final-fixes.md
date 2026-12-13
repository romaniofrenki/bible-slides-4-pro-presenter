---
status: done
pr: 84
depends_on: [E11-T06]
---

# E11-T07: Fixes from the run's final review

The app holds every online service, not only the first, and the docs and tests match what is built.

Covers: — (SRC-12)

## Acceptance

- [x] The Translations sheet shows one `Online` group per service in `OnlineProviders.all` (each with its key, state and rows); tested in the view model with two made-up services.
- [x] A full `swift test` with `YOUVERSION_LIVE=1` sends no request from the transport's own tests.
- [x] `FixedListProvider` compiles without `@testable`, so the swap uses the public interface only; `YouVersionFixture` sits beside its tests.
- [x] One shared place in `OnlineSources` routes `<service>:<id>` to its library for the CLI, the catalog and the app; numbering is derived once.
- [x] Dead paths from the review removed or tested; the system docs and the scope's `Where` describe what's built.
- [x] E11-T05 lists the hand check of the real app's key, plan and export.

## Sub-tickets

- [x] The fixes, their tests, the docs.

## Notes

From `local/run-yv/reviews/final.md`.
- Kept on purpose: `TransientError`'s default `isTransient` and `HTTPCache.count`; tests use both.
- The groups are written by a small recursive view: with a `ForEach` the sheet didn't open scrolled to its group. Two services are tested in the view model; the pictures show one.
