---
status: todo
depends_on: [E02-T02]
---

# E02-T03: The validator and the version stamp

Check every written file before it is saved, and stamp it with the one target ProPresenter version, warning when the installed ProPresenter differs.

Covers: PL-3

## Acceptance

- [ ] The validator decodes the written bytes again and reports: unknown fields, a cue whose set of field paths differs from the reference cue for its layout, a UUID that isn't unique, and RTF that doesn't parse. Each problem is a typed issue that names the group and slide.
- [ ] The reference field paths are those of ProPresenter's own Bible-panel cues, kept as a committed fixture of paths only (no text).
- [ ] The writer returns no data when the validator finds an issue.
- [ ] `application_info` carries the target version (21.2, its build number, the platform) from one place in `ProPresenterFormat`, and the target version can be read by the executables to show it.
- [ ] The installed ProPresenter's version is read from its app bundle's `Info.plist`, read-only. A different version, or no ProPresenter, gives a warning value, never an error. Tests use made-up bundles in a temporary folder.
- [ ] `docs/system/` describes the validator and the version check.

## Sub-tickets

- [ ] The validator and its field-path fixture.
- [ ] The version stamp and the installed-version check.
- [ ] The `system/` doc and the scope's `where` column.

## Notes
