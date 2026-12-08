# E08: Extras

More sources of verse text, and the translation name on the slide.

- **Phase:** [4](../../designs/README.md#phase-4-extras).
- **Designs:** [references and verses](../../designs/references-and-verses.md#more-sources-src-4-src-5), [presentation output](../../designs/presentation-output.md#text-on-a-slide), [app](../../designs/app.md#the-translations-sheet-src-4-src-5).
- **Depends on:** E07.

| Ticket | Goal | Covers | Status |
|---|---|---|---|
| [E08-T01](T01-propresenter-bibles.md) | Read the Bibles installed in ProPresenter (the ZIP + SQLite format) through copies: the reader, the catalog, the command-line tool's paths | SRC-4 | todo |
| [E08-T02](T02-supplied-file.md) | Add a translation from a file the user supplies: the app's JSON or a USFM archive, kept in the app's own folder | SRC-5 | todo |
| [E08-T03](T03-translations-sheet.md) | The Translations sheet and the pickers' three groups: the screen for the two new sources | — | todo |
| [E08-T04](T04-translation-name.md) | The translation name in the reference box, as an option; the folder for the final check | OUT-13 | todo |
| [E08-T05](T05-final-check.md) | The final check for the user: the Mac mini, every import, the look on screen | — | needs-user |

The order is T01, T02, T03, T04. T01 makes the `BibleSources` target and the catalog that T02 adds the imported group to. T03 puts both on the screen. T04's core part could be built beside them, but it adds to the inspector and the command-line tool as T03 and T01 do, and its folder for the final check uses both new sources, so it is merged last. T05 waits for all four.

## Exit gate

- **Tests:** `swift test` green on `main`.
- **Format, fit and app:** every earlier gate passes once more on `main`.
