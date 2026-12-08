# E06: The app

The SwiftUI app around the core: paste, review with the builder, preview with group colors, export.

- **Phase:** [2](../../designs/README.md#phase-2-two-languages-and-the-app-about-79-days).
- **Designs:** [app](../../designs/app.md).
- **Depends on:** E05.

| Ticket | Goal | Covers | Status |
|---|---|---|---|
| [E06-T01](T01-app-shell-and-model.md) | The app target and its `.app`, the app's state model tested without the UI, the window's skeleton, and the app writing pictures of its own screens | PL-1 | done |
| [E06-T02](T02-paste.md) | The Paste screen: the text area, the translations, the splitting mode, reading the list | — | done |
| [E06-T03](T03-review.md) | The Review list: one row per entry with how it was read and its status; fixing an entry in place; issues counted and walked through | IN-6 | done |
| [E06-T04](T04-builder.md) | The reference builder: book, chapter and verses from lists that stay open and follow the keyboard; adds or fixes an entry | IN-10 | done |
| [E06-T05](T05-preview.md) | The Preview: slides at their real proportions, grouped, with labels and a color per group; overflow, tight fits and split verses marked | PRV-1, PRV-2 | done |
| [E06-T06](T06-export.md) | The Export sheet: name and folder, what will be written, refusal of ProPresenter's folders, the version check, show in Finder and drag out | — | done |
| [E06-T07](T07-app-check.md) | The app check: the `.app`, the steps and the files for the user | — | needs-user |

The order is T01, T02, T05, T03, T04, T06: the shell and its model, then the Paste screen, then the Preview (the list and its issues need the slides to point at), then the Review list, the builder, and the Export sheet. Each adds one part to the same window and is built after the one before it.

## Exit gate

- **Tests:** `swift test` green on `main`; view models and screen logic are tested without the UI.
- **App:** the `.app` builds and launches; a launch smoke test with a screenshot shows each screen.
- **UI:** each screen has had its UI review, and the critique and polish passes over the whole window are done.

## Gate result

Closed on 2026-12-08 with E07; all checks pass on `main`, except the one that is yours (E06-T07).

| Check | Result |
|---|---|
| Tests | `swift test`: 1511 passed, 0 failed; 2 skipped by design (`printTable` needs `PIN_TABLE=1`; `countsOfTheInstalledRST` needs `PROPRESENTER_RVBIBLE`, see [E08-T01](../E08-extras/T01-propresenter-bibles.md)) |
| Format | `slides-cli make` over the Basic theme, for RU and for RU + EN (`--translation russyn --translation2 kjv`), decoded with `protoc --decode rv.data.Presentation`: 5 groups, 9 slides, 0 unknown fields each |
| Fit | `slides-cli fit-check`: 19 split points, 0 mismatches |
| App | `Scripts/check-app.sh`: the `.app` builds, is signed and launches directly and through LaunchServices; 73 pictures each run |

The UI review of the whole window scored 16/20 with 0 must-fix; its 6 should-fix findings were fixed in PR #50.

Still open, for you:
- the app check, [E06-T07](T07-app-check.md): `local/out/for-user/app-check/CHECKLIST.md` holds the `.app` and the numbered hand checks of both epics.
