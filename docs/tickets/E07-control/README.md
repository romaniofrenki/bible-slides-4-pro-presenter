# E07: Control

Manual control over splitting, the list, book names, references and themes.

- **Phase:** [3](../../designs/README.md#phase-3-control-about-68-days).
- **Designs:** [slide splitting](../../designs/slide-splitting.md), [references and verses](../../designs/references-and-verses.md), [presentation output](../../designs/presentation-output.md), [app](../../designs/app.md).
- **Depends on:** E06.

| Ticket | Goal | Covers | Status |
|---|---|---|---|
| [E07-T01](T01-breaks-by-hand.md) | Breaks by hand in the preview: a new slide at a verse, a join with the slide before, a slide of its own | SPL-4, PRV-3 | done |
| [E07-T02](T02-one-line-mode.md) | The one-line mode, and a splitting mode per entry that overrides the list's | SPL-3, SPL-7 | done |
| [E07-T03](T03-moving-entries.md) | Moving entries in the list (removing and inserting are built with the Review list) | IN-8 | done |
| [E07-T04](T04-reference-forms.md) | The parser reads whole chapters, chapter ranges, ranges across chapters and verse lists | IN-3 | done |
| [E07-T05](T05-suggestions.md) | Other spellings: suggested books for a name that isn't known, and several references on one line | IN-5 | done |
| [E07-T06](T06-reference-modes.md) | The reference on the last slide only, or none | OUT-9 | done |
| [E07-T07](T07-themes-and-presets.md) | Any theme in the core: its layouts and boxes, a guessed mapping, the checks, and saved presets | TH-4 | done |
| [E07-T08](T08-theme-sheet.md) | The theme sheet: choose a theme and map its boxes to the slots | TH-3 | done |

The order follows what each needs. T06 and T07 change the core and the command-line tool first and can be built side by side with T02's core part; T02 and T06 both add to the inspector, so they are merged one after the other. T02 makes the `Entry` menu that T01 and T03 add to, so it comes before them. T04 comes before T05: both change how the parser reads commas. T01, T03 and T08 are screens, built one after the other on the same window.

## Exit gate

- **Tests:** `swift test` green on `main`.
- **Format and fit:** the gates of E05 still pass.
- **App:** the `.app` builds and launches; screenshots show the new screens; their critique and polish passes are done.

## Gate result

Closed on 2026-12-08 with E06; all checks pass on `main`.

| Check | Result |
|---|---|
| Tests | `swift test`: 1511 passed, 0 failed; 2 skipped by design (see the [E06 gate result](../E06-app/README.md#gate-result)) |
| Format and fit | The gates of E05 still pass: `slides-cli make` over the Basic theme for RU and RU + EN decodes with 0 unknown fields (5 groups, 9 slides); `slides-cli fit-check` 19 split points, 0 mismatches |
| App | `Scripts/check-app.sh`: builds, is signed, launches directly and through LaunchServices; 73 pictures each run |

The UI review of the whole app scored 16/20 with 0 must-fix; its 6 should-fix findings were fixed in PR #50.

Still open, for you: [E06-T07](../E06-app/T07-app-check.md). Its checklist, `local/out/for-user/app-check/CHECKLIST.md`, also holds the hand checks of this epic.
