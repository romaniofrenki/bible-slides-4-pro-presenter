---
status: todo
depends_on: [E02-T02]
---

# E02-T03: The validator and the version stamp

Check every written file before it is saved, and stamp it with the one target ProPresenter version, warning when the installed ProPresenter differs.

Covers: PL-3

## Acceptance

- [ ] The validator decodes the written bytes again and reports: unknown fields, a cue whose wrapper (cue, action, label, slide) has a different set of field paths than ProPresenter's own Bible-panel cues, a slide whose elements differ from the layout they were copied from in more than UUIDs, text and frames, a UUID that isn't unique, and RTF that doesn't parse. Each problem is a typed issue that names the group and slide.
- [ ] The wrapper's reference field paths are kept as a committed fixture of paths only (no text). Slides are compared with the theme file passed in, so a theme other than `Basic theme` passes.
- [ ] The writer returns no data when the validator finds an issue.
- [ ] `application_info` carries the target version (21.2, its build number, the platform) from one place in `ProPresenterFormat`, and the target version can be read by the executables to show it.
- [ ] The installed ProPresenter is found by its bundle identifier in the folders given (default: the Mac's application folders), and its version is read from the bundle's `Info.plist`, read-only. A different version, or no ProPresenter, gives a warning value, never an error. Tests use made-up bundles in a temporary folder.
- [ ] `docs/system/` describes the validator and the version check.

## Sub-tickets

- [ ] The validator and its field-path fixture.
- [ ] The version stamp and the installed-version check.
- [ ] The `system/` doc and the scope's `where` column.

## Notes
