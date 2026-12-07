# E05: Two languages

Add the second language: the KJV, verse numbering mapped between translations, the two-language layout, long verses, and the reference box that follows the text.

- **Phase:** [2](../../designs/README.md#phase-2-two-languages-and-the-app-about-79-days).
- **Designs:** [references and verses](../../designs/references-and-verses.md#numbering-src-9-src-10-in-9), [slide splitting](../../designs/slide-splitting.md), [presentation output](../../designs/presentation-output.md) (the reference box that follows the text is built: [planning](../../system/planning.md#the-reference-box-follows-the-text-out-18)).
- **Depends on:** E04.

| Ticket | Goal | Covers | Status |
|---|---|---|---|
| [E05-T01](T01-bundled-kjv.md) | The bundled KJV, through the same reader, tool and source as the Synodal | SRC-3 | done |
| [E05-T02](T02-numbering.md) | Numbering: the tables, the mapper between two translations' numberings, and passages lined up through it, with verses that have no counterpart flagged | IN-9, SRC-9, SRC-10 | done |
| [E05-T03](T03-two-translations.md) | Two translations end to end: choosing language 1 and 2 and the numbering the list is typed in, the two-language layout, and join-if-fits across both languages (extends SPL-2) | SRC-1, OUT-4 | done |
| [E05-T04](T04-split-long-verse.md) | A verse too long for an empty box is split at the last word that fits, with the same number of parts in each language | SPL-5 | done |
| [E05-T05](T05-reference-follows-text.md) | The reference box moves up to sit under the verse text | OUT-18 | done |
| [E05-T06](T06-import-check.md) | The two-language import check: the generated files and the steps for the user | — | needs-user |

T02 needs T01 for its audit of the two bundled translations. T04 and T05 both change the planner and are built one after the other; T05 comes last and builds the folder for the import check.

## Exit gate

- **Tests:** `swift test` green on `main`.
- **Format:** the CLI turns a sample list into a `.pro` file for RU + EN that decodes with 0 unknown fields and has the structure S1 proved for `BibleVerses Double Lang`.
- **Fit:** 0 mismatches against every oracle split point, including the 75 pt and EN points.
- **Numbering:** `Псалом 22` in a Synodal-numbered list gives Synodal Psalm 22 and KJV Psalm 23, each shown with its own number.

## Gate result

Closed on 2026-12-07; all four checks pass on `main`.

| Check | Result |
|---|---|
| Tests | `swift test`: 587 passed, 0 failed |
| Format | `slides-cli make --translation russyn --translation2 kjv` turned a sample list of five references into `phase-2-ru-en.pro` over the church's real theme: 5 groups, 10 slides, each a copy of `BibleVerses Double Lang`. It decodes with `protoc --decode rv.data.Presentation` with 0 unknown fields |
| Fit | `slides-cli fit-check`: 19 split points (every one we have, at 90 pt and 75 pt, Russian and English), 0 mismatches against ProPresenter's own slides |
| Numbering | `Пс 22:1-6` typed in the Synodal's numbering gives the group `Псалом 22:1-6` with Synodal Psalm 22 over KJV Psalm 23, each reference box with its own numbers; the report marks the entry `numbering differs: Псалом 22:1-6 / Psalm 23:1-6` |

Still open, for you:
- the import of `local/out/for-user/phase-2/phase-2-ru-en.pro` into ProPresenter ([E05-T06](T06-import-check.md)). Its checklist names the verse that is split (`Есфирь 8:9`, three parts in both languages), the slide whose English side is empty (`Псалом 50:2`) and every reference box that moved up.

`Scripts/make-user-folders.sh` rewrites that folder, and the two earlier ones, from `main`.
