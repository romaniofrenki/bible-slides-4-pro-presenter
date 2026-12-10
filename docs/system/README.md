# System

How the built app works. The plan for the parts not built yet is in [designs](../designs/README.md).

| Doc | What it covers |
|---|---|
| [model](model.md) | `SlidesCore`: the theme model, slots and slot presets, and how a preset resolves |
| [planning](planning.md) | `SlidesCore/Typesetting` and `SlidesCore/Planning`: `Fit`, the `Measurer` seam, `TextKitMeasurer` and its fit model (SPL-6), the fake measurer, `FitOracle` (ProPresenter's own slides) and the oracle fit test; the slide planner, its input, rules and issues (SPL-1, SPL-2, OUT-7, OUT-8, OUT-10) |
| [format](format.md) | `ProPresenterFormat`: reading a theme file (`ProThemeFile`), what counts as not a theme, the test fixtures |
| [bible](bible.md) | `SlidesCore/Bible`: the 66 books, verse locations, and `BookNames`, the table that finds a book by name (its normalizing, the fixed table, the data file and where it came from); the parser, passages lined up by the typed-in verse, and their reference text |
| [numbering](numbering.md) | The numbering tables (their shape, origin, corrections and notice), `VerseMapper` and its rule in both directions, the edition corrections, and the audit of the bundled Synodal and KJV (SRC-10) |
| [translations](translations.md) | `VerseSource`, the bundled translation files and their format, `TextCleaner`, the bundled Synodal (its source, checksums, numbering) and the tool that builds the files (`TranslationTools`, `build-translation`) |
| [sources](sources.md) | `BibleSources`: the ZIP reader (`ZipArchive`) and its archive rules, ProPresenter's installed Bibles (`RVBibleReader`, read through copies, SRC-4), their cleaner sets and errors; a file you supply (`TranslationImport`, SRC-5); `TranslationCatalog` and the store (numbering choices, imported files) |
| [online sources](online-sources.md) | `OnlineSources`: the adapter interface (`OnlineProvider`), `OnlineError` and which failures may pass, the transport and its no-network guard in tests, `FakeTransport`, the key stores, the memory cache (`HTTPCache`) |
| [schema](schema.md) | `ProPresenterSchema`: the generated protobuf types, how to regenerate them, the `swift-protobuf` pin |
| [cli](cli.md) | `slides-cli` (`SlidesCLI`): `make`, its options, report, printed deck and exit codes; `OutputLocation` and the safety rule (PL-2); `fit-check` and the oracle files; the script that builds the folders for the user's checks |
| [app](app.md) | The app's shell (`BibleSlidesUI`, `BibleSlides`): `AppModel`, its workspace, actions, undo, planning off the main actor, the theme copy (PL-2) and the preferences; the window's skeleton and menus; the `--screenshots` pictures; building and launching `Bible Slides.app` (PL-1) |
