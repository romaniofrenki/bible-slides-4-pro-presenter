# E06: The app

The SwiftUI app around the core: paste, review with the builder, preview with group colors, export.

- **Phase:** [2](../../designs/README.md#phase-2-two-languages-and-the-app-about-79-days).
- **Designs:** [app](../../designs/app.md).
- **Depends on:** E05.

| Ticket | Goal | Covers | Status |
|---|---|---|---|
| [E06-T01](T01-app-shell-and-model.md) | The app target and its `.app`, the app's state model tested without the UI, the window's skeleton, and the app writing pictures of its own screens | PL-1 | todo |
| [E06-T02](T02-paste.md) | The Paste screen: the text area, the translations, the splitting mode, reading the list | — | todo |
| [E06-T03](T03-review.md) | The Review list: one row per entry with how it was read and its status; fixing an entry in place; issues counted and walked through | IN-6 | todo |
| [E06-T04](T04-builder.md) | The reference builder: book, chapter and verses from lists that stay open and follow the keyboard; adds or fixes an entry | IN-10 | todo |
| [E06-T05](T05-preview.md) | The Preview: slides at their real proportions, grouped, with labels and a color per group; overflow, tight fits and split verses marked | PRV-1, PRV-2 | todo |
| [E06-T06](T06-export.md) | The Export sheet: name and folder, what will be written, refusal of ProPresenter's folders, the version check, show in Finder and drag out | — | todo |
| [E06-T07](T07-app-check.md) | The app check: the `.app`, the steps and the files for the user | — | needs-user |

T01 comes first. T02 to T06 each add one screen to the same window and are built one after the other.

## Exit gate

- **Tests:** `swift test` green on `main`; view models and screen logic are tested without the UI.
- **App:** the `.app` builds and launches; a launch smoke test with a screenshot shows each screen.
- **UI:** the critique and polish passes of the [App UI](../../designs/app.md) design pass are done for each screen.
