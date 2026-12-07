# E06: The app

The SwiftUI app around the core: paste, review with the builder, preview with group colors, export.

- **Phase:** [2](../../designs/README.md#phase-2-two-languages-and-the-app-about-79-days).
- **Designs:** [app](../../designs/app.md).
- **Depends on:** E05.

| Ticket | Goal | Covers | Status |
|---|---|---|---|
| E06-T01 | The app target, the `.app` packaging script with ad hoc signing, and the app's state model (the job: list, translations, mapping, plans), tested without the UI | PL-1 | todo |
| E06-T02 | The Paste screen: the text area, the translations for language 1 and 2, the list's numbering, the splitting mode | — | todo |
| E06-T03 | The Review screen: one row per line with how it was read and its status; confirm or fix each line before generating | IN-6 | todo |
| E06-T04 | The reference builder: book → chapter → verses from large lists that filter as you type and stay open; fixes or inserts a line | IN-10 | todo |
| E06-T05 | The Preview screen: slides at their real proportions, grouped, with labels and a color picker per group; overflow and split verses are marked | PRV-1, PRV-2 | todo |
| E06-T06 | The Export screen: save to a chosen folder, show in Finder, drag the file out; the target version and the installed-version warning are shown | — | todo |
| E06-T07 | The app check: the `.app`, the steps and the files for the user | — | todo |

## Exit gate

- **Tests:** `swift test` green on `main`; view models and screen logic are tested without the UI.
- **App:** the `.app` builds and launches; a launch smoke test with a screenshot shows each screen.
- **UI:** the critique and polish passes of the [App UI](../../designs/app.md) design pass are done for each screen.
