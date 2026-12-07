# E07: Control

Manual control over splitting, the list, book names, references and themes.

- **Phase:** [3](../../designs/README.md#phase-3-control-about-68-days).
- **Designs:** [slide splitting](../../designs/slide-splitting.md), [references and verses](../../designs/references-and-verses.md), [presentation output](../../designs/presentation-output.md), [app](../../designs/app.md).
- **Depends on:** E06.

| Ticket | Goal | Covers | Status |
|---|---|---|---|
| E07-T01 | Manual splitting in the preview: click between two verses to break or join them, or give a verse its own slide | SPL-4, PRV-3 | todo |
| E07-T02 | The one-line mode, and a splitting mode per reference that overrides the list's default | SPL-3, SPL-7 | todo |
| E07-T03 | Editing the list in the review step: reorder, delete and insert lines | IN-8 | todo |
| E07-T04 | The parser reads cross-chapter ranges, whole chapters, verse lists and both kinds of dash | IN-3 | todo |
| E07-T05 | Typos and other spellings: fuzzy matching that only suggests books in the review step | IN-5 | todo |
| E07-T06 | The reference text modes `last` and `none` | OUT-9 | todo |
| E07-T07 | Any theme: import a theme file, list its layouts and text boxes, and map them to the slots in a screen | TH-3 | todo |
| E07-T08 | Slot mappings saved as named presets | TH-4 | todo |

## Exit gate

- **Tests:** `swift test` green on `main`.
- **Format and fit:** the gates of E05 still pass.
- **App:** the `.app` builds and launches; screenshots show the new screens; their critique and polish passes are done.
