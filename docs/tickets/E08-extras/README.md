# E08: Extras

More sources of verse text, and the translation name on the slide.

- **Phase:** [4](../../designs/README.md#phase-4-extras).
- **Designs:** [references and verses](../../designs/references-and-verses.md#more-sources-src-4-src-5), [presentation output](../../designs/presentation-output.md#text-on-a-slide), [app](../../system/app.md#the-translations-sheet-src-4-src-5).
- **Depends on:** E07.

| Ticket | Goal | Covers | Status |
|---|---|---|---|
| [E08-T01](T01-propresenter-bibles.md) | Read the Bibles installed in ProPresenter (the ZIP + SQLite format) through copies: the reader, the catalog, the command-line tool's paths | SRC-4 | done |
| [E08-T02](T02-supplied-file.md) | Add a translation from a file the user supplies: the app's JSON or a USFM archive, kept in the app's own folder | SRC-5 | done |
| [E08-T03](T03-translations-sheet.md) | The Translations sheet and the pickers' three groups: the screen for the two new sources | — | done |
| [E08-T04](T04-translation-name.md) | The translation name in the reference box, as an option; the folder for the final check | OUT-13 | done |
| [E08-T05](T05-final-check.md) | The final check for the user: the Mac mini, every import, the look on screen | — | needs-user |

The order is T01, T02, T03, T04. T01 makes the `BibleSources` target and the catalog that T02 adds the imported group to. T03 puts both on the screen. T04's core part could be built beside them, but it adds to the inspector and the command-line tool as T03 and T01 do, and its folder for the final check uses both new sources, so it is merged last. T05 waits for all four.

## Exit gate

- **Tests:** `swift test` green on `main`.
- **Format, fit and app:** every earlier gate passes once more on `main`.

## Gate result

Closed on 2026-12-08; all checks pass on `main`, except the one that is yours (E08-T05).

| Check | Result |
|---|---|
| Tests | `swift test`: 1608 passed, 0 failed; 3 skipped by design: the table printer (needs `PIN_TABLE=1`), the count of the installed RST (needs `PROPRESENTER_RVBIBLE`, a copy of the installed `rst-ru.rvbible`) and the made-up Bibles' writer (runs only inside `Scripts/check-app.sh`) |
| Format | `slides-cli make` over the Basic theme for RU, RU + EN, and RU + EN with `--translation-name`: each 5 groups, 9 slides, decoded with `protoc --decode rv.data.Presentation` with 0 unknown fields |
| Fit | `slides-cli fit-check`: 19 split points, 0 mismatches |
| App | `Scripts/check-app.sh`: builds, is signed, launches directly and through LaunchServices; the picture regions are checked; 94 pictures each run (light and dark) |

The UI review of the Translations sheet scored 14/20 and found 2 must-fix and 5 should-fix points; they were fixed in PR #54, with the translation fixes. The file you supply, the sheet and the translation name came in PRs #47, #52 and #53.

Still open, for you: [E08-T05](T05-final-check.md). The hand checks of this epic are at the end of `local/out/for-user/app-check/CHECKLIST.md`; the Bibles check is in `local/out/for-user/phase-4/`.
