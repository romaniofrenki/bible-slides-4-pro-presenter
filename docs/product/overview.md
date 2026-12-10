# Overview

A native macOS app. You paste a list of Bible references and pick one or two translations. The app writes a finished ProPresenter presentation that uses the church's own Bible theme. Each reference becomes one colored group, and the verses are split across slides the way you choose.

## The problem

Before each service, the ProPresenter team receives a list of the verses the sermon will mention. Today each passage is entered one at a time in ProPresenter's Bible panel ([current workflow](../research/2026-12-07-current-workflow.md)):

- **Lookup is strict.** The book name must match the translation's exact spelling (`1. Царств`, `От Матфея`). The alternative is a three-level hover menu that closes as soon as the mouse slips. A verse range can't be picked from it and has to be typed.
- **The split options are poor:**
  - With `Break on New Verse` off, verses are cut mid-sentence across slides.
  - With it on, every verse gets its own slide, however short.
  - With two translations, it is forced on.
  - There is no option to join verses when they fit.
- **Joining verses by hand is slow.** It takes 10–15 precise actions per join in the slide editor: copy the text in each language, paste it, delete the extra slide, then retype the reference.
- **Coloring groups is fiddly.** It takes about 5 clicks per group, and groups with the same name share their color. Recoloring one passage recolors every other occurrence of it.

## Users

- **Main user:** the operator who prepares the slides before a service, alone, on the church's Mac mini.
- **Other team members:** some use Windows PCs. Whether they need the app is open ([scope](scope.md), PL-4).

## Environment

| What | Value |
|---|---|
| Machine | Church Mac mini (`Mac mini - Projector`); development on a MacBook |
| ProPresenter | 21.2. The app folder is still named "ProPresenter 14.20.03"; the file format is the same family as ProPresenter 7 ([format](../research/2026-12-07-pro-file-format.md)) |
| Theme | `Basic theme`. Single language: layout `BibleVerses Regular`, boxes `bibleVerse` and `Reference`. Two languages: layout `BibleVerses Double Lang`, boxes `bibleVerse_main`, `reference_main`, `bibleVerse_de`, `reference_de`. The `_de` boxes are simply the second-language slot. Slides are 1920×1080, with white Helvetica Neue on a transparent background |
| Translations in use | `Russian Synodal Translation` (main). Licensed seats on other machines: `Новый Русский Перевод` and `Свята Біблія: Сучасною мовою`. `KJ21` installed for testing |

## Platform

Native macOS app in Swift with a SwiftUI window ([0001](../decisions/0001-native-macos-app-in-swift.md)). The app builds the slides itself, as a finished `.pro` file ([0002](../decisions/0002-output-is-a-pro-file.md), proposed). How the file reaches a library or playlist is still open. Verse text comes from public-domain translations bundled with the app, starting with the Russian Synodal ([0003](../decisions/0003-bundled-public-domain-translations.md)).

## Constraints

- **ProPresenter's files are off-limits.** Never write into ProPresenter's folders. Theme files are read from copies.
- **Licensing.** Bible text under copyright is never bundled or committed ([bible sources](../research/2026-12-07-bible-sources.md)).
- **Open source.** The code and docs are MIT-licensed ([LICENSE](../../LICENSE)); third-party parts keep their own terms ([notices](../../THIRD-PARTY-NOTICES.md)). The GitHub repo is public.
- **Offline.** The app works without internet at the venue.
- **Fit accuracy.** "Fits in the box" must match how ProPresenter on the Mac wraps the text, or else warn.

## Terms

| Term | Meaning |
|---|---|
| Group | A run of slides in a presentation, with a name and a color. Here: one per reference |
| Label | The per-slide caption under a thumbnail (e.g. `Притчи 9:1`) |
| Layout | A slide inside a theme (`BibleVerses Regular`); the generated slides are copies of it |
| Text box | A named element on a layout (`bibleVerse`) |
| Slot | The role a text box plays: verse or reference, for language 1 or language 2 |
| Passage | The verses of one reference, aligned across the chosen translations |
| Reference | What one entry of the pasted list asks for: a book and its verses. A line can hold several, separated by `;` |
| Translation | One text of the Bible, with its own book names, numbering and wording (`Russian Synodal`, `KJV`) |
| Edition | One publisher's version of a translation. Editions of the Synodal differ in wording, punctuation and a few verse numbers |
| Numbering | How a translation numbers chapters and verses. Synodal Psalm 22 is KJV Psalm 23 |
| Verse unit | One row of a passage: the verses that belong together across the chosen translations. Usually one verse each; none or several where the numbering differs |
