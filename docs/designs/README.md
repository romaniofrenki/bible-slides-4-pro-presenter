# Designs

Parts of the app that are not built yet, and the roadmap for building them. Once a design is built, it moves into `system/` and is deleted here ([rules](../README.md#designs)). What each requirement means is in the [scope](../product/scope.md); IDs below point there.

| Design | Covers |
|---|---|
| [app.md](app.md) | Modules, data flow and data model, the screens, packaging |
| [references-and-verses.md](references-and-verses.md) | Reading the pasted list, verse text, translations, verse numbering |
| [slide-splitting.md](slide-splitting.md) | The splitting modes and the "fits in the box" check |
| [presentation-output.md](presentation-output.md) | Writing the `.pro` file: theme layouts, groups, colors, labels, references |

## Roadmap

Each phase ends with something you can test in ProPresenter. A phase starts only after the previous phase's gate passes. Any `later` row that you move to `now` joins the phase named next to it.

### Phase 0: spikes (about 2–4 days)

These answer the yes/no questions everything else depends on. The code is throwaway and lives in `spikes/`.

| Spike | Question | Who | Pass |
|---|---|---|---|
| S1 Import | Does ProPresenter import a generated `.pro`? Are groups with the same name independent? Does drag-and-drop work? Does it survive a save and reopen? | You, about 5 min | Every check in the [format note](../research/2026-12-07-pro-file-format.md) passes |
| S2 Fit | Does TextKit measurement match where ProPresenter splits? Tested at 90 pt and 75 pt, RU and EN, with verse numbers | You build a reference presentation (about 10 min); a script compares | 0 mismatches at 30+ split points, on the MacBook and on the Mac mini |
| S3 Swift protobuf | Do Swift types decode and re-encode `Test.pro` and the theme byte for byte? | Dev | The output is byte-identical |
| S4 RTF | Does RTF written by `NSAttributedString` look and measure the same as ProPresenter's? | Dev, plus you (as a repeat of S1) | Same look, same height |
| S5 Synodal data | Load the public-domain RST and apply the cleaner | Dev | Test verses match |

**Gate:**
- **If S1 fails,** stop and find out why.
- **If S2 shows mismatches,** add a safety margin and a warning, and treat an exact fit as best effort.

### Phase 1: command line, one language (about 5–6 days)

Paste a list into a text file, get a `.pro` file, and import it.

- **Input:** IN-1, IN-2, IN-4, IN-7.
- **Verse text:** SRC-1 (one translation), SRC-2, SRC-6, SRC-7, SRC-8.
- **Slides:** SPL-1, SPL-2, SPL-6.
- **Output:** OUT-1, OUT-2, OUT-3, OUT-5, OUT-6 (colors from a palette, or one per line), OUT-7, OUT-8, OUT-10, OUT-11.
- **Themes and platform:** TH-1, TH-2, PL-2, PL-3.

### Phase 2: two languages and the app (about 7–9 days)

- **Two languages:** SRC-3, OUT-4, SRC-9, SRC-10, IN-9, and SPL-2 across both boxes.
- **Long verses:** SPL-5.
- **Reference box under the text:** OUT-18.
- **The SwiftUI app:** paste, review (IN-6) with the builder (IN-10), preview (PRV-1, PRV-2), group colors, export.

### Phase 3: control (about 6–8 days)

- **Manual splitting:** SPL-4 with PRV-3, plus SPL-3 and SPL-7.
- **Editing the list:** IN-8.
- **Book names:** IN-3, IN-5 (shown as suggestions in the review step).
- **References:** OUT-9.
- **Themes:** TH-3, TH-4.

### Phase 4: extras

- **Delivery:** OUT-14 and OUT-15, after a spike shows that ProPresenter safely picks up a file written into a throwaway library ([delivery](presentation-output.md#delivery-to-propresenter)).
- **Also:** OUT-12, OUT-13, SRC-4, SRC-5, and anything you move up from the [backlog](../backlog.md).

## Can it all be built at once?

Not in one go. Phase 0 depends on two checks only you can run in ProPresenter, S1 and S2. If either fails, the design of the writer or of the fit check changes, and everything built on top would be redone. Phases 0 and 1 together make one solid stretch of work. After that, each phase is one or two sessions, and you test the result in ProPresenter in between.
