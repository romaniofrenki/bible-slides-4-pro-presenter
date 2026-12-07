# E02: Format: theme in, presentation out

Read the church's theme into the app's own model, and write a `Deck` as a `.pro` file that ProPresenter imports.

- **Phase:** [1](../../designs/README.md#phase-1-command-line-one-language-about-56-days).
- **Designs:** [presentation output](../../designs/presentation-output.md), [app](../../designs/app.md) (modules, data model).
- **Depends on:** E01 (the schema target from E01-T02, the RTF findings from E01-T03).

| Ticket | Goal | Covers | Status |
|---|---|---|---|
| [E02-T01](T01-theme-model-and-reader.md) | The `Theme` model, the `Basic theme` slot preset, and `ProThemeFile` reading a theme file into it | TH-1, TH-2 | done |
| [E02-T02](T02-deck-and-writer.md) | The `Deck` model and `ProPresentationFile` writing it as a `.pro` file | OUT-1, OUT-2, OUT-11 | done |
| [E02-T03](T03-validator-and-version.md) | The validator that checks a written file, and the version stamp with its installed-version check | PL-3 | done |

## Exit gate

- `swift test` is green on `main`.
- A deck built in a test is written to a `.pro` file that decodes with `protoc --decode rv.data.Presentation` against the 22.1 schema with 0 unknown fields, and has the structure S1 proved: groups with names and colors, labels, and slides that are copies of the theme's layouts.
- Nothing outside `ProPresenterFormat` imports the generated schema.

## Gate result

Closed on 2026-12-07; all three checks pass on `main`.

| Check | Result |
|---|---|
| Tests | `swift test`: 295 passed, 0 failed |
| Format | A deck written in a test decodes with `protoc --decode rv.data.Presentation` with 0 unknown fields. Written over the real `Basic theme`, the file matches ProPresenter's own Bible-panel cues field for field (groups with names and colors, labels, slides copied from the layouts), and the styler reproduces ProPresenter's RTF byte for byte on all 254 boxes of the reference files |
| Schema use | Only `ProPresenterFormat` imports the generated schema, plus the test-support target `ProPresenterFixtures`, which is never linked into the app |

Still open, for you: an import of a written file into ProPresenter ([E04-T05](../E04-slides-cli/T05-import-check.md)).
