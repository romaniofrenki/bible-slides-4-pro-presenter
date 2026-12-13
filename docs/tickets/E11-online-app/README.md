# E11: Online sources in the tool and the app

The online translations where the user works: `slides-cli make` and `online`, the app's plans with their fallback, the Translations sheet's online group and key.

- **Phase:** [6](../../designs/README.md#phase-6-online-sources).
- **Designs:** [online sources](../../designs/online-sources.md).
- **Depends on:** E10.

| Ticket | Goal | Covers | Status |
|---|---|---|---|
| [E11-T01](T01-command-line.md) | Online IDs in `slides-cli make`, the copyright slide, and `slides-cli online` | SRC-11 | done |
| [E11-T02](T02-app-planning.md) | The app's plans fetch the text, fall back on failure and retry transient failures; the reference builder reads an online typed-in translation | — | done |
| [E11-T03](T03-export-copyright.md) | The copyright slide in the app's export, and the Export sheet's sentence | — | done |
| [E11-T04](T04-translations-sheet.md) | The Translations sheet's online group: the key, the state, the translations and their notices | — | done |
| [E11-T05](T05-user-checks.md) | Your checks: importing the `.pro` files, and the licences | — | needs-user |
| [E11-T06](T06-polish.md) | Polish from the reviews and the UI audit | — | done |
| [E11-T07](T07-final-fixes.md) | Fixes from the run's final review: a group per service, docs, tests | — | in-progress |

The order is T01 and T02 side by side, then T03 and T04 side by side, then T05. T01 is the first complete path (a list to a `.pro` in NIV and НРП), so it covers SRC-11; T02 to T04 extend it to the app. T02 changes the planner's loading and is reviewed alone; T04 is a screen on tested models (impeccable `shape` before its plan) and owns the key's saving, which makes the planner try again.

## Exit gate

- **Tests:** `swift test` green on `main`; every skip explained.
- **Live:** with `YOUVERSION_LIVE=1`, `slides-cli make` writes `.pro` files for НРП alone and НРП + NIV into `local/out/for-user/youversion/`; each decodes with `protoc --decode rv.data.Presentation` against the 22.1 schema with 0 unknown fields.
- **Offline:** with the service unreachable, the bundled translations still plan and export, and the app shows the failure's sentence.
- **Format and fit:** the earlier gates pass once more on `main`.
- **App:** the `.app` builds and launches; the screenshot walk covers the online group (pictures with copyrighted text stay in `local/`); one `impeccable-finish-reviewer` pass and `impeccable audit` over the changed sheet.
- **Leak:** the run's leak check (a local script that looks for the key in a branch's diff) clean on every merged branch.
