# E05: Two languages

Add the second language: the KJV, verse numbering mapped between translations, the two-language layout, long verses, and the reference box that follows the text.

- **Phase:** [2](../../designs/README.md#phase-2-two-languages-and-the-app-about-79-days).
- **Designs:** [references and verses](../../designs/references-and-verses.md#numbering-src-9-src-10-in-9), [slide splitting](../../designs/slide-splitting.md), [presentation output](../../designs/presentation-output.md#reference-box-follows-the-text-out-18).
- **Depends on:** E04.

| Ticket | Goal | Covers | Status |
|---|---|---|---|
| [E05-T01](T01-bundled-kjv.md) | The bundled KJV, through the same reader, tool and source as the Synodal | SRC-3 | todo |
| [E05-T02](T02-numbering.md) | Numbering: the tables, the mapper between two translations' numberings, and passages lined up through it, with verses that have no counterpart flagged | IN-9, SRC-9, SRC-10 | todo |
| [E05-T03](T03-two-translations.md) | Two translations end to end: choosing language 1 and 2 and the numbering the list is typed in, the two-language layout, and join-if-fits across both languages (extends SPL-2) | SRC-1, OUT-4 | todo |
| [E05-T04](T04-split-long-verse.md) | A verse too long for an empty box is split at the last word that fits, with the same number of parts in each language | SPL-5 | todo |
| [E05-T05](T05-reference-follows-text.md) | The reference box moves up to sit under the verse text | OUT-18 | todo |
| [E05-T06](T06-import-check.md) | The two-language import check: the generated files and the steps for the user | — | needs-user |

T02 needs T01 for its audit of the two bundled translations. T04 and T05 both change the planner and are built one after the other; T05 comes last and builds the folder for the import check.

## Exit gate

- **Tests:** `swift test` green on `main`.
- **Format:** the CLI turns a sample list into a `.pro` file for RU + EN that decodes with 0 unknown fields and has the structure S1 proved for `BibleVerses Double Lang`.
- **Fit:** 0 mismatches against every oracle split point, including the 75 pt and EN points.
- **Numbering:** `Псалом 22` in a Synodal-numbered list gives Synodal Psalm 22 and KJV Psalm 23, each shown with its own number.
