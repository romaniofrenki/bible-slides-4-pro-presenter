# Scope

Every requirement of the app, one per row. The columns and their values are explained in the [docs rules](../README.md#scope). A suggestion that you haven't decided on yet is written `open → now`; only you change the scope.

## Input

| ID | Requirement | From | Scope | Where |
|---|---|---|---|---|
| IN-1 | Paste a list of references, one per line or separated by `;` | user | now | [bible](../system/bible.md#referenceparser) |
| IN-2 | Read single verses and ranges (`Ин 3:16`, `Притчи 9:1-6`) | user | now | [bible](../system/bible.md#referenceparser) |
| IN-3 | Read cross-chapter ranges, whole chapters, verse lists (`Ин 3:16,18`) and both kinds of dash (`-`, `–`) | assumption | now | [bible](../system/bible.md#referenceparser) |
| IN-4 | Book names must match exactly, but against our own table of names and short forms (RU, EN), not one translation's spelling | user | now | [bible](../system/bible.md#booknames) |
| IN-5 | Tolerate typos and other spellings or styles | user | now | [bible](../system/bible.md#booknames), [app](../system/app.md#the-review-list), [cli](../system/cli.md#slides-cli-make) |
| IN-6 | A review step: each line shows how it was read (book, chapter, verses) and its status. You confirm or fix each line before generating | user | now | [app](../system/app.md#the-review-list) |
| IN-7 | Keep the list's order; a repeated reference gets its own group | observed | now | [planning](../system/planning.md#the-job) |
| IN-8 | Reorder, delete and insert lines before generating | assumption | now | [app](../system/app.md#moving-entries-in-8) |
| IN-9 | Type references in any translation's book names and numbering; the list's numbering is chosen (default: language 1's translation) | user | now | [numbering](../system/numbering.md), [refs](../designs/references-and-verses.md#numbering-src-9-src-10-in-9) |
| IN-10 | A builder for picking a reference (book → chapter → verses) from large, keyboard-friendly lists that stay open; used in the review step to fix or insert a line, next to the pasted list | user | now | [app](../system/app.md#the-reference-builder) |

## Verse text

| ID | Requirement | From | Scope | Where |
|---|---|---|---|---|
| SRC-1 | Choose a translation for language 1, and optionally one for language 2; any translation can be swapped for another | user | now | [cli](../system/cli.md#slides-cli-make), [planning](../system/planning.md#the-job), [refs](../designs/references-and-verses.md) |
| SRC-2 | Verse text comes from public-domain translations bundled with the app. The Russian Synodal is the first, and the one used for testing | user | now | [translations](../system/translations.md#the-bundled-synodal) |
| SRC-3 | KJV (public domain) bundled as the English translation, for two-language output and tests | user | now | [translations](../system/translations.md#the-bundled-kjv) |
| SRC-4 | Read the Bibles installed in ProPresenter, under the church's license; the way to use the New Russian Translation (НРП, © Biblica, can't be bundled) | user | now | [sources](../system/sources.md), [app](../system/app.md#the-translations-sheet-src-4-src-5), [refs](../designs/references-and-verses.md) |
| SRC-5 | Add a translation from a file you supply | assumption | now | [sources](../system/sources.md), [app](../system/app.md#the-translations-sheet-src-4-src-5), [refs](../designs/references-and-verses.md) |
| SRC-6 | Works offline | assumption | now | [translations](../system/translations.md#verse-sources) |
| SRC-7 | Book names in the references on slides come from each translation (`Притчи 9:1-6` / `Proverbs 9:1-6`) | observed | now | [bible](../system/bible.md#the-reference-text) |
| SRC-8 | Show the text exactly as the translation has it, with no editorial changes; only file-format artifacts that aren't part of the printed text are converted | user | now | [translations](../system/translations.md#the-cleaner-src-8) |
| SRC-9 | Two languages: warn when the two translations number the verses differently (Synodal vs KJV, mostly in Psalms) | research | now | [numbering](../system/numbering.md), [refs](../designs/references-and-verses.md#numbering-src-9-src-10-in-9) |
| SRC-10 | Respect each translation's verse numbering: a reference is mapped from the numbering it was typed in to every chosen translation's numbering (Psalms most of all) | user | now | [numbering](../system/numbering.md) |
| SRC-11 | Verse text from an online Bible service, YouVersion first, for translations that can't be bundled (NIV, NLT, НРП); needs a network connection and an API key (SRC-13); the copyright notice the service gives goes with the text | user | now | [online sources](../system/online-sources.md), [sources](../system/sources.md), [app](../system/app.md#the-translations-sheet-src-4-src-5) |
| SRC-12 | The online service can be swapped for another by writing only an adapter for its requests and answers | user | now | [online sources](../system/online-sources.md#the-adapter-interface-onlineprovider) |
| SRC-13 | The app ships with a built-in YouVersion key, scrambled in the app (never in the source or git); a key the user types in the app replaces it, and removing that key goes back to the built-in one | user | now | [online sources](../system/online-sources.md#the-key-keystore) |

## Slides

All splitting modes are optional settings.

| ID | Requirement | From | Scope | Where |
|---|---|---|---|---|
| SPL-1 | One verse per slide, in one or two languages | user | now | [planning](../system/planning.md) |
| SPL-2 | Join if it fits: the next verse joins the current slide only if all of it fits in the box. With two languages, it must fit in both | user | now | [planning](../system/planning.md) |
| SPL-3 | Join only verses that each fit on one line (in both languages) | user | never | removed by the user, 2026-12-08, replaced by SPL-8 |
| SPL-4 | Manual: for each verse, choose a new slide, join the previous slide, or a slide of its own | user | now | [planning](../system/planning.md), [app](../system/app.md#breaks-by-hand-prv-3), [cli](../system/cli.md) |
| SPL-5 | A verse too long for an empty box is split at the last word that fits and continues on the next slide | user | now | [planning](../system/planning.md#a-verse-too-long-for-an-empty-box) |
| SPL-6 | The fit check uses the layout's real box size and font, and matches how ProPresenter wraps text | assumption | now | [planning](../system/planning.md) |
| SPL-7 | Set the splitting mode per reference, overriding the list's default | assumption | now | [planning](../system/planning.md), [cli](../system/cli.md), [app](../system/app.md#the-selected-entry-spl-7) |
| SPL-8 | Fill slides: verses run on and a verse breaks at the last word that fits, continuing on the next slide, in one or two languages | user | now | [planning](../system/planning.md#fill-slides-fillslides), [cli](../system/cli.md), [app](../system/app.md#the-selected-entry-spl-7) |

## Output

| ID | Requirement | From | Scope | Where |
|---|---|---|---|---|
| OUT-1 | One finished `.pro` presentation from the whole list, ready to import into ProPresenter | user | now | [format](../system/format.md#writing-a-presentation-propresentationfile) |
| OUT-2 | Slides use the church's Bible theme layouts | user | now | [format](../system/format.md#writing-a-presentation-propresentationfile) |
| OUT-3 | Single language: one verse box and one reference box | user | now | [planning](../system/planning.md#the-job) |
| OUT-4 | Two languages: a verse box and a reference box per language | user | now | [planning](../system/planning.md#the-job) |
| OUT-5 | One group per reference, named after the reference in language 1 | user | now | [planning](../system/planning.md#the-deck-it-builds) |
| OUT-6 | Each group gets its own color, set in the app. Groups with the same name stay independent | user | now | [planning](../system/planning.md#the-deck-it-builds); the app's picker: [output](../designs/presentation-output.md#colors-out-6) |
| OUT-7 | Each slide's label is the verses on that slide (`Притчи 9:1-2`) | observed | now | [planning](../system/planning.md) |
| OUT-8 | Reference text on each slide: only that slide's verses (default), or the whole passage | user | now | [planning](../system/planning.md) |
| OUT-9 | Reference text only on the last slide, or no reference | observed | now | [planning](../system/planning.md#what-a-slide-holds) |
| OUT-10 | The verse number is a raised superscript at the start of each verse, and can be turned off | user | now | [planning](../system/planning.md) |
| OUT-11 | Joined verses form one paragraph, separated by a space | observed | now | [model](../system/model.md#box-text-and-the-styler-sourcesslidescoretypesetting) |
| OUT-12 | Optional blank slide at the start | user | never | [output](../designs/presentation-output.md) |
| OUT-13 | Optional translation name on the slide | observed | now | [planning](../system/planning.md#what-a-slide-holds), [app](../system/app.md#the-window), [cli](../system/cli.md#slides-cli-make) |
| OUT-14 | Put the presentation straight into a ProPresenter library, without the import step | user | never | [output](../designs/presentation-output.md#delivery-to-propresenter) |
| OUT-15 | Add the presentation to a chosen playlist through ProPresenter's network API | user | never | [output](../designs/presentation-output.md#delivery-to-propresenter) |
| OUT-18 | When the verse text uses fewer lines than the box holds, move the reference box up to sit right under the text | user | now | [planning](../system/planning.md#the-reference-box-follows-the-text-out-18) |
| OUT-16 | Open and edit existing `.pro` files | user | never | [0005](../decisions/0005-domain-model-and-one-format-module.md) |
| OUT-17 | Outputs other than ProPresenter (PowerPoint, PDF, text) | user | never | [0005](../decisions/0005-domain-model-and-one-format-module.md) |

## Themes

| ID | Requirement | From | Scope | Where |
|---|---|---|---|---|
| TH-1 | Works first with the `Basic theme` layouts | assumption | now | [model](../system/model.md#slot-presets-th-1) |
| TH-2 | Read the box sizes and fonts from the theme file | assumption | now | [format](../system/format.md#reading-a-theme-prothemefile) |
| TH-3 | Import any theme, list its text boxes, and map them to the slots | user | now | [app](../system/app.md#the-theme-sheet-th-3) |
| TH-4 | Save mappings as named presets (`RU only`, `RU + EN`) | assumption | now | [model](../system/model.md#the-presets-store-presetstore-th-4) |

## Review and preview

| ID | Requirement | From | Scope | Where |
|---|---|---|---|---|
| PRV-1 | Preview the slides before export, at their real size, with groups, labels and colors | user | now | [app](../system/app.md) |
| PRV-2 | Highlight overflow and split verses | assumption | now | [app](../system/app.md) |
| PRV-3 | Split and join slides by hand in the preview (the screen for SPL-4) | assumption | now | [app](../system/app.md#breaks-by-hand-prv-3) |

## Platform

| ID | Requirement | From | Scope | Where |
|---|---|---|---|---|
| PL-1 | A native macOS app that runs on the church's Mac mini | user | now | [0001](../decisions/0001-native-macos-app-in-swift.md), [app](../system/app.md) |
| PL-2 | Never write into ProPresenter's folders; read only copies | assumption | now | [cli](../system/cli.md#safety-pl-2); [app](../system/app.md#exporting-the-export-sheet) (the theme copy and the Export sheet's refusal) |
| PL-3 | Write for one ProPresenter version, pinned to the one installed on the development Mac (21.2 now); the app shows that version and warns when the installed ProPresenter differs | user | now | [format](../system/format.md#the-propresenter-version-propresenterversion); [app](../system/app.md#exporting-the-export-sheet) (the version line and its warning) |
| PL-5 | Write for several ProPresenter versions at once | user | never | [0005](../decisions/0005-domain-model-and-one-format-module.md) |
| PL-4 | Team members on Windows can use it | user | later | [backlog](../backlog.md) |

## Open questions

- **Mac mini:** which macOS and ProPresenter versions does it run? Are `Basic theme` and Helvetica Neue there? These set the deployment target and decide whether the fit check holds there.
