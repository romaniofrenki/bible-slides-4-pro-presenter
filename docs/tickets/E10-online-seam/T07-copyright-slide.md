---
status: in-progress
depends_on: [E10-T01]
---

# E10-T07: The copyright slide

An exported presentation that uses a translation with a copyright notice ends with one slide holding each translation's notice in its language's verse box.

Covers: — (SRC-11's notice)

## Acceptance

- [ ] `Job.Resources.attributionGroup()` as the [design](../../designs/online-sources.md#attribution) says: nil when no source has an attribution; else the group `©` and the short names, no entry, the palette's grey, the list's layout, its slides planned by `SlidePlanner` from one unit per language holding the notice (empty without one), no verse number, no reference, `As Many as Fit`, so a long notice runs on over more slides.
- [ ] Tests in one and two languages, with the notice on either side, and a notice longer than its box (more slides, no overflow); made-up notices only.
- [ ] A deck with the group appended writes a `.pro` that decodes with `protoc --decode rv.data.Presentation` with 0 unknown fields (made-up notice).
- [ ] `docs/system/planning.md` (or `format.md`) describes it.

## Sub-tickets

- [ ] `attributionGroup()` and its tests; the format check; the docs.

## Notes
