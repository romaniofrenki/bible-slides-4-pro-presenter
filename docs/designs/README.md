# Designs

Parts of the app that are not built yet, and the roadmap for building them. Once a design is built, it moves into `system/` and is deleted here ([rules](../README.md#designs)). What each requirement means is in the [scope](../product/scope.md); IDs below point there.

| Design | Covers |
|---|---|
| [app.md](app.md) | Modules, data flow and data model, the screens, packaging |
| [references-and-verses.md](references-and-verses.md) | Reading the pasted list, verse text, translations, verse numbering |
| [slide-splitting.md](slide-splitting.md) | The splitting modes and the "fits in the box" check |
| [presentation-output.md](presentation-output.md) | Writing the `.pro` file: theme layouts, groups, colors, labels, references |
| [online-sources.md](online-sources.md) | Verse text from an online Bible service (YouVersion first) behind a swappable provider adapter |
| [hand-test-notes.md](hand-test-notes.md) | The user's hand-test notes: the `Add` button, editing and deleting entries, what an issue is, the typed-in picker, the fill mode |
| [new-look.md](new-look.md) | The new look, mockup 11b: a dark ProPresenter companion with rounded controls and ProPresenter-like group colors |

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

- **Manual splitting:** SPL-4 with PRV-3, plus SPL-7 (SPL-3 was removed).
- **Editing the list:** IN-8.
- **Book names:** IN-3.
- **References:** OUT-9.
- **Themes:** TH-3, TH-4.

### Phase 4: extras

- **More sources:** SRC-4 (reading ProPresenter's installed Bibles in the older ZIP + SQLite format, through copies; the route to the New Russian Translation), SRC-5 (a translation from a file you supply: the app's own JSON or a USFM archive), both on the Translations sheet.
- **References:** OUT-13 (the translation's short name in parentheses after the reference, an option in the app and the tool).
- **The final check:** the Mac mini, every import and the look on screen, by you (E08-T05).

### Phase 5: hand-test notes

What your first hand test of the app asked for ([design](hand-test-notes.md)).

- **Slides:** SPL-8, the fill mode.
- **The Review list:** an `Add` button (extends IN-8); editing and deleting from the row's context menu and the `Entry` menu (extends IN-6, IN-8).
- **The typed-in choice:** the picker of the translation the list is typed in moves to the add field's bar (extends IN-9).
- **Issues:** the count, `Next Issue` and the Export sheet cover the same issues (extends PRV-2, IN-6).

### Phase 6: online sources

Modern translations under copyright from an online Bible service ([design](online-sources.md), [0007](../decisions/0007-online-verse-sources.md)). Built: [epic E11](../tickets/E11-online-app/README.md); the design stays until you decide to delete it.

- **The seam and YouVersion:** SRC-11 (the online source, YouVersion first: NIV and НРП; NLT isn't on the service), SRC-12 (another service by its adapter alone, proved by a test-only second provider).
- **The app and the tool:** the online group and the key on the Translations sheet, online IDs in `slides-cli make`, the copyright slide at export.

### After the first version: the new look

The look you chose, mockup 11b ([design](new-look.md)): dark always, a library column, a grid with ProPresenter's label bars and group headers, the selected slide large over the Inspector, a status bar, and ProPresenter-like group colors in the app and the file. Built as [epic E13](../tickets/E13-new-look/README.md).

## Building it in one run

The whole scope is `now`, and the goal is to build it in one autonomous run. The run breaks these phases into epics and tickets on the [board](../tickets/README.md). The phases above are that run's order: each phase ends at a gate (tests, the fit check against ProPresenter's own splits, the `.pro` validator), and a later phase starts only after the earlier gate passes.

What stays manual:
- **After the run:** importing the results into ProPresenter, a visual check, the Mac mini check, and the choice of Synodal edition. Each is a `needs-user` ticket on the [board](../tickets/README.md).

Phase 0 is closed ([results](../tickets/E01-spikes/README.md#gate-result)). S2 closed on its fallback, and S5 on a decision: the bundled Synodal is eBible's edition, which differs from the one ProPresenter shows.

Phase 1 is closed ([results](../tickets/E04-slides-cli/README.md#gate-result)). Of phase 2, the two languages, the long verses and the reference box under the text are built ([results](../tickets/E05-two-languages/README.md#gate-result)); the app (phase 2) and the control around it (phase 3) are built too ([app check gate](../tickets/E06-app/README.md#gate-result), [control gate](../tickets/E07-control/README.md#gate-result)); only the app check by hand, E06-T07, is waiting for you. Phase 4 is built too, with the sources (SRC-4, SRC-5) and the translation name (OUT-13) ([gate](../tickets/E08-extras/README.md#gate-result)); only the final check by hand, E08-T05, is waiting for you. Phase 5, your hand-test notes, is built too ([gate](../tickets/E09-hand-test-notes/README.md#gate-result)); the hand checks 62 to 69 and the fill mode's import check are waiting for you. Phase 6, the online sources, is built too (the tool, the app's plans, the copyright slide, the Translations sheet's online group); only your checks, E11-T05, are waiting for you.
