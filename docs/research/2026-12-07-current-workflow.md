---
date: 2026-12-07
kind: evidence
---

# Current workflow: Bible slides in ProPresenter

The user recorded a 3:55 screen capture of ProPresenter 7 on macOS on 2026-12-07 (the recording isn't in the repo). Four agents logged it in four overlapping one-minute parts. In it the user looks up two passages in the Bible panel (`Числа 7:12-14` and `Притчи 9:1-6`) and copies them into the presentation `Test`. Then they switch to a two-language layout, install an English Bible as the second translation, and copy `Притчи 9:1-6` twice more. They join two verses by hand in the editor and finally recolor each group. Every finding below was seen on screen (`confirmed`) unless it is marked `likely` or `unverified`.

## Workflow

1. In the playlist `temp`, select the target presentation `Test` (library `Другое`). Open the Bible panel with the toolbar button `Bible`.
2. Pick a book in the `Scripture Lookup` ▾ menu (Book ▸ Chapter ▸ Verse). Clicking a chapter loads the whole chapter (`Числа 7:1-89`), and clicking a verse loads one verse (`Притчи 9:1`).
3. Type the range end into the field by hand (`Числа 7:12-14`, `Притчи 9:1-6`) and press Enter. The preview grid regenerates.
4. Optionally tick `Options` ▸ `Slide Options` ▸ `Break on New Verse`.
5. Choose `Save As… ▾` ▸ `Copy to Selected Presentation`. The passage is appended to `Test` as a new group. Nothing confirms the copy.
6. For two languages: in `Options` ▸ `Theme`, open `Basic theme` and choose the layout `BibleVerses Double L…`. Install a second Bible under `Options` ▸ `Bibles` ▸ `Free`, then press `+` to add a second translation row. Map that row's `Verse` and `Reference` to the second pair of text boxes, and copy again.
7. To join a short verse to the one before it: right-click the slide ▸ `Edit Slide`, copy the verse text, and paste it at the end of the previous slide (once per language). Delete the leftover slide, and fix the reference box by hand if wanted.
8. To color a group: right-click its first slide ▸ `Group ▸` ▸ `Edit…`, then pick a color from the swatch palette. Repeat for every group.

## UI reference

**Bible panel.** Toolbar tooltip: "Create slides and presentations from the Bible".
- **Row 1:** the combo field `Scripture Lookup` with a ▾ book menu, a `Search` field with a ▾ scope selector (not used), and `Options`.
  - The book menu uses the translation's own book names (`1. Царств`, `От Матфея`, `Песня Песней`).
  - The New Testament books are below a scroll arrow.
  - Enter shows a blue progress bar with an ⊗ cancel button.
- **Footer:** `< Verse   Verse >` (not used).
- **Bottom bar:** `Save As… ▾`, greyed while there are no results.

**Translation rows.** One row per translation: `<translation popup>` · `Verse` popup · `Reference` popup · `License` · `+` on the first row, `—` on added rows.
- **`+`:** with no free installed Bible, it shows the alert "All available bibles are in use." / "If you would like to add another translation, please install more bibles." / `OK`.
- **Default of a new row:** the new row came up with `21st Century King James Version` and `None` / `None`. Why that Bible was preselected is `unverified`; most likely it was the only unused installed one.
- **`Verse` / `Reference` popups:** they list every text box of the current layout by name, each with a thumbnail that highlights the box in yellow, plus `None`. Boxes already used in another row are greyed out.
- **Layout change:** switching the layout remaps row 1 automatically (`bibleVerse` → `bibleVerse_main`, `Reference` → `reference_main`).

**Options ▸ `Slide Options`.** As set in the recording:
- **Checkboxes:**
  - ☑ `Show Verse Numbers`: superscript numbers inline, `¹Премудрость…`.
  - `Break on New Verse`: off at first, on from 01:00.
  - ☐ `Display Translation`.
  - ☐ `Preserve Font Color`.
- **Reference radios:** `Verse References`, ◉ `Passage Each`, `Passage Last`, `No Reference`.
  - `Verse References` looked greyed while `Break on New Verse` was off (`likely`).
  - What `Passage Last` and `Verse References` produce was not shown.
- **`Theme`:** a thumbnail with a ▾ that opens a two-level picker (theme ▸ layout).
- **`Import Library`:** `Другое`. This is `likely` where `Save As...` stores new presentations.

**Options ▸ `Bibles`.**
- **Tabs:** segmented `Purchased` / `Free`, and a `Get Bibles...` button at the bottom.
- **`Free`:** grouped by language, with an `Install` button per Bible that turns into `Remove` once installed. `21st Century King James Version (KJ21)` was installed in about 4 s.
- **`Purchased`:** see [Licenses and seats](#licenses-and-seats).

**`Save As… ▾` menu:** `Save As...`, `Copy to Selected Presentation`, `Save to Playlist ›`. Only the middle item was used.

**Slide context menu (Show view):** `Quick Edit`, `Edit Slide`, `Disable`, `Themes ›`, `Transitions...`, `Hot Key...`, `Go to Next Timer...`, `Add Action ›`, `Add Media Action...`, `Group ›`, `Label ›`, `Copy Text Style`, `Paste Text Style`, `Cut`, `Copy`, `Paste`, `Delete`.
- **`Group ›` submenu:** `Edit…`, `Ungroup`, then the global song groups with color squares, then `Settings`. The song groups are `Verse`, `Verse 1`–`6`, `Chorus`, `Chorus 1`–`4`, `Bridge`, `Bridge 1`–`3`, `PreChorus`, `Tag`, `Intro`, `Ending`, `Outro`, `Interlude`, `Vamp`, `Turnaround`, `Blank`, `PostChorus`.
- **`Group ›` ▸ `Edit…` popover:**
  - a name combo box, prefilled and selected, with a ▾ list;
  - a color swatch that opens a 19-color palette (6 blues; reds, crimsons and purples; dark purple, magenta, red, olive-yellow, olive, green; black);
  - a color-wheel button for a custom color;
  - ☐ `Save to global groups`, never ticked.
- **New groups:** they have no color, so their footer is dark grey.

**Editor inspector.**
- **Tabs:** `Presentation` / `Slide` / `Build` for a slide, and `Shape` / `Text` / `Build` for a text object.
- **`Presentation` tab:** `Background` ☐, `Size` `1920 x 1080`, `Transition` `Choose Transition`, `Copyright` with `Show On Screen` ☐, and empty `Title`, `Artist`, `Author`, `Album`, `Publisher`, `Year`, `CCLI #`, `Artwork`.
- **`Text` tab:** `Copy Style`, `Paste Style`, font, weight and size, B/I/U/S, `Capitalization` `None`, `Text Color` white, `Scaling` `None` (no shrink to fit), `Line Transform` `None`, horizontal and vertical alignment. ☐ `Stroke`, `Shadow`, `Lines Only`, `Scrolling`, `List`, `Linked Text`.
- **`Shape` tab:** `Position`, `Size`, `Transform` 0°, `Opacity` at maximum. ☐ `Fill`, `Stroke`, `Shadow`, `Feathering`, `Visibility`.

## Theme

- **Theme and its layouts:** the theme is `Basic theme`, one of `Basic theme`, `Black`, `Countdowns`, `Golden Ticket`, `Influence`, `Lovin It`, `UNITED`, `VIBIN PIXELS - Pin…`, `Vivid Dark`. Its layouts (theme slides, names truncated as shown) are `(MAIN) Lyrics Caps D…`, `(MAIN) Lyrics Caps 85`, `Double Lang DE-main`, `Lyrics Caps Double L…`, `Double Lang DE-mai…`, `v2 Double Lang`, `v2 Double Lang DE-…`, `Lyrics Caps 90`, `Lyrics Regular`, `BibleVerses Referenc…`, `BibleVerses Regular`, `BibleVerses Double L…`, `Yellow`, `Doesn't work(all-in-o…`, `Lyrics4Live`, `BibleVerse4Live`.
- **Slide:** 1920 × 1080, no background (transparent), white text, Helvetica Neue Regular.
- **Names of the layout and its boxes:** the full name of `BibleVerses Double L…` is `unverified`. Its thumbnail shows the placeholder text `bibleVerse` / `Reference` twice, which is not the same as its object names.
- **Stage layouts:** the stage panel lists `Stream_Lyrics: Lyrics4Live (incl doublelang)` and `Stage Screen: Current MainLang + Message`. Whether they read the `…_main` boxes by name is `unverified`.

| Layout | Text box | Font size | Geometry (px) | Alignment |
|---|---|---|---|---|
| `BibleVerses Regular` | `bibleVerse` | 90 | X 46.8, Y 54.8, W 1826.4, H 676.3 | left, top |
| `BibleVerses Regular` | `Reference` | 80 | W ≈1826, H 144, below the verse; y ≈750–900 is an estimate (`unverified`) | right, middle |
| `BibleVerses Double L…` | `bibleVerse_main` | 75 | W 1862 (`unverified`, see [Conflicts](#conflicts-between-the-sources)), H 458; top block | left, top |
| `BibleVerses Double L…` | `reference_main` | not read | thin line, middle | right |
| `BibleVerses Double L…` | `bibleVerse_de` | not read | lower block | left (`likely`) |
| `BibleVerses Double L…` | `reference_de` | not read | thin line, bottom | right |

The `_de` boxes held English (KJ21), so the suffixes name slots, not languages.

## Naming, labels and splitting

- **Group:** one group per copy, named with the passage in the row-1 translation (`Притчи 9:1-6`, `Числа 7:12-14`), even in two-language mode. Copying the same passage again adds another group with the same name; nothing is deduplicated.
- **Slide label:** with `Break on New Verse` on, each slide's label is its own verse (`Притчи 9:1` … `Притчи 9:6`). With it off, every slide's label is the whole passage (`Числа 7:12-14`). The label shows on the right of the thumbnail and as a hover tooltip; the group name shows on the left of the group's first slide only.
- **Reference box with `Passage Each`:** the whole passage on every slide, also on slides with one verse. Each translation gets its own book name (`Притчи 9:1-6` / `Proverbs 9:1-6`).
- **Split with `Break on New Verse` off:** the text flows until the box is full, then continues on the next slide, **mid-verse**. Verse 13 of `Числа 7` and verse 4 of `Притчи 9` were each cut across two slides.
- **Split with `Break on New Verse` on:** exactly one verse per slide, however short. Short verses fill 1–2 lines and leave most of the slide empty. How a verse that overflows the box is handled was not shown.
- **Two translations:** `Break on New Verse` is ☑ and greyed out (`confirmed`). In practice this forces one verse per slide (`likely`). It means verses can only be joined by hand.
- **Manual edits:** a hand join changes neither the label nor the reference. The label stays at the first verse (`Притчи 9:1`), and the reference stays `Притчи 9:1-6` unless typed over.

## The presentation `Test` at the end

| Slides | Group | Layout | Content | Reference box | Labels |
|---|---|---|---|---|---|
| 1 | `Group` (the default group of a new presentation) | none | empty | none | none |
| 2–3 | `Числа 7:12-14` | Regular | verses 12–14, verse 13 split mid-verse | `Числа 7:12-14` | `Числа 7:12-14` on both slides |
| 4–9 | `Притчи 9:1-6` | Regular | 4 = verses 1+2 joined by hand; 5 = verse 2 again (the leftover was not deleted); 6–9 = verses 3–6 | 4: `Притчи 9:1-2` (typed by hand); 5–9: `Притчи 9:1-6` | `Притчи 9:1` … `Притчи 9:6` |
| 10–15 | `Притчи 9:1-6` | Double | one verse per slide, RU over EN | `Притчи 9:1-6` / `Proverbs 9:1-6` | `Притчи 9:1` … `Притчи 9:6` |
| 16–20 | `Притчи 9:1-6` | Double | 16 = verses 1+2 joined by hand in both languages (the verse-2 slide was deleted); 17–20 = verses 3–6 | `Притчи 9:1-6` / `Proverbs 9:1-6`, not edited | 16: `Притчи 9:1`; 17–20: `Притчи 9:3` … `Притчи 9:6` |

The joins put a space between the verses, in the same paragraph. The final colors were: slides 2–3 blue, 4–9 magenta, 10–15 green, 16–20 olive-yellow.

## Pain points

1. **The book menu is deep and fiddly.** It is a three-level hover menu, and it cannot pick a range. The range end must be typed by hand (about 5 s with corrections for `Числа 7:12-14`). Clicking a chapter first loads the whole chapter, 89 verses for `Числа 7`.
2. **References go in one at a time.** For each passage: select the presentation in the playlist, look it up, then `Copy to Selected Presentation`. Nothing confirms the copy, and copying the wrong selection or copying twice fails silently.
3. **Neither split mode fits whole verses.** The default cuts verses mid-sentence, and `Break on New Verse` leaves short verses on mostly empty slides.
4. **Joining verses by hand is slow and error-prone.** It takes about 10 actions or 15 s per join and per language. One leftover slide was not deleted (duplicate verse 2 on slide 5), and a stray shortcut opened Spotlight. References and labels stay stale unless typed over by hand.
5. **Two-language setup takes many small steps:** the layout picker (two levels, truncated names), `+`, then two box popups per row. The `+` failed three times before the user found the seat problem.
6. **Coloring takes about 5 clicks per group.** New groups have no color.
7. **Recoloring merges same-named groups.** Recoloring the `Притчи 9:1-6` group at slide 4 turned slides 4–20 magenta and hid the group names on slides 10 and 16, so the three runs showed as one group. It took two more `Edit…` rounds (slides 10 and 16) to separate them. Seen: `confirmed`. That ProPresenter treats same-named groups as one is `likely`. Whether groups that aren't next to each other behave the same way is `unverified`.

## Licenses and seats

- **Installed on the recording machine:** `Russian Synodal Translation`, which is not in the `Purchased` list (free: `likely`), and `21st Century King James Version (KJ21)`, installed from `Free` during the recording.
- **Purchased:**
  - `Новый Русский Перевод (New Russian Translation)`: `In Use By DESKTOP-J5EAR3B`.
  - `Свята Біблія: Сучасною мовою (Ukrainian Holy Bible: Easy-to-…)`: `In Use By Mac mini - Projector` and `In Use By DESKTOP-J5EAR3B`.
  - Every row has `Install` greyed out.
- **The recording machine is not `Mac mini - Projector` (`likely`).** It had neither purchased Bible installed, and `+` found no free Bible before KJ21. A machine holding the Ukrainian seat would have offered it. One part of the source log claimed the recording machine is the Mac mini; this contradicts that.

## Conflicts between the sources

- **90 pt vs 75 pt.** No conflict: these are different layouts. 90 pt (box H 676) is `bibleVerse` in `BibleVerses Regular` (slide 5, 01:19). 75 pt (box H 458) is `bibleVerse_main` in the double layout (slide 17, 02:46).
- **Width 1826 vs 1862.** `1826,4` was read from the `Shape` tab and the status bar of the Regular layout. `1862` was read only from the status bar of the double layout. The two may be a digit swap; the double layout's width is `unverified`.
- **Slide count, 21 vs 20.** No conflict: part 3 counted 21 before the user deleted slide 17 at 02:58, and part 4 counted 20 after.
- **Slide 4's `Притчи 9:1-2`.** Parts 3 and 4 guessed where it came from. Part 2 shows that the user typed it by hand at 01:26.
- **Recording machine.** Part 3 says "the target computer is `Mac mini - Projector`". The seat evidence above points the other way.
