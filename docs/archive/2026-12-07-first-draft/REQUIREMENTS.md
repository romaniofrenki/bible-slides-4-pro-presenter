# Requirements: Bible Verses → ProPresenter

Status: draft for review (2026-12-07). The user decides Now / Later / Never for each item.

**Source tags.** Each item says where it comes from:
- **[U]** the user said it (HANDOFF.md §3)
- **[V]** it was seen in the screen recording (docs/video/part1–4)
- **[A]** my assumption or gap-fill, which needs your confirmation

The **Suggested** column is my proposed priority (MVP / Next / Later). It is only a suggestion; you decide.

---

## 0. The problem, as observed

Today, adding one passage to a presentation goes like this in ProPresenter's Bible panel [V]:

1. Type the reference in `Scripture Lookup`. It only works with the translation's exact book spelling (`1. Царств`, `От Матфея`). Or hover through a 3-level Book → Chapter → Verse menu that closes if the mouse slips. A verse range can't be picked from the menu, so ranges are typed by hand. [U][V]
2. Open `Options` → `Slide Options` and set the slide options:
   - checkboxes: `Show Verse Numbers`, `Break on New Verse`, `Display Translation`, `Preserve Font Color`
   - reference mode: `Verse References` / `Passage Each` / `Passage Last` / `No Reference`
   - `Theme`, `Import Library`
3. `Save As… ▾` → `Copy to Selected Presentation`. This is done one passage at a time, with no confirmation. [V]
4. Fix the result by hand:
   - **Joining short verses:** `Edit Slide`, copy the verse text from the next slide in each language, paste it, delete the extra slide, and retype the reference. That is about 10–15 precise actions per join. [V]
   - **Coloring groups:** right-click → `Group ▸` → `Edit…` → pick a color. Groups with the same name merge, so recoloring one passage recolors every other occurrence and they have to be split again by hand. [V]

Gaps in ProPresenter's own options [V]:
- With `Break on New Verse` off, text flows and **breaks mid-verse** across slides.
- With it on, every verse gets its own slide, however short.
- With two translations, `Break on New Verse` is **greyed out**, so it is always one verse per slide.
- There is no "join if it fits" option.
- Adding a second translation can fail with "All available bibles are in use…" because of per-machine license seats.

## 1. Input and reference parsing

| ID | Requirement | Src | Suggested |
|---|---|---|---|
| IN-1 | Paste a free-text list of references (one per line, or separated by `;`). | U | MVP |
| IN-2 | Supported reference forms: a single verse (`Ин 3:16`), a range (`Притчи 9:1-6`), a cross-chapter range (`Ин 3:36-4:2`), a whole chapter (`Числа 7`), and lists within one chapter (`Ин 3:16,18`). Both `-` and `–` work as range dashes. | A | MVP (single verse and range); Next (the rest) |
| IN-3 | v1: book names must match a known name or alias exactly. "Exact" means against our own alias table (RU, EN, and other translations' spellings, full and abbreviated), not against one translation's spelling. | U+A | MVP |
| IN-4 | Tolerate typos and other spellings or styles (fuzzy matching, missing dots, other abbreviations, Latin and Cyrillic mixed). | U | Later |
| IN-5 | After parsing, show a **review step**: each line is shown with how it was read (book, chapter, verses) and its status (ok / ambiguous / not found). The user confirms or corrects each line before generating. | U | MVP (simple form); Next (inline correction) |
| IN-6 | Keep the list's order and allow duplicates. A reference listed twice produces two separate groups. | V+A | MVP |
| IN-7 | Reorder, delete and insert references in the list before generating. | A | Next |
| IN-8 | Handle verse-numbering differences between translations, so that both sides show the same content in two-language mode. Research found that about 8.7% of verses change number between KJV and Synodal, mostly in Psalms; "Пс 22" (Synodal) is "Ps 23" (KJV). ProPresenter itself can't do this. A pasted reference is read in the numbering of language 1 and mapped to language 2 using the open versification mapping data. | A+R | MVP: same-number lookup plus a warning in Psalms; Next: full mapping |

## 2. Verse text source

| ID | Requirement | Src | Suggested |
|---|---|---|---|
| SRC-1 | Pick the translation for language 1, and optionally for language 2. | U | MVP |
| SRC-2 | Translations seen in use: `Russian Synodal Translation` (primary, public domain), `21st Century King James Version (KJ21)` (free download in ProPresenter, but copyrighted; projecting it in a service is fine, bundling it is not), and the licensed `Новый Русский Перевод` and `Свята Біблія: Сучасною мовою`. | V+R | — |
| SRC-3 | Verse text comes through **one source interface** with interchangeable backends: (a) the Bibles installed in ProPresenter (the local `.rvbible` files are ZIP + SQLite and readable), (b) bundled public-domain data (RST, KJV, WEB, …), (c) a file the user supplies. The text of copyrighted translations is never bundled. | R | MVP: (a) and/or (b) |
| SRC-6 | Clean up source text: RST Psalm headings `^^…^^`, `--` → em dash, `` `quotes' `` → «», `[added words]` (keep / strip / italic), and KJ21's trailing newlines. | R | MVP (basic); the options are Next |
| SRC-4 | Works offline at the venue (the Mac mini may have no reliable internet during a service). | A | MVP |
| SRC-5 | Book names in the output are localized per translation (`Притчи 9:1-6` / `Proverbs 9:1-6`), as ProPresenter does. | V | MVP |

## 3. Output: the presentation

| ID | Requirement | Src | Suggested |
|---|---|---|---|
| OUT-1 | Produce **one complete presentation** from the whole list, ready to import into ProPresenter. | U | MVP |
| OUT-2 | Slides use the user's **existing Bible theme**. Seen: theme `Basic theme`, layouts `BibleVerses Regular` (single) and `BibleVerses Double L…` (two languages), 1920×1080, transparent background. | U+V | MVP |
| OUT-3 | **Single language** uses 2 text boxes: `bibleVerse` (verse) and `Reference`. | U+V | MVP |
| OUT-4 | **Two languages** use 4 text boxes: `bibleVerse_main`, `reference_main`, `bibleVerse_de`, `reference_de`. The `_de` boxes are the "second language" slot and held English in the video. Names must be kept exactly, because stage layouts such as "Current MainLang + Message" probably depend on them. | U+V | MVP |
| OUT-5 | Each reference becomes one **group** named after the reference in language 1 (e.g. `Притчи 9:1-6`). | U+V | MVP |
| OUT-6 | Each group can have its **own color**. A group that repeats a name still gets its own identity, so that recoloring one never recolors another. | U+V | MVP (color chosen in the app); Next (automatic palette) |
| OUT-7 | Per-slide **labels** match what ProPresenter does: the verses on that slide (`Притчи 9:1`; on a joined slide, `Притчи 9:1-2`). | V+A | MVP |
| OUT-8 | The **reference text on the slide** offers modes like ProPresenter's: whole passage on every slide (`Passage Each`, the user's current setting), only the verses on this slide, whole passage on the last slide only, or none. | V+A | MVP: Passage Each + "verses on this slide"; others Next |
| OUT-9 | Superscript verse numbers inside the verse text (`Show Verse Numbers`), switchable. | V | MVP |
| OUT-10 | Joined verses go in one paragraph, separated by a space (as the user did by hand). | V+A | MVP |
| OUT-11 | Optional blank slide at the start (the user's presentation "Test" starts with one). | V+A | Later |
| OUT-12 | Deliver the output as a `.pro` file to drag into ProPresenter or import, and/or write it straight into a chosen library. Whether to append to an existing presentation instead of creating a new one is an open question (Q5). | A | MVP: file; Later: direct |
| OUT-13 | Optional translation name on the slide (like `Display Translation`). | V | Later |
| OUT-14 | Use ProPresenter's local network API (port 58098; it is read-only for content) to check that the import worked, to show ProPresenter's own slide thumbnails, and to add the imported presentation to a playlist. Only calls on an allow-list may be used, because some API calls have side effects on screen. | R | Later |

## 4. Slide-splitting flows

All splitting behaviors are **optional settings** [U]. The same modes exist for one and two languages. In two-language mode, a "fits" check must pass for **both** translations at once [U].

| ID | Mode | Single language | Two languages | Suggested |
|---|---|---|---|---|
| SPL-1 | **One verse per slide** | 1 verse, 1 slide [U] | 1 verse, 1 slide, each language with its own reference [U] | MVP |
| SPL-2 | **Join if it fits:** the next verse joins the current slide if *all of it* fits in the text box; otherwise it starts a new slide [U] | check one box | check both boxes [U] | MVP |
| SPL-3 | **Join one-line verses only:** only verses that each fit on one line are combined [U] | yes | one line in *both* languages [A] | Next |
| SPL-4 | **Manual:** per verse, choose new slide / join previous / its own slide alone [U] ("heavy") | yes | yes | Later (but the data model supports it from MVP) |
| SPL-5 | **One verse too long for an empty box.** This happened with `Числа 7:13`: ProPresenter splits it mid-verse. Options are to split at a sentence or clause boundary, flag it for the user, or shrink the text. | A | A | MVP: flag plus split at a sentence boundary |
| SPL-6 | The "fits" check uses the theme's real box size and font: Helvetica Neue Regular, 90 pt single-language / 75 pt two-language, `Scaling: None`. It must match how ProPresenter itself wraps text. | V+A | | MVP |
| SPL-7 | The mode can be set for the whole list and overridden per reference. | A | | Next |

## 5. Preview and review

| ID | Requirement | Src | Suggested |
|---|---|---|---|
| PRV-1 | Preview the slides before export: each slide shows the text in the box at the real geometry, with groups, labels and colors. | U | MVP (simple); Next (theme-accurate rendering) |
| PRV-2 | In the preview, split or join slides by hand (this is how SPL-4 would be reached). | A | Later |
| PRV-3 | Highlight overflow and any verse that was split. | A | MVP |

## 6. Themes and mapping

| ID | Requirement | Src | Suggested |
|---|---|---|---|
| TH-1 | v1 can be wired to the user's `Basic theme` Bible layouts. | U+A | MVP |
| TH-2 | **Import ProPresenter themes**, list their text boxes, and **map them** to roles (verse / reference × language 1 / language 2). This matches ProPresenter's own `Verse` / `Reference` dropdowns per translation row. | U+V | Next |
| TH-3 | Read box geometry and font from the theme automatically, rather than configuring it by hand. | A | Next |
| TH-4 | Save mappings as named presets (e.g. "RU only", "RU + EN"). | A | Next |

## 7. Platform and operation

| ID | Requirement | Src | Suggested |
|---|---|---|---|
| PL-1 | Runs on the church's **Mac mini** (the licensed Bible seats list `Mac mini - Projector`), next to ProPresenter. | U+V | MVP |
| PL-2 | Native macOS vs multi-platform, and browser UI vs full app: to be decided in the architecture doc. | U | — |
| PL-3 | Other operators' machines include Windows (`DESKTOP-J5EAR3B` holds Bible seats). Is cross-platform use wanted? | V+A | Open question |
| PL-4 | Never corrupt the user's ProPresenter library. Generated files are validated, and nothing is written into the library without an explicit action. | A | MVP |
| PL-5 | Keep working after ProPresenter updates: the installed version is `ProPresenter 14.20.03`, and the file format may change. | A | MVP (version check) |

## 8. Open questions for the user

1. **Reference on joined slides:** should it show the whole passage (`Притчи 9:1-6`, what ProPresenter does with Passage Each) or only that slide's verses (`Притчи 9:1-2`, which you typed by hand once)?
2. **Group colors:** do you pick a color per group, or should the app cycle through a palette automatically? Does a color have a meaning (e.g. OT vs NT, or the preacher)?
3. **Translations:** which pairs do you actually use? RU Synodal + English KJ21? Ukrainian? Which English translation?
4. **Theme files:** may we read your `Basic theme` from `~/Documents/ProPresenter/Themes` (read-only), and are its box names fixed?
5. **Output target:** a new `.pro` presentation for each service, or append to an existing presentation or playlist?
6. **Verse too long for one slide:** split at a sentence boundary, shrink the text, or flag it and let you decide?
7. **Who uses it:** only you on the Mac mini, or other team members on Windows too?
8. **Blank first slide**, translation name on the slide: wanted?
9. **Verse source:** read the Bibles already installed in ProPresenter, or bundle public-domain texts, or both? Is Ukrainian needed, and which translation? Is a modern Russian translation needed?
10. **Numbering:** in two-language mode, are the references you paste always in Russian/Synodal numbering?
11. **Text clean-up:** `[added words]` in brackets: keep, remove, or italic? Convert quotes to «»? Keep Psalm headings?
12. **ProPresenter API:** may the app talk to the running ProPresenter (read-only, plus adding to a playlist)?

---
Source tag **[R]** = research finding (docs/research/pro-format.md, docs/research/bibles-api-parsing.md).
Environment: ProPresenter is installed as "ProPresenter 14.20.03.app", but the app reports version **21.2**; it is the same `.pro` format family as PP7.
