---
status: todo
---

# E01-T03: S4, RTF through `NSAttributedString`

Find the way to build a slide's text as an attributed string so that the RTF Cocoa writes for it measures, and reads back, like the RTF ProPresenter wrote for the same slide.

Covers: — (a spike; its result decides how the writer builds RTF and verse numbers)

## Acceptance

- [ ] A spike under `spikes/` builds the attributed string for a verse box (font and paragraph style as in the theme box, verse numbers as superscripts, joined verses) and writes it as RTF with `NSAttributedString`.
- [ ] For ProPresenter's own slides in the decoded reference files (90 pt and 75 pt, RU; read from `local/`), the spike rebuilds the text from the slide's plain text and verse numbers, and reports for each: the measured height and line count of our RTF against ProPresenter's RTF under the S2 model, and whether both read back to equal strings and attributes.
- [ ] The gate: equal heights and line counts on every slide checked, or the differences are explained and a correction is named.
- [ ] The research note records how the superscript must be written so that ProPresenter's RTF and ours agree (`\super`, font size, baseline), the header differences that remain, and which cp1252 characters Cocoa writes as `\'xx`.
- [ ] The look on screen is left to the phase 1 import check, and the note says so.

## Sub-tickets

- [ ] The spike script and its run over the reference slides.
- [ ] The research note.

## Notes
