---
status: done
pr: 4
---

# E01-T01: S2, the fit model against the new reference presentations

Measure every split point in the user's three reference presentations with the TextKit model, and close the S2 gate for the MacBook or choose the fallback.

Covers: — (a spike; its result decides how the fit check is built)

## Acceptance

- [x] Decoded copies of `resources/Generated Bible Test.pro`, `Generated Bible Test 2.pro` and `Generated Bible Test copy.pro` exist only under `local/scratch/`, and the extracted box data only under `local/oracle/`.
- [x] `spikes/fit/oracle_compare.swift` runs over all three files and prints, per file: the split points found, and the mismatches by font size (90 pt, 75 pt) and language (RU, EN).
- [x] The superscript scale scan is repeated over all points and the matching range is reported.
- [x] A dated research note records every split point as numbers (box size, font size, language, heights, line counts, verse numbers), the result per model, and the gate verdict: pass, or the fallback (a safety margin plus a warning) with its values. It holds no text from the user's files.
- [x] The open question in [slide splitting](../../designs/slide-splitting.md#open-questions) is updated to what is still open.
- [x] No file under `resources/` and no decoded text is committed.

## Sub-tickets

- [x] Decode and extract the three presentations into `local/scratch/` and `local/oracle/`; fix the spike scripts where the new files need it.
- [x] Run the comparison and the scale scan; classify every mismatch (wrap or height).
- [x] Write the research note and update the design's open question.

## Notes

- **Verdict: fallback.** 19 split points (90 pt: 11 RU, 8 EN), 0 at 75 pt, MacBook only, so the gate is not met. The chosen values are verse numbers at 0.58 × size, a 2 pt width margin and a `tight` flag ([round 2](../../research/2026-12-07-fit-oracle-round-2.md#recommendation-the-fallback)). Round 1's 0.74 is withdrawn.
- **75 pt split points can't be had:** ProPresenter never splits a verse in `Double Lang` (`Esther 8:9` stays on one overflowing slide).
- **Untested:**
  - the Mac mini (needs a `needs-user` ticket);
  - the `verse`-kind rule in `oracle_compare.swift` (`Break on New Verse` off, a break at a verse number), which never occurred;
  - the on-screen look of the `Esther 8:9` overflow;
  - reference boxes, which the oracle doesn't check.
- **Fitted, not held out:** the 0.55–0.60 window is fitted on the same 19 points it is tested on.
