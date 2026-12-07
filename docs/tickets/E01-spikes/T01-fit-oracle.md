---
status: todo
---

# E01-T01: S2, the fit model against the new reference presentations

Measure every split point in the user's three reference presentations with the TextKit model, and close the S2 gate for the MacBook or choose the fallback.

Covers: — (a spike; its result decides how the fit check is built)

## Acceptance

- [ ] Decoded copies of `resources/Generated Bible Test.pro`, `Generated Bible Test 2.pro` and `Generated Bible Test copy.pro` exist only under `local/scratch/`, and the extracted box data only under `local/oracle/`.
- [ ] `spikes/fit/oracle_compare.swift` runs over all three files and prints, per file: the split points found, and the mismatches by font size (90 pt, 75 pt) and language (RU, EN).
- [ ] The superscript scale scan is repeated over all points and the matching range is reported.
- [ ] A dated research note records every split point as numbers (box size, font size, language, heights, line counts, verse numbers), the result per model, and the gate verdict: pass, or the fallback (a safety margin plus a warning) with its values. It holds no text from the user's files.
- [ ] The open question in [slide splitting](../../designs/slide-splitting.md#open-questions) is updated to what is still open.
- [ ] No file under `resources/` and no decoded text is committed.

## Sub-tickets

- [ ] Decode and extract the three presentations into `local/scratch/` and `local/oracle/`; fix the spike scripts where the new files need it.
- [ ] Run the comparison and the scale scan; classify every mismatch (wrap or height).
- [ ] Write the research note and update the design's open question.

## Notes
