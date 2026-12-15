# E13: The new look

The app takes the look the user chose, mockup 11b: a dark ProPresenter companion with rounded controls and ProPresenter-like group colors.

- **Phase:** none; a rework after the first version, as [E12](../E12-after-v1/README.md).
- **Designs:** [new-look.md](../../designs/new-look.md).
- **Depends on:** E12.

| Ticket | Goal | Covers | Status |
|---|---|---|---|
| [E13-T01](T01-dark-palette-tokens.md) | Dark always, the shared tokens and the ProPresenter-like palette; the walk's pairs collapse | OUT-6 | done |
| [E13-T02](T02-toolbar.md) | The toolbar's capsule groups | — | done |
| [E13-T03](T03-review-column.md) | The Review list as a library column | IN-6 | done |
| [E13-T04](T04-grid-status-bar.md) | The grid's label bars, group headers and no-slides strip; the status bar | PRV-1, PRV-2 | done |
| [E13-T05](T05-preview-inspector-column.md) | The right column: the selected slide large over the Inspector | PRV-1 | in-review |
| [E13-T06](T06-sheets-paste.md) | Paste, the builder and the sheets in the new look | — | done |
| [E13-T07](T07-design-md-final-look.md) | `DESIGN.md` from the built app, and the last look against the mockup | — | todo |

## Exit gate

- **Tests:** `swift test` green on `main`; every skip explained.
- **App:** `Scripts/check-app.sh` passes; `80-new-look` compared side by side with the mockup, and what still differs named with why.
