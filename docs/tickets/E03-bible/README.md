# E03: Bible: references and verse text

Turn a pasted list into references, and references into verse text from the bundled Synodal translation.

- **Phase:** [1](../../designs/README.md#phase-1-command-line-one-language-about-56-days).
- **Designs:** [references and verses](../../designs/references-and-verses.md).
- **Depends on:** E01 (the package from E01-T02, the data findings from E01-T04), and E02-T01 for the `SlidesCore` target. Otherwise independent of E02.

| Ticket | Goal | Covers | Status |
|---|---|---|---|
| [E03-T01](T01-books-and-names.md) | The 66 books and the table of book names and short forms (RU, UK, EN), with exact matching and the fixed table for ambiguous short forms | IN-4 | done |
| [E03-T02](T02-reference-parser.md) | The reference parser: a pasted list (lines, `;`) into entries with single verses and ranges, each with its outcome | IN-1, IN-2 | done |
| [E03-T03](T03-bundled-synodal.md) | The bundled Synodal translation: the USFM reader, the text cleaner, the data file built from them, and the `VerseSource` that serves it offline | SRC-2, SRC-6, SRC-8 | done |
| [E03-T04](T04-passages.md) | Passages: a reference and a verse source give a passage (verse units, typed errors for chapters and verses that don't exist) that formats its own reference text in the translation's book names | SRC-7 | done |

## Exit gate

- `swift test` is green on `main`.
- A sample list of references parses, and each reference returns its verses from the bundled Synodal data with the translation's book name.
- The bundled Synodal data holds every word of its source: the words of each book, in order, equal those of the eBible USFM files apart from the listed single-place corrections, and a rebuild from those files gives the committed bytes (both run where the download is present).
- No network access is needed at run time.

## Gate result

Closed on 2026-12-07; all checks pass on `main`.

| Check | Result |
|---|---|
| Tests | `swift test`: 295 passed, 0 failed |
| List to verses | A sample list parses, and each reference returns its verses from the bundled Synodal with the translation's book name (`Иоанна 3:16-17`, `Притчи 9:1-6`, `Псалом 22:1-6`, …) |
| The bundled text | Every word of each of the 66 eBible files is in the data, in order, apart from 30 listed single-place corrections (28 of them Latin look-alike letters inside Russian words); a rebuild from the files gives the committed bytes. 31,169 verses and 80 Psalm titles |
| Offline | No networking code in the core or the tool |

Still open, for you: which edition of the Synodal to bundle ([E01-T06](../E01-spikes/T06-synodal-edition.md)).
