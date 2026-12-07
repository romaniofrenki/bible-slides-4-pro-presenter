# Format

`ProPresenterFormat` is the one module that knows ProPresenter's file format ([0005](../decisions/0005-domain-model-and-one-format-module.md)). It uses the generated types of [schema](schema.md) directly and gives the rest of the app the model of [model](model.md). Today it reads themes.

## Reading a theme (`ProThemeFile`)

```swift
let file = try ProThemeFile(contentsOf: url)   // or ProThemeFile(data:)
file.theme                                      // a SlidesCore Theme
```

- **What it reads:** a theme's `Theme` file, an `rv.data.Template.Document`. It reads bytes it is given; it never writes anywhere.
- **Layouts:** one `Layout` per theme slide, in the file's order: the slide's name, its base slide's UUID and size.
- **Boxes:** one `Box` per element that has text, in the element order. Shapes and images without text are skipped.
- **Style:** from the element's text:
  - font name and size, the solid text fill as the color, kerning and capitalization from its `attributes`;
  - alignment, line height multiple, line spacing, paragraph spacing before and after (`paragraph_spacing`) and default tab interval from `attributes.paragraph_style`;
  - vertical alignment, margins and scale behavior from the text itself.
- **Shrinking:** `shrinksTextToFit` is true for `SCALE_FONT_DOWN` and `SCALE_FONT_UP_DOWN` only ([model](model.md#theme-sourcesslidescoretheme)).
- **Mapping choices:** `ALIGNMENT_NATURAL` reads as left (both write the same RTF). A text fill that isn't solid (gradient, cut-out, media) reads as white, ProPresenter's default text color. An enum value the schema doesn't know reads as the default (left, top, no capitalization).
- **The decoded file is kept** inside the module, because the writer copies the theme's layout slides from it.

### Not a theme

`ProThemeFile(data:)` throws `ProThemeFileError.notATheme(reason)`, with a reason in words for the user, when:

- the bytes don't decode as a theme document (random bytes, most other files);
- the document has no theme slides (empty data decodes as an empty document);
- a slide has no base slide with a UUID. Another ProPresenter file, such as a presentation, can decode as a theme without an error, but whatever lands in its slides is bytes of other fields, with no base slide.

Unknown fields don't make a file "not a theme": a theme saved by a newer ProPresenter may carry some, and they are kept.

`ProThemeFile(contentsOf:)` passes on the file system's error when the file can't be read.

## Fixtures (`ProPresenterFixtures`)

`BasicThemeFixture` builds a look-alike of the church's `Basic theme` in code: the layouts `BibleVerses Regular` and `BibleVerses Double Lang` with the frames, font sizes and alignments of the real theme (the box table in the [format note](../research/2026-12-07-pro-file-format.md#text-boxes-in-basic-themetheme-212-16-theme-slides)), `HelveticaNeue`, white, margins 0, scale behavior none, line height multiple 1, default tab interval 84. Each box carries placeholder RTF and an original-font custom attribute, as the real boxes do. The ids are made up and the placeholder words are our own: nothing is copied from the user's file, so tests run anywhere. Only tests depend on this target.

`TestSupport` (no dependencies, used by every test target) has `LocalFiles.url(env:default:)`: tests find gitignored local data through an environment variable or a path relative to the main checkout, also when they run in a worktree, so no machine's absolute path goes into the repo.

## Tests

`Tests/ProPresenterFormatTests/ProThemeFileTests.swift`:

- on the fixture: layouts, box geometry and style, paragraph spacing, kerning, capitalization and margins, both built-in presets, elements without text, unnamed boxes, every scale behavior, an unknown top-level field (still a theme), reading from disk;
- rejected input: empty data, random bytes, a slide without a UUID, and a presentation built in code (also one whose name decodes as a theme slide);
- the real `Basic theme` file, read-only, from `THEME_FILE` or `~/Documents/ProPresenter/Themes/Basic theme/Theme`. It checks both presets and the `bibleVerse` box, and skips with a reason when the file isn't there.
