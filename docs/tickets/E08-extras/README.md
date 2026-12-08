# E08: Extras

More sources of verse text, and the translation name on the slide.

- **Phase:** [4](../../designs/README.md#phase-4-extras).
- **Designs:** [references and verses](../../designs/references-and-verses.md#more-sources-src-4-src-5), [presentation output](../../designs/presentation-output.md#text-on-a-slide), [app](../../designs/app.md#the-translations-sheet-src-4-src-5).
- **Depends on:** E07.

| Ticket | Goal | Covers | Status |
|---|---|---|---|
| [E08-T01](T01-propresenter-bibles.md) | Read the Bibles installed in ProPresenter (the ZIP + SQLite format) from copies, offer them in the pickers, and the Translations sheet | SRC-4 | todo |
| [E08-T02](T02-supplied-file.md) | Add a translation from a file the user supplies: the app's JSON or a USFM archive, kept in the app's own folder | SRC-5 | todo |
| [E08-T03](T03-translation-name.md) | The translation name in the reference box, as an option; the folder for the final check | OUT-13 | todo |
| [E08-T04](T04-final-check.md) | The final check for the user: the Mac mini, every import, the look on screen | — | needs-user |

The order is T01, T02, T03. T01 makes the `BibleSources` target and the Translations sheet that T02 adds to. T03's core part can be built beside them, but it adds to the inspector and the command-line tool as they do, and its folder for the final check uses both new sources, so it is merged last. T04 waits for all three.

## Exit gate

- **Tests:** `swift test` green on `main`.
- **Format, fit and app:** every earlier gate passes once more on `main`.
