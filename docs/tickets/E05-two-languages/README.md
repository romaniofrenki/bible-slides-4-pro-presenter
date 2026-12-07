# E05: Two languages

Add the second language: the KJV, verse numbering mapped between translations, the two-language layout, long verses, and the reference box that follows the text.

- **Phase:** [2](../../designs/README.md#phase-2-two-languages-and-the-app-about-79-days).
- **Designs:** [references and verses](../../designs/references-and-verses.md#numbering-src-9-src-10-in-9), [slide splitting](../../designs/slide-splitting.md), [presentation output](../../designs/presentation-output.md#reference-box-follows-the-text-out-18).
- **Depends on:** E04.

| Ticket | Goal | Covers | Status |
|---|---|---|---|
| E05-T01 | The bundled KJV, through the same converter and source as the Synodal | SRC-3 | todo |
| E05-T02 | Versification: each translation declares its numbering; a reference is mapped from the list's numbering to each translation's; verses without a counterpart are flagged | IN-9, SRC-9, SRC-10 | todo |
| E05-T03 | Two translations end to end: choosing language 1 and 2, passages aligned per verse, the two-language layout, and join-if-fits across both boxes (extends SPL-2) | SRC-1, OUT-4 | todo |
| E05-T04 | A verse too long for an empty box is split at the last word that fits, in each language, with the same number of parts | SPL-5 | todo |
| E05-T05 | The reference box moves up to sit under the verse text | OUT-18 | todo |
| E05-T06 | The two-language import check: the generated files and the steps for the user | — | todo |

## Exit gate

- **Tests:** `swift test` green on `main`.
- **Format:** the CLI turns a sample list into a `.pro` file for RU + EN that decodes with 0 unknown fields and has the structure S1 proved for `BibleVerses Double Lang`.
- **Fit:** 0 mismatches against every oracle split point, including the 75 pt and EN points.
- **Numbering:** `Псалом 22` in a Synodal-numbered list gives Synodal Psalm 22 and KJV Psalm 23, each shown with its own number.
