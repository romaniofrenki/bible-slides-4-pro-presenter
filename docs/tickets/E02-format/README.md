# E02: Format: theme in, presentation out

Read the church's theme into the app's own model, and write a `Deck` as a `.pro` file that ProPresenter imports.

- **Phase:** [1](../../designs/README.md#phase-1-command-line-one-language-about-56-days).
- **Designs:** [presentation output](../../designs/presentation-output.md), [app](../../designs/app.md) (modules, data model).
- **Depends on:** E01 (the schema target from E01-T02, the RTF findings from E01-T03).

| Ticket | Goal | Covers | Status |
|---|---|---|---|
| [E02-T01](T01-theme-model-and-reader.md) | The `Theme` model, the `Basic theme` slot preset, and `ProThemeFile` reading a theme file into it | TH-1, TH-2 | todo |
| [E02-T02](T02-deck-and-writer.md) | The `Deck` model and `ProPresentationFile` writing it as a `.pro` file | OUT-1, OUT-2, OUT-11 | todo |
| [E02-T03](T03-validator-and-version.md) | The validator that checks a written file, and the version stamp with its installed-version check | PL-3 | todo |

## Exit gate

- `swift test` is green on `main`.
- A deck built in a test is written to a `.pro` file that decodes with `protoc --decode rv.data.Presentation` against the 22.1 schema with 0 unknown fields, and has the structure S1 proved: groups with names and colors, labels, and slides that are copies of the theme's layouts.
- Nothing outside `ProPresenterFormat` imports the generated schema.
