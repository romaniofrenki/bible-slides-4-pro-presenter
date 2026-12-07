# E03: Bible: references and verse text

Turn a pasted list into references, and references into verse text from the bundled Synodal translation.

- **Phase:** [1](../../designs/README.md#phase-1-command-line-one-language-about-56-days).
- **Designs:** [references and verses](../../designs/references-and-verses.md).
- **Depends on:** E01 (the package from E01-T02, the data findings from E01-T04), and E02-T01 for the `SlidesCore` target. Otherwise independent of E02.

| Ticket | Goal | Covers | Status |
|---|---|---|---|
| [E03-T01](T01-books-and-names.md) | The 66 books and the table of book names and short forms (RU, UK, EN), with exact matching and the fixed table for ambiguous short forms | IN-4 | todo |
| [E03-T02](T02-reference-parser.md) | The reference parser: a pasted list (lines, `;`) into entries with single verses and ranges, each with its outcome | IN-1, IN-2 | todo |
| [E03-T03](T03-bundled-synodal.md) | The bundled Synodal translation: the USFM reader, the text cleaner, the data file built from them, and the `VerseSource` that serves it offline | SRC-2, SRC-6, SRC-8 | todo |
| [E03-T04](T04-passages.md) | Passages: a reference and a verse source give a passage (verse units, typed errors for chapters and verses that don't exist) that formats its own reference text in the translation's book names | SRC-7 | todo |

## Exit gate

- `swift test` is green on `main`.
- A sample list of references parses, and each reference returns its verses from the bundled Synodal data with the translation's book name.
- The bundled Synodal data holds every word of its source: the words of each book, in order, equal those of the eBible USFM files apart from the listed single-place corrections, and a rebuild from those files gives the committed bytes (both run where the download is present).
- No network access is needed at run time.
