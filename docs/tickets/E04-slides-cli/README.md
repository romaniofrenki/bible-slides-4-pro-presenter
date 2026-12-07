# E04: Slides and the command line

Style and measure the text, plan the slides, compose the deck, and wire it all into a command-line tool: a list in, a `.pro` file out, in one language.

- **Phase:** [1](../../designs/README.md#phase-1-command-line-one-language-about-56-days).
- **Designs:** [slide splitting](../../designs/slide-splitting.md), [presentation output](../../designs/presentation-output.md), [app](../../designs/app.md).
- **Depends on:** E02, E03.

| Ticket | Goal | Covers | Status |
|---|---|---|---|
| [E04-T01](T01-measurer.md) | The `Measurer` with its TextKit implementation, measuring the styler's drawn string, checked against the oracle | SPL-6 | done |
| [E04-T02](T02-slide-planner.md) | The slide planner: one verse per slide, join if it fits, break overrides, labels, the reference text modes `slide` and `passage`, verse numbers that can be turned off, and issues per box | SPL-1, SPL-2, OUT-7, OUT-8, OUT-10 | done |
| [E04-T03](T03-job.md) | The job: the list's entries with lasting IDs, and one call from the list to the deck, with one group per entry in list order, palette colors, and the single-language layout | IN-7, OUT-3, OUT-5, OUT-6 | done |
| [E04-T04](T04-slides-cli.md) | `slides-cli`: a list file in, a `.pro` file out, with `--break` and colors; refuses output paths inside ProPresenter's folders; prints the deck for regression diffs; a fit-check command and the folder for the Mac mini check (E01-T05) | PL-2 | done |
| [E04-T05](T05-import-check.md) | The phase 1 import check: the generated files and the steps for the user | — | needs-user |

## Exit gate

- **Tests:** `swift test` green on `main`.
- **Format:** the CLI turns a sample list into a `.pro` file (RU only) that decodes with `protoc --decode rv.data.Presentation` with 0 unknown fields and has the structure S1 proved.
- **Fit:** 0 mismatches against every oracle split point.

## Gate result

Closed on 2026-12-07; all three checks pass on `main`. This closes phase 1.

| Check | Result |
|---|---|
| Tests | `swift test`: 426 passed, 0 failed |
| Format | `slides-cli make` turned a sample list of six references into `phase-1-ru.pro` over the church's real theme: 6 groups, 12 slides. It decodes with `protoc --decode rv.data.Presentation` with 0 unknown fields, stamped 21.2, with the groups, colors and labels the tool's report names |
| Fit | `slides-cli fit-check`: 19 split points, 0 mismatches against ProPresenter's own slides |

Still open, for you:
- the import of `local/out/for-user/phase-1/phase-1-ru.pro` into ProPresenter ([E04-T05](T05-import-check.md));
- the fit check on the Mac mini, with the folder `local/out/for-user/fit-check/` ([E01-T05](../E01-spikes/T05-mac-mini-fit-check.md)).

One slide of the sample is flagged on purpose: `Есфирь 8:9` is too long for the box and overflows until long verses are split (SPL-5, the next epic).
