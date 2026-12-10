---
status: in-progress
depends_on: [E10-T01]
---

# E10-T07: The copyright slide

An exported presentation that uses a translation with a copyright notice ends with one slide holding each translation's notice in its language's verse box.

Covers: — (SRC-11's notice)

## Acceptance

- [x] `Job.Resources.attributionGroup()` as the [design](../../designs/online-sources.md#attribution) says: nil when no source has an attribution; else the group `©` and the short names, no entry, the palette's grey, the list's layout, its slides planned by `SlidePlanner` from one unit per language holding the notice (empty without one), no verse number, no reference, `As Many as Fit`, so a long notice runs on over more slides.
- [x] Tests in one and two languages, with the notice on either side, and a notice longer than its box (more slides, no overflow); made-up notices only.
- [x] A deck with the group appended writes a `.pro` that decodes with `protoc --decode rv.data.Presentation` with 0 unknown fields (made-up notice).
- [x] `docs/system/planning.md` (or `format.md`) describes it.

## Sub-tickets

- [x] `attributionGroup()` and its tests; the format check; the docs.

## Notes

- The planner is fed a `Passage` built inside `attributionGroup()` (private): one unit, verse location 0, the first source's translation as typed-in, no change to the planner. Mode `As Many as Fit` is `SplitMode.joinIfFits`; with one unit it only matters that SPL-5 cuts a long notice.
- The slides' label is `©` (the passage has no reference to label them with); the planner's label is replaced after planning.
- A notice's line breaks are each turned into one space (not collapsed).
