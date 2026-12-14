# The new look

The app looks like ProPresenter's own booth screen: dark, dense, and with every slide shown as ProPresenter will show it after the import, so the operator reads the deck the way they read ProPresenter.

Covers: no new row. It restyles what PRV-1, PRV-2, IN-6 and OUT-6 already build, and changes the colors OUT-6 writes into the file.

The user's complaint about the current app is "too plain and gray"; the list being hard to scan and the preview not being central are smaller problems. The user chose mockup 11b, the "ProPresenter companion" with rounded controls, out of eleven:

- **The mockup:** [11b-companion-rounded.html](assets/new-look/11b-companion-rounded.html), drawn at 1440 × 900 (a 1400 × 860 window) in [11b-companion-rounded.png](assets/new-look/11b-companion-rounded.png). The mockup's slide text is the public-domain Russian Synodal.
- **Where its rounded controls come from:** mockup 01, [01-native-focus.html](assets/new-look/01-native-focus.html) ([picture](assets/new-look/01-native-focus.png)).

![Mockup 11b](assets/new-look/11b-companion-rounded.png)

## Design

The surface is an Operate surface on a native platform: the operator completes a task, so scanability, native controls and the booth's lighting outrank expression. The character comes from the product itself: the label bars and tinted group headers are what ProPresenter will show.

### The world

- **Dark always**, like ProPresenter: the window, its sheets and its pictures use the dark appearance whatever the system's setting.
- **Four surfaces**, each a named token in one file of the views (`Look`), never a literal color in a view:

| Token | Value | Where |
|---|---|---|
| `ground` | `#121214` | the slide grid, behind the thumbnails |
| `pane` | `#1A1A1D` | the Review column, the right column, the status bar |
| `raised` | `#232327` | the toolbar's band, a sheet's groups |
| `control` | `#34343A` | a capsule's or a pop-up's fill where the system draws none |
| `rule` | white at 8 % | a line between parts of a pane; between panes the system's divider |
| `amber` | `#FFC04D` | the issue color: the warning mark, the issue capsule, an issue row's words, the no-slides strip |
| `amberFill` | amber at 10 % | an issue row's and the issue capsule's tint; its edge amber at 40 % |

- **Text** keeps the system's label colors (`.primary`, `.secondary`, `.tertiary`), which the dark appearance makes light; on a group color the text is white. The mockup's own greys (`#F2F2F4`, `#A8A8B0`, `#8E8E96`) are within a step of them.
- **Accent:** the system accent color (the user's choice; its default blue is the mockup's `#2F74E8`): the Export capsule, the selected row, focus rings, the slider.
- **Type:** the system font through the text styles. The mockup's 11 / 12 / 13 / 15 pt are `.subheadline`, `.callout`, `.body` / `.headline` and `.title3`. Counts and slide numbers use monospaced digits.
- **Corners:** 8 for rows and the no-slides strip, a capsule (half the height) for toolbar groups, group headers, the add field; 4 for a thumbnail; 6 to 7 for pop-ups (the system's).
- **Spacing** on a 4 pt grid: 16 at a pane's edge, 12 between thumbnails, 16 between groups, 8 between a header and its slides.

### The group colors: ProPresenter-like

`Palette.standard`, the colors the groups take in the app and in the exported file alike, becomes eight saturated colors in the register ProPresenter draws its label bars in, each with at least 4.5:1 contrast for white label text:

| # | Name | Hex | White text |
|---|---|---|---|
| 1 | Red | `#C62839` | 5.6:1 |
| 2 | Blue | `#2563D9` | 5.4:1 |
| 3 | Green | `#2E7D32` | 5.1:1 |
| 4 | Purple | `#7B3FC4` | 6.3:1 |
| 5 | Orange | `#B85000` | 5.0:1 |
| 6 | Teal | `#00796B` | 5.3:1 |
| 7 | Magenta | `#B0287A` | 6.1:1 |
| 8 | Olive | `#7D6F00` | 5.1:1 |

The first four are the mockup's. They are approximations of ProPresenter's defaults (see Decisions), and the user may supply exact values.

### The window

At 1280 × 800 (the default) and down to 1000 × 700, left to right, as the mockup:

```
┌ toolbar: [New List | Add Reference] [Undo | Redo]  ‹1 issue | Next Issue›  [Inspector] [Export…] ┐
├ Review ──────────┬ slide grid ──────────────────────────┬ Preview ───────────────────┤
│ 5 references     │ (Ин 3:16–17  От Иоанна 3:16–17 · 2)  │ the selected slide, large  │
│ ■ Ин 3:16–17   2 │ [slide][slide]                       │ ▬ label ▬▬▬▬ Slide 1 of 2  │
│ ⚠ Нечто 1:1  Issue│ ┄ ⚠ Нечто 1:1 No book … ┄ No slides ┄ │ От Иоанна 3:16  Fits on …  │
│ ( + Add a reference ) │ …                                │ Inspector: pop-ups          │
├──────────────────┴ status: theme · preset · counts  ─○─ ┴────────────────────────────┤
```

- **The toolbar** holds the same items as now, in rounded capsule groups: `New List | Add Reference`, `Undo | Redo`, the issue capsule `⚠ 1 issue | Next Issue` in amber (only while there is an issue, in the middle), `Inspector`, and `Export…` as the one prominent capsule in the accent color. Each button keeps its icon and name, its menu item and shortcut, its help and its VoiceOver label. The groups are the system's toolbar grouping where the system draws capsules, and a `ControlGroup` or one small reusable style otherwise; no control is drawn by hand. The window shows its title, `Bible Slides`, at the toolbar's leading edge as the mockup does.
- **The Review column** (`pane`), about 256 wide: the heading `Review` with the count `5 references` at its trailing edge, then the list as a library column. A row: the group's color as a 12 pt rounded square (a warning mark in its place for an entry that needs attention, nothing while nothing is planned), the reference as typed in semibold, the slide count at the trailing edge (`2 slides`, `.subheadline`, tertiary), and under them how it was read, in language 1's book name (`От Иоанна 3:16–17`, `.callout`, secondary; left out when it is the same text). An entry that needs attention is tinted amber (`amberFill`, an amber edge, 8 corners) with `Issue` in amber at the trailing edge and its sentence in amber under the reference. The marks, the pins, the candidates and editing in place stay as they are. The selected row is the system's selection. Under the rows, the add field as a capsule with a `+` and the prompt `Add a reference`, and its `Add` button and `Typed in` as now.
- **The slide grid** (`ground`), between: each group under a rounded header tinted in its color (the color at 30 % over `ground`, its edge at 70 %): the color as a 10 pt square (the color well's button), the reference as typed in semibold white, then `От Иоанна 3:16–17 · 2 slides`; the marks' line under it when there are marks. Each slide is its picture with 4 corners and, under it, a label bar in the group's color, 20 high: the slide's label in white semibold at its leading edge, the slide's running number in the deck at its trailing edge, and the marks' icons before the number, in white. An entry that gives no slides shows in its place, in list order, as a dashed amber strip 36 high: the warning mark, the reference as typed in amber semibold, its sentence, and `No slides` at its trailing edge; a click selects the entry in the list. The selected slide's ring is white, 2 pt with a 2 pt gap, while the grid has the keys, and grey otherwise. The large slide (Space) and breaks by hand stay in the grid's place as now.
- **The status bar** (`pane`, 32 high, under the grid only): the theme's name, the preset in use and the counts (`Basic theme • BibleVerses Regular • 4 groups, 9 slides`, `.subheadline`, secondary), and at its trailing edge the thumbnails' size slider between a small and a large slide icon. It replaces the preview's footer; what else the footer held moves here.
- **The right column** (`pane`), 376 wide (360 to 420), is the inspector column: on top `Preview` with the layout's size (`1920 × 1080`) at its trailing edge, the selected slide drawn at the column's width with its label bar (`Ин 3:16`, `Slide 1 of 2`), and under it the group's name and the fit in words (`Fits on the slide`, or the slide's first mark in words, `Verse box: overflow, 2 lines hidden`, in amber); then `Inspector`: the list's settings and the entry's, as now, in compact rows with the label in a 112 pt column and rounded pop-ups. With no slide selected the Preview part says why (the preview's empty text). On Paste only the Inspector part shows. `Inspector` (⌥⌘I) shows and hides the whole column; it is open at launch.
- **The problem bar** keeps its place over the grid, in `amberFill` with the amber mark.

### Paste and the sheets

- **Paste** takes the dark world as it is: the text area on `ground`, the settings row and `Read the List` as now.
- **The Export sheet and the Translations sheet** take the dark world: their groups on `raised` with 8 corners, the amber mark and amber words for refusals and warnings, `Save` and `Done` the prominent buttons. Their layout and words stay.
- **The theme sheet** gets the new colors and type through the shared tokens only: a separate piece of work reworks it into "one slide's template", and owns its layout.
- **The builder panel** takes `pane` and the tokens; its layout stays.

### The model's part

As everywhere in the app, the views compute nothing ([app](../system/app.md#the-model)); the new words and places come from the model, each with a view-free test:

- the Review heading's count (`5 references`, `1 reference`);
- a row's first line (the reference as typed) and second (as read, nil when the same text), and `Issue`;
- the grid's items in list order: a group, or an entry with no slides (its typed text and sentence);
- each slide's running number in the deck (the preview already numbers them);
- the status bar's parts: the theme's name, the preset in use for the list's language count, the counts;
- the right column's preview: the layout's size in words, `Slide 1 of 2`, the group's name, the fit in words and whether it warns.

### The screenshot walk

The walk's light and dark pairs collapse into one picture each, the dark one under the plain name (`03-workspace`, no `-dark`). It gains `80-new-look`: the mockup's list (`Ин 3:16-17`, `Пс 22:1-6`, `Нечто 1:1`, `Рим 8:28`, `Мф 5:3-10`) at the mockup's window size, 1400 × 860, the first slide selected, to compare with the mockup side by side.

### Not carried over from the review

The review of the eleven mockups suggested extras for 11. Taken: the fit in words beside the preview (already in 11b), and words beside every colored signal (`Issue`, `No slides`). Not taken, because they would change 11b: a tinted sidebar ground, count tiles, buttons inside the no-slides strip, matching numbers between the list and the deck, a hatched strip, and a resizable preview.

## Decisions

| What | Why |
|---|---|
| Mockup 11b, the ProPresenter companion with rounded controls | The user's choice; an independent review of eleven mockups ranked the companion idea first: the operator sees the deck the way ProPresenter will show it |
| Dark always, whatever the system's setting | ProPresenter is dark and the booth is dim; one appearance halves the walk's pictures. The user can override |
| The group colors are eight ProPresenter-like colors, in the app and the file alike | The user asked for ProPresenter's default colors; what the operator sees should match what ProPresenter shows after the import. They are approximations: ProPresenter's own groups file wasn't read, and its preference values never go into the repo. Each takes white text at 4.5:1 or better. The user can confirm them or supply exact values |
| The palette's order starts with the mockup's red, blue, green, purple | The first groups of a list look as the user saw them in the mockup |
| Surfaces are four named tokens in one file; text keeps the system's label colors | The mockup's near-black is what answers "too plain and gray"; the system's text colors already pass contrast in the dark appearance and follow its accessibility settings |
| The accent is the system's accent color | Native controls follow the user's choice; the mockup's blue is the default one |
| Native controls, restyled within reason: toolbar groups, `ControlGroup` or one small style; every action keeps its menu item, shortcut and VoiceOver label | The app stays a Mac app; a capsule is a grouping, not a new control |
| The right column is the inspector column: the selected slide large over the settings, open at launch, shown and hidden by `Inspector` | Puts the preview at the center of attention without losing the grid, and keeps the one toggle the toolbar already has |
| A row's first line is the reference as typed, its second how it was read | The operator scans the list for what they typed; the reading is the check. It replaces the rule that showed the typed text only when its numbers differed |
| The selected slide's ring is white | An accent ring vanishes on a blue group's thumbnail; white reads on every group color and on the dark ground |
| The theme sheet takes the tokens only | A parallel piece of work reworks themes into one slide's template and owns that sheet's layout |
| The walk keeps one picture per state, the dark one, and adds one at the mockup's size | The light pictures can't happen any more; the mockup-sized picture is the check against the chosen look |

## Open questions

- **Exact ProPresenter colors.** Are the eight colors close enough to ProPresenter's defaults, or will the user supply the exact values from ProPresenter's group color picker?
- **The design's deletion.** Once E13 is built, may this design be deleted, its assets kept with the system doc?
