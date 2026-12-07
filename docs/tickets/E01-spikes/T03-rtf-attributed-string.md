---
status: done
depends_on: [E01-T01]
pr: 5
---

# E01-T03: S4, RTF through `NSAttributedString`

Find the way to build a slide's text as an attributed string so that the RTF Cocoa writes for it measures, and reads back, like the RTF ProPresenter wrote for the same slide.

Covers: — (a spike; its result decides how the writer builds RTF and verse numbers)

## Acceptance

- [x] A spike under `spikes/` builds the attributed string for a verse box (font and paragraph style as in the theme box, verse numbers as superscripts, joined verses) and writes it as RTF with `NSAttributedString`.
- [x] For ProPresenter's own slides in the decoded reference files (90 pt and 75 pt, RU; read from `local/`), the spike rebuilds the text from the slide's plain text and verse numbers, and reports for each: the measured height and line count of our RTF against ProPresenter's RTF under the S2 model, and whether both read back to equal strings and attributes.
- [x] The gate: equal heights and line counts on every slide checked, or the differences are explained and a correction is named.
- [x] The research note records how the superscript must be written so that ProPresenter's RTF and ours agree (`\super`, font size, baseline), the header differences that remain, and which cp1252 characters Cocoa writes as `\'xx`.
- [x] The look on screen is left to the phase 1 import check, and the note says so.

## Sub-tickets

- [x] The spike script and its run over the reference slides.
- [x] The research note.

## Notes

- Spike: [spikes/rtf/rtf_spike.swift](../../../spikes/rtf/rtf_spike.swift). Findings: [RTF through NSAttributedString](../../research/2026-12-07-rtf-through-nsattributedstring.md).
- Result: 254 of 254 ProPresenter boxes (90/80 pt and 75/65 pt, RU and EN, verse, reference and empty slots) are byte-identical when rebuilt with the recipe, read back equal, and measure the same. The gate passes with no correction.
- Covered beyond the ticket: EN boxes, reference boxes (`\qr`), and empty slots, which ProPresenter writes as Cocoa's RTF for an empty string.
- Not covered by the reference files: line breaks inside a box, quotes and dashes in real text, fonts other than `HelveticaNeue`. The note's character table covers how Cocoa writes them.
- Left to the user: the look on screen, in the phase 1 import check. A run on the Mac mini (another Cocoa could change the `\cocoartf` header number).
