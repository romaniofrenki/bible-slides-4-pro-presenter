# Scope

Every requirement of the app, one per row. The columns and their values are explained in the [docs rules](../README.md#scope). A suggestion that you haven't decided on yet is written `open → now`; only you change the scope.

## Input

| ID | Requirement | From | Scope | Where |
|---|---|---|---|---|
| IN-1 | Paste a list of references, one per line or separated by `;` | user | open → now | [refs](../designs/references-and-verses.md) |
| IN-2 | Read single verses and ranges (`Ин 3:16`, `Притчи 9:1-6`) | user | open → now | [refs](../designs/references-and-verses.md) |
| IN-3 | Read cross-chapter ranges, whole chapters, verse lists (`Ин 3:16,18`) and both kinds of dash (`-`, `–`) | assumption | open → later | [refs](../designs/references-and-verses.md) |
| IN-4 | Book names must match exactly, but against our own table of names and short forms (RU, EN), not one translation's spelling | user | open → now | [refs](../designs/references-and-verses.md) |
| IN-5 | Tolerate typos and other spellings or styles | user | open → later | [refs](../designs/references-and-verses.md) |
| IN-6 | A review step: each line shows how it was read (book, chapter, verses) and its status. You confirm or fix each line before generating | user | open → now | [app](../designs/app.md) |
| IN-7 | Keep the list's order; a repeated reference gets its own group | observed | open → now | [output](../designs/presentation-output.md) |
| IN-8 | Reorder, delete and insert lines before generating | assumption | open → later | [app](../designs/app.md) |
| IN-9 | Type references in any translation's book names and numbering; the list's numbering is chosen (default: language 1's translation) | user | open → now | [refs](../designs/references-and-verses.md#numbering-src-9-src-10-in-9) |
| IN-10 | A builder for picking a reference (book → chapter → verses) from large, keyboard-friendly lists that stay open; used in the review step to fix or insert a line, next to the pasted list | user | open → now | [app](../designs/app.md) |

## Verse text

| ID | Requirement | From | Scope | Where |
|---|---|---|---|---|
| SRC-1 | Choose a translation for language 1, and optionally one for language 2; any translation can be swapped for another | user | open → now | [refs](../designs/references-and-verses.md) |
| SRC-2 | Verse text comes from public-domain translations bundled with the app. The Russian Synodal is the first, and the one used for testing | user | now | [0003](../decisions/0003-bundled-public-domain-translations.md) |
| SRC-3 | A public-domain English translation (KJV or WEB) to test two-language output | assumption | open → now | [refs](../designs/references-and-verses.md) |
| SRC-4 | Read the Bibles installed in ProPresenter, under the church's license; the way to use the New Russian Translation (НРП, © Biblica, can't be bundled) | user | open → later | [refs](../designs/references-and-verses.md) |
| SRC-5 | Add a translation from a file you supply | assumption | open → later | [refs](../designs/references-and-verses.md) |
| SRC-6 | Works offline | assumption | open → now | [refs](../designs/references-and-verses.md) |
| SRC-7 | Book names in the references on slides come from each translation (`Притчи 9:1-6` / `Proverbs 9:1-6`) | observed | open → now | [refs](../designs/references-and-verses.md) |
| SRC-8 | Show the text exactly as the translation has it, with no editorial changes; only file-format artifacts that aren't part of the printed text are converted | user | open → now | [refs](../designs/references-and-verses.md) |
| SRC-9 | Two languages: warn when the two translations number the verses differently (Synodal vs KJV, mostly in Psalms) | research | open → now | [refs](../designs/references-and-verses.md) |
| SRC-10 | Respect each translation's verse numbering: a reference is mapped from the numbering it was typed in to every chosen translation's numbering (Psalms most of all) | user | open → now | [refs](../designs/references-and-verses.md#numbering-src-9-src-10-in-9) |

## Slides

All splitting modes are optional settings.

| ID | Requirement | From | Scope | Where |
|---|---|---|---|---|
| SPL-1 | One verse per slide, in one or two languages | user | open → now | [splitting](../designs/slide-splitting.md) |
| SPL-2 | Join if it fits: the next verse joins the current slide only if all of it fits in the box. With two languages, it must fit in both | user | open → now | [splitting](../designs/slide-splitting.md) |
| SPL-3 | Join only verses that each fit on one line (in both languages) | user | open → later | [splitting](../designs/slide-splitting.md) |
| SPL-4 | Manual: for each verse, choose a new slide, join the previous slide, or a slide of its own | user | open → later | [splitting](../designs/slide-splitting.md) |
| SPL-5 | A verse too long for an empty box is split at the last word that fits and continues on the next slide | user | open → now | [splitting](../designs/slide-splitting.md) |
| SPL-6 | The fit check uses the layout's real box size and font, and matches how ProPresenter wraps text | assumption | open → now | [splitting](../designs/slide-splitting.md) |
| SPL-7 | Set the splitting mode per reference, overriding the list's default | assumption | open → later | [splitting](../designs/slide-splitting.md) |

## Output

| ID | Requirement | From | Scope | Where |
|---|---|---|---|---|
| OUT-1 | One finished `.pro` presentation from the whole list, ready to import into ProPresenter | user | open → now | [0002](../decisions/0002-output-is-a-pro-file.md) |
| OUT-2 | Slides use the church's Bible theme layouts | user | open → now | [output](../designs/presentation-output.md) |
| OUT-3 | Single language: one verse box and one reference box | user | open → now | [output](../designs/presentation-output.md) |
| OUT-4 | Two languages: a verse box and a reference box per language | user | open → now | [output](../designs/presentation-output.md) |
| OUT-5 | One group per reference, named after the reference in language 1 | user | open → now | [output](../designs/presentation-output.md) |
| OUT-6 | Each group gets its own color, set in the app. Groups with the same name stay independent | user | open → now | [output](../designs/presentation-output.md) |
| OUT-7 | Each slide's label is the verses on that slide (`Притчи 9:1-2`) | observed | open → now | [output](../designs/presentation-output.md) |
| OUT-8 | Reference text on each slide: only that slide's verses (default), or the whole passage | user | open → now | [output](../designs/presentation-output.md) |
| OUT-9 | Reference text only on the last slide, or no reference | observed | open → later | [output](../designs/presentation-output.md) |
| OUT-10 | The verse number is a raised superscript at the start of each verse, and can be turned off | user | open → now | [output](../designs/presentation-output.md) |
| OUT-11 | Joined verses form one paragraph, separated by a space | observed | open → now | [output](../designs/presentation-output.md) |
| OUT-12 | Optional blank slide at the start | user | never | [output](../designs/presentation-output.md) |
| OUT-13 | Optional translation name on the slide | observed | open → later | [output](../designs/presentation-output.md) |
| OUT-14 | Put the presentation straight into a ProPresenter library, without the import step | user | never | [output](../designs/presentation-output.md#delivery-to-propresenter) |
| OUT-15 | Add the presentation to a chosen playlist through ProPresenter's network API | user | never | [output](../designs/presentation-output.md#delivery-to-propresenter) |
| OUT-18 | When the verse text uses fewer lines than the box holds, move the reference box up to sit right under the text | user | open → now | [output](../designs/presentation-output.md#reference-box-follows-the-text) |
| OUT-16 | Open and edit existing `.pro` files | user | never | [0005](../decisions/0005-domain-model-and-one-format-module.md) |
| OUT-17 | Outputs other than ProPresenter (PowerPoint, PDF, text) | user | never | [0005](../decisions/0005-domain-model-and-one-format-module.md) |

## Themes

| ID | Requirement | From | Scope | Where |
|---|---|---|---|---|
| TH-1 | Works first with the `Basic theme` layouts | assumption | open → now | [output](../designs/presentation-output.md) |
| TH-2 | Read the box sizes and fonts from the theme file | assumption | open → now | [output](../designs/presentation-output.md) |
| TH-3 | Import any theme, list its text boxes, and map them to the slots | user | open → later | [output](../designs/presentation-output.md) |
| TH-4 | Save mappings as named presets (`RU only`, `RU + EN`) | assumption | open → later | [output](../designs/presentation-output.md) |

## Review and preview

| ID | Requirement | From | Scope | Where |
|---|---|---|---|---|
| PRV-1 | Preview the slides before export, at their real size, with groups, labels and colors | user | open → now | [app](../designs/app.md) |
| PRV-2 | Highlight overflow and split verses | assumption | open → now | [app](../designs/app.md) |
| PRV-3 | Split and join slides by hand in the preview (the screen for SPL-4) | assumption | open → later | [app](../designs/app.md) |

## Platform

| ID | Requirement | From | Scope | Where |
|---|---|---|---|---|
| PL-1 | A native macOS app that runs on the church's Mac mini | user | now | [0001](../decisions/0001-native-macos-app-in-swift.md) |
| PL-2 | Never write into ProPresenter's folders; read only copies | assumption | open → now | [app](../designs/app.md) |
| PL-3 | Write for one ProPresenter version, pinned to the one installed on the development Mac (21.2 now); the app shows that version and warns when the installed ProPresenter differs | user | open → now | [0005](../decisions/0005-domain-model-and-one-format-module.md) |
| PL-5 | Write for several ProPresenter versions at once | user | never | [0005](../decisions/0005-domain-model-and-one-format-module.md) |
| PL-4 | Team members on Windows can use it | user | later | [backlog](../backlog.md) |

## Open questions

- **Mac mini:** which macOS and ProPresenter versions does it run? Are `Basic theme` and Helvetica Neue there? These set the deployment target and decide whether the fit check holds there.
