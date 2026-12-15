---
status: done
pr: 90
---

# E13-T01: Dark always, the shared tokens and the ProPresenter-like palette

The window and its sheets are always dark, the surfaces come from one set of named tokens, and the groups take the eight ProPresenter-like colors in the app and in the exported file ([design](../../designs/new-look.md#the-world)).

Covers: OUT-6 (its colors change).

## Acceptance

- [x] The window, its sheets and the walk's pictures are dark whatever the system's appearance.
- [x] One file of the views holds the design's tokens (`ground`, `pane`, `raised`, `control`, `rule`, `amber`, `amberFill`); no view writes a literal color. The panes and the grid stand on them.
- [x] `Palette.standard` is the design's eight colors in its order, tested by value; the color well names them (`Red`, `Blue`, `Green`, `Purple`, `Orange`, `Teal`, `Magenta`, `Olive`); a test checks that each takes white text at 4.5:1 or better; an exported file carries them.
- [x] The warning mark is amber.
- [x] The walk writes one picture per state (no `-dark` pictures), and `80-new-look` at 1400 × 860 with the mockup's list; `Scripts/check-app.sh`, the screenshot test and the app doc agree with it.
- [x] `swift test` and `Scripts/check-app.sh` pass.

## Sub-tickets

- [x] The palette in the core and its tests; the planning doc's palette.
- [x] Dark always and the tokens; the warning mark.
- [x] The walk's pictures, its new picture, the script and the screenshot test; the app doc.

## Notes

- **Dark always** is `NSApp.appearance = darkAqua`, set once in `BibleSlidesApp.init` for the window and the walk alike, so sheets, questions and `cacheDisplay` all draw dark. The screenshot test now checks every picture is dark (average brightness under 100 of 255), tested on a made-up light and dark picture.
- **Tokens:** `Views/Look.swift` (`ground`, `pane`, `raised`, `control`, `rule`, `amber`, `amberFill`, `amberEdge`), pinned by `LookTests`. Applied only to the base surfaces: the grid and its pinned group headers on `ground`, the Review pane and the inspector on `pane` (their list and form hide their own scroll background). The problem bar's literal yellow became `amberFill` / `amberEdge`, so no view writes a hex or RGB value; its layout is T06's. System named colors stay where they were (the overflow icon's `.red`, the white pin on the accent, selection and separator colors): later tickets restyle those parts.
- **Palette:** tested by value and by WCAG 2 contrast (white text ≥ 4.5:1 on each). `ListToFileTests` checks the written file carries the palette's first four; `MakeCommandTests` pins the first color's bytes. The moved-rows picture (`40`) now gives the psalm purple as its own color: red is the palette's first, so red would no longer stand apart.
- **`80-new-look`** is the walk's last picture, with the inspector open (the mockup shows the right column) and the list's mode as at launch. It is today's layout in the dark world; the mockup's layout comes with T02 to T05.
- **A bug dark always showed:** opened in the dark appearance, the Translations sheet stopped short of `Online` whenever a long notice sat under its first online row (`73` lost its rows in every walk; the old walk only took its dark picture with the sheet already scrolled). The view now watches the `Online` title and the list in the window (`onGeometryChange`, on macOS 14 too), scrolls again each time the title moves, and ends once the title sits at the list's top and a layout pass goes by without moving it. A scroll made while the sheet comes in is lost, so a group too near the list's end to reach the top stops after 1 s instead; that is the one timed part. It replaces a fixed 250 ms wait.
- **Not checked here:** the app with a real key and ProPresenter; the look on a 1x screen.
