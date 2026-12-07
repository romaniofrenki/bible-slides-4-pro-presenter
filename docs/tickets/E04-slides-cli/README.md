# E04: Slides and the command line

Style and measure the text, plan the slides, compose the deck, and wire it all into a command-line tool: a list in, a `.pro` file out, in one language.

- **Phase:** [1](../../designs/README.md#phase-1-command-line-one-language-about-56-days).
- **Designs:** [slide splitting](../../designs/slide-splitting.md), [presentation output](../../designs/presentation-output.md), [app](../../designs/app.md).
- **Depends on:** E02, E03.

| Ticket | Goal | Covers | Status |
|---|---|---|---|
| [E04-T01](T01-measurer.md) | The `Measurer` with its TextKit implementation, measuring the styler's drawn string, checked against the oracle | SPL-6 | todo |
| [E04-T02](T02-slide-planner.md) | The slide planner: one verse per slide, join if it fits, break overrides, labels, the reference text modes `slide` and `passage`, verse numbers that can be turned off, and issues per box | SPL-1, SPL-2, OUT-7, OUT-8, OUT-10 | todo |
| [E04-T03](T03-deck-composer-and-job.md) | The deck composer and the job: planned passages into a deck with one group per reference in list order and palette colors, in the single-language layout; one call from list to deck | IN-7, OUT-3, OUT-5, OUT-6 | todo |
| [E04-T04](T04-slides-cli.md) | `slides-cli`: a list file in, a `.pro` file out, with `--break` and colors; refuses output paths inside ProPresenter's folders; prints the deck for regression diffs; a fit-check command and the folder for the Mac mini check (E01-T05) | PL-2 | todo |
| [E04-T05](T05-import-check.md) | The phase 1 import check: the generated files and the steps for the user | — | todo |

## Exit gate

- **Tests:** `swift test` green on `main`.
- **Format:** the CLI turns a sample list into a `.pro` file (RU only) that decodes with `protoc --decode rv.data.Presentation` with 0 unknown fields and has the structure S1 proved.
- **Fit:** 0 mismatches against every oracle split point.
