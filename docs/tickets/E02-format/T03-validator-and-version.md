---
status: done
depends_on: [E02-T02]
pr: 15
---

# E02-T03: The validator and the version stamp

Check every written file before it is saved, and stamp it with the one target ProPresenter version, warning when the installed ProPresenter differs.

Covers: PL-3

## Acceptance

- [x] The validator decodes the written bytes again and reports: unknown fields, a cue whose wrapper (cue, action, label, slide) has a different set of field paths than ProPresenter's own Bible-panel cues, a slide whose elements differ from the layout they were copied from in more than UUIDs, text and frames, a UUID that isn't unique, and RTF that doesn't parse. Each problem is a typed issue that names the group and slide.
- [x] The wrapper's reference field paths are kept as a committed fixture of paths only (no text). Slides are compared with the theme file passed in, so a theme other than `Basic theme` passes.
- [x] The writer returns no data when the validator finds an issue.
- [x] `application_info` carries the target version (21.2, its build number, the platform) from one place in `ProPresenterFormat`, and the target version can be read by the executables to show it.
- [x] The installed ProPresenter is found by its bundle identifier in the folders given (default: the Mac's application folders), and its version is read from the bundle's `Info.plist`, read-only. A different version, or no ProPresenter, gives a warning value, never an error. Tests use made-up bundles in a temporary folder.
- [x] `docs/system/` describes the validator and the version check.

## Sub-tickets

- [x] The validator and its field-path fixture.
- [x] The version stamp and the installed-version check.
- [x] The `system/` doc and the scope's `where` column.

## Notes

- **Where the issues point:** `ProPresentationFile.issues(in:themeFile:)` returns `ProPresentationIssue`s with a kind, the group name and the slide number within the group; the writer throws `ProPresentationFileError.invalid(issues)` ([format](../../system/format.md#checking-a-presentation-issuesinthemefile)).
- **The reference shape** is 16 required field paths (`BibleCueShape`), checked against all 55 cues of the Bible-panel groups in the user's presentation by a test that runs only where that file is (`ORACLE_SOURCE`); the whole file also validates over the real `Basic theme`. The label's text is optional (an empty label writes none), and so is a label color; no cue ProPresenter made has a color, so that allowance is untested against ProPresenter.
- **Unknown fields** are reported outside slides only. Inside a slide they must be exactly the theme's, through the layout comparison, so a theme saved by a newer ProPresenter still exports.
- **Cue references** (`cueReference`): a listed cue that doesn't exist, a cue listed twice, a cue no group lists.
- **Normalizing a slide** blanks every UUID by which elements refer to each other, from the same list the writer relinks with, so the check can't miss a reference the writer changes.
- **The real install** is in `~/Applications` on the development Mac, not `/Applications`; both are searched. The gated test read 21.2, build 352452646, and the check matched.
- **Not built here:** showing the version and the warning in the app (the app epic). A deck with no groups writes and validates with no issues.
