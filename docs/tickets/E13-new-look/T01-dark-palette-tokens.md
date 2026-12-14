---
status: todo
---

# E13-T01: Dark always, the shared tokens and the ProPresenter-like palette

The window and its sheets are always dark, the surfaces come from one set of named tokens, and the groups take the eight ProPresenter-like colors in the app and in the exported file ([design](../../designs/new-look.md#the-world)).

Covers: OUT-6 (its colors change).

## Acceptance

- [ ] The window, its sheets and the walk's pictures are dark whatever the system's appearance.
- [ ] One file of the views holds the design's tokens (`ground`, `pane`, `raised`, `control`, `rule`, `amber`, `amberFill`); no view writes a literal color. The panes and the grid stand on them.
- [ ] `Palette.standard` is the design's eight colors in its order, tested by value; the color well names them (`Red`, `Blue`, `Green`, `Purple`, `Orange`, `Teal`, `Magenta`, `Olive`); a test checks that each takes white text at 4.5:1 or better; an exported file carries them.
- [ ] The warning mark is amber.
- [ ] The walk writes one picture per state (no `-dark` pictures), and `80-new-look` at 1400 × 860 with the mockup's list; `Scripts/check-app.sh`, the screenshot test and the app doc agree with it.
- [ ] `swift test` and `Scripts/check-app.sh` pass.

## Sub-tickets

- [ ] The palette in the core and its tests; the planning doc's palette.
- [ ] Dark always and the tokens; the warning mark.
- [ ] The walk's pictures, its new picture, the script and the screenshot test; the app doc.

## Notes
