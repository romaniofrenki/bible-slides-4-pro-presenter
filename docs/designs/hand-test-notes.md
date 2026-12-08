# Hand-test notes

What the user's first hand test of the app asked for: entries that are easy to add, edit and delete, one meaning of "issue", and a splitting mode that fills every slide.

Covers: SPL-8. Extends IN-6, IN-8 and PRV-2, which are built ([app](../system/app.md)); the parts below say which.

## Design

### The Add button (IN-8)

Today only ↩ in the add field adds its references (`commitAdd`); the toolbar's `Add` only puts the caret in the field, and nothing on screen says how to add.

- **A button `Add`** stands at the trailing end of the add field, on its line, the regular control size.
- **It does what ↩ does:** the references of the field go after the selected entry (or at the end), the last one added is selected, the caret stays in the field, and the builder stays as ↩ leaves it. One click is one undo step, as ↩ is.
- **The default button while the field has text** (the accent color, ↩ shown as its key). While the field is blank it is off and plain: there is nothing to add.
- **↩ still adds once:** one ↩ in the add field adds the references once, whether the field or the button takes it. ↩ in a row's field still reads that edit and never presses `Add`.
- **Words:** the button `Add`; its tooltip `Add the references after the selected entry (↩)`; for VoiceOver `Add`, with the hint `Adds the references in the field`.
- **The toolbar's `Add`** keeps its name and action (the caret to the field, ⌘L).

### Editing an entry (IN-6)

Today an entry is edited in place only with ↩ on the selected row; nothing shows that it can be.

- **Double-click a row** to edit it in place, as ↩ does (`beginEditing`): the title becomes the field with the caret after the text, the builder opens over it. A double-click on a candidate button chooses that candidate only. A double-click while another row is edited reads that edit first, as today.
- **`Edit Reference`** joins the row's context menu (acting on the row clicked, whichever is selected, and selecting it) and the `Entry` menu (acting on the selected entry). Its key is ↩, shown in the `Entry` menu.
- **On while** an entry is there to edit and no sheet is open (`isShowingSheet`), and not while that entry is already being edited.
- Everything after the edit starts is as built: ↩ or leaving the field reads it, Esc gives the text back, the entry keeps its ID, color, mode and breaks.

### Deleting entries (IN-8)

Today an entry is removed only with ⌫ or the system's Edit ▸ Delete while the list has the focus; nothing visible offers it, and after a click on a row ⌫ didn't remove it in the user's test.

- **`Delete`** joins the row's context menu (it removes the row clicked, whichever is selected) and the `Entry` menu (the selected entry). Its key is ⌫, shown in the `Entry` menu. The system's Edit ▸ Delete stays and does the same.
- **The selection after a removal:** removing the selected entry selects the next, the previous at the end, and with none left the add field takes the caret (`removeSelection`, as built). Removing another row from its context menu keeps the selection where it is.
- **One undo step** each, announced as today: `Removed Ин 3:16`.
- **⌫ after a click on a row:** a click on a row gives the list the keys, wherever the focus was (the add field, the preview, the inspector), so the next ⌫ removes that row.
- **On while** an entry is there and no sheet is open.

**The keys ↩ and ⌫ belong to the list.** Shown on the `Entry` menu's items, they act on an entry only while the list has the focus. In the add field and a row's field ↩ and ⌫ do what they do there (add, read the edit, delete a character), and in the large slide ⌫ stays `Break Automatically`. A menu item never takes a key from a field.

### Issues (PRV-2, IN-6)

Today the toolbar's count says `2 need attention` and counts only the entries the plan couldn't read, while `Next Issue` also stops at every slide with any mark. The user: you either count something as an issue or you don't.

**An issue** is what most likely needs editing:

| Issue | Where it is |
|---|---|
| An entry that needs attention (not read, or not found) | its row |
| A slide that overflows (`overflow` on any box) | the slide |
| A slide with a verse without a counterpart (`noCounterpart`) | the slide |

A tight fit (`tight`) and a part of a verse (`split`) aren't issues. They keep their marks everywhere marks are shown today (under the thumbnail, under the large slide, in the group header, on the row), but they aren't counted and `Next Issue` doesn't stop at them. A slide with two issues (an overflow and no counterpart) is one issue: one stop, one count.

**What changes:**

- **The count** is the number of issues, the places `Next Issue` stops at: `1 issue`, `2 issues`; nothing at 0. It replaces `1 needs attention`. The toolbar shows the warning mark, the count and `Next Issue` together, while there is at least one issue, and none of them otherwise.
- **`Next Issue`** (⌘') stops exactly at the issues, in list order, round to the first after the last, as built (`reveal`). `canGoToNextIssue` is on exactly while there is an issue and no sheet is open. Its tooltip: `Go to the next issue (⌘')`.
- **The Export sheet's `Before you save`** lists the issues: after the translations that can't be loaded (as built; they aren't issues and aren't counted), each entry that needs attention, then each slide that overflows or has a verse without a counterpart, one item per slide, its sentence the slide's first issue mark (overflow before no counterpart), as the large slide words it. Only the entries hold `Save` (the tick `Leave these entries out`, as built).
- **Unchanged:** the row's status (`Needs attention`) and its sentence, the marks themselves and their words, the group header's counts by kind, and the command-line tool's report, which lists every mark of every slide.
- **The words** (DESIGN.md, Words and Toolbar) change with it: `1 issue`, `2 issues` replace `1 needs attention`, `2 need attention`.

### Fill slides (SPL-8)

A fourth way to split, beside one verse per slide (SPL-1) and as many as fit (SPL-2): every slide is filled, and the verse that doesn't fit whole is broken at the last word that fits and continues on the next slide.

**How it differs:**

| Mode | A verse that doesn't fit whole on the slide being filled |
|---|---|
| As many as fit (SPL-2) | starts the next slide; the room left on this slide stays empty |
| Any mode, a verse too long for an empty box (SPL-5) | starts the next slide, and is cut there into parts, each on a slide of its own |
| Fill slides (SPL-8) | its first words fill this slide, up to the last word that fits; the rest continues on the next slide, and the next verse may join or fill that slide |

So in this mode a verse is broken even when it would fit an empty box, and only the last slide of a passage has room left on purpose. A verse that fits whole joins as in SPL-2. SPL-5 is the same rule on an empty slide: a verse too long for its own slide is cut exactly as today.

**The rule, one language.** The planner walks the verse units in order, as in SPL-2 ([planning](../system/planning.md#which-units-share-a-slide)). When a unit doesn't join the open slide whole, it is cut there:

1. **The head** takes the unit's words in order while the slide's verse box, with the slide's earlier verses and the head as they will be written, fits; the unit's number is on the head. When fewer than 3 words fit, there is no head: the unit starts the next slide, as in SPL-2 (the minimum is set out under *Fewest words*, below).
2. **The rest** is the words after the head, at least 3 of them, without a number, planned as a unit that starts an empty slide: one slide when it fits, else cut into parts as SPL-5 cuts ([planning](../system/planning.md#a-verse-too-long-for-an-empty-box)). When the greedy head would leave fewer than 3, the head gives up words, down to 3, until the rest holds 3; when it can't, there is no head.
3. **The slide after:** the rest's last slide is open: the next unit joins it whole when it fits, or fills it by the same rule.

A word too wide for the box is never cut inside: it stays whole on a part of its own and is flagged `overflow`, as in SPL-5.

**The rule, two languages.** It follows SPL-5's: every slide holds the same units in both languages, a cut unit has as many parts in each, and the languages stay at the same point of the verse.

1. **The head:** in each language that has a verse for the unit, the words that fit greedily, as above. The language that can take the smallest share of its words (words that fit over the unit's words in that language) decides the share; each other language takes the same share of its own words, rounded down. So no language's head is longer than what fits there, and both show about the same part of the verse. Every language with a verse keeps at least 3 words in its head and in its rest: the share goes down one word of the decider at a time until that holds in all of them, and when it can't, or the decider fits fewer than 3, there is no head in any language.
2. **The rest,** in each language the words after its head, is planned as SPL-5 plans a unit on an empty slide: one part when it fits in every language; else as many parts as the language that needs most, the others cut evenly by word count when each of those parts fits, else keeping their own cuts with empty parts at the end.
3. **A language without a verse for the unit** has empty segments on its slides, as today (`noCounterpart`), and never decides the share.

**Example, one language.** A verse box that holds 20 characters (the fake measurer, 2 lines of 10), numbers on, Proverbs 9:1-3 with verse 1 `a b c d e`, verse 2 `f g h i j k l m n`, verse 3 `o p q`. As many as fit plans three slides: verse 1 (10), verse 2 (18), verse 3 (6). Fill slides: verse 2 doesn't join verse 1 whole (29), so its head is `f g h i` (`¹a b c d e ²f g h i`, 19; with `j`, 21); its rest `j k l m n` (9) opens slide 2, and verse 3 joins it (16). Two slides, labeled `Пр 9:1-2` and `Пр 9:2-3`.

**Example, two languages.** The same, with a second language of verse 1 `aa`, verse 2 `bb cc dd ee ff gg hh ii jj`, verse 3 `kk`, in a box of the same size. Language 1's head is 4 of verse 2's 9 words; language 2 could take 5 of 9, so language 1 decides, and language 2 takes 4: `¹aa ²bb cc dd ee` (16). Slide 2 holds `j k l m n ³o p q` over `ff gg hh ii jj ³kk`.

**What a slide holds.** As for SPL-5's parts: a part's segments carry the unit's ID and its `part`; a verse's number is on the part where it begins; `DeckSlide.unitIDs` lists a cut unit on each of its slides; each verse box holding a part has the mark `split` (not an issue). A slide may now end with a part (the head) as well as begin with one (the rest).

**References and labels.** A slide's label and its reference in mode `slide` name every unit it holds a part of: the head's slide `Пр 9:1-2`, the rest's `Пр 9:2-3`. In mode `slide` the join rule for the reference box holds for the head too: when the reference box would stop fitting with the unit added, there is no head. In mode `last` the last slide is the one with the passage's last unit's last part, as today.

**Breaks by hand (SPL-4).** Overrides act on whole units, before the mode, as today:

- `newSlide` on a unit: it starts a new slide whole; the slide before isn't filled with its head.
- `alone` on a unit: it starts a new slide, nothing joins or fills its last slide, and the next unit starts a new slide. A unit too long for its own slide is still cut there (SPL-5).
- `joinPrevious` on a unit: it joins whole, whether it fits or not (flagged `overflow` when it doesn't), as in every mode. When the unit would be cut on a slide of its own, the override does nothing and the mode plans it: its head on the slide when one fits.
- A slide that begins with a unit's rest has no join with the slide before (`canJoin` is off there, as for a cut verse's later part today), and the mark before the rest's first word isn't offered. The marks between whole verses work as today.
- A decision that changes nothing shows as such (its pin dimmed), as today.
- In the large view, a slide holding a part shows the note `A verse is cut to fill the slides, not by hand` in this mode (in the other modes the built note, `A long verse is cut into parts by the box, not by hand`).

**A mode per entry (SPL-7).** `Fill Slides` is one of the choices everywhere a mode is chosen: the list's picker (`Verses per slide` on Paste, `Splitting` in the inspector), the entry's picker in the inspector, the row's context menu and the `Entry` menu (`Splitting` ▸). An entry's own mode overrides the list's, as built. A verse is never filled across entries: each entry's group starts a slide of its own.

**Words.** The choice: `Fill Slides` (title case, like `As Many as Fit`). Its sentence (`SplitMode.sentence`, for the tool's report and the row's line under its title): `slides filled, verses run on`. The choices in order: `As Many as Fit`, `Fill Slides`, `One`, then `One-Line Verses Together` while it stays ([open questions](#open-questions)).

**The command-line tool.** `--mode fill` and `--mode <entry>=fill`, beside `join`, `verse` and `lines`; the error for another value names the four: `--mode is join, verse, lines or fill, not <value>`. The default stays `join`. The model's case is `SplitMode.fillSlides`.

**Join one-liners (SPL-3)** waits on the user ([open questions](#open-questions)); fill slides is built the same either way:

- **Kept:** a fourth choice, after `Fill Slides`. Nothing else changes.
- **Removed:** SPL-3's scope becomes `never` (the user's change). `One-Line Verses Together` leaves every picker and menu, `--mode lines` is refused like any unknown value, and the planner loses the mode. A list mode stored as one-line verses (preferences store the list's mode, never an entry's) opens as the default, `As Many as Fit`.

**Fewest words in a head or a rest.** **Decided during the build, to confirm with the user** (the design first said one word, and cut a verse into a 1-word head or a 2-word rest). A head and a rest each hold at least 3 words in every language with a verse (one named constant). A head that would hold fewer means no head: the unit starts the next slide whole, as in SPL-2. A rest that would hold fewer moves the cut earlier, by the same share in every language, while the head keeps 3; when it can't, the unit isn't cut. So a verse with fewer than 6 words in some language is never filled. The worked examples above are chosen to pass the minimum. SPL-5's cut on an empty slide has no minimum.

## Decisions

| What | Why |
|---|---|
| An issue is an entry that needs attention, an overflow or a verse without a counterpart; a tight fit and a part aren't | Those three are what most likely needs editing; a tight fit fits and a part is the plan working as asked. The count and `Next Issue` must agree on one meaning |
| The count is the number of `Next Issue`'s stops, one per entry or slide | A slide with two issues is one place to go to; the number then says how many presses visit all of them |
| `Before you save` lists the issues, and only entries hold `Save` | The sheet, the count and `Next Issue` say the same thing; a slide is written as it is, an entry would be lost |
| `Edit Reference` and `Delete` on ↩ and ⌫, acting only while the list has the focus | The keys the list already uses, now shown in a menu; a menu key equivalent must never take ↩ or ⌫ from the add field or a row's field |
| The `Add` button does exactly what ↩ does | One action, two ways in; the button shows the way the field always had |
| Fill slides is SPL-5's cut, started on a slide that already holds verses | One cutting rule for the app: the same words per part, numbers, empty parts and marks; a fill on an empty slide is SPL-5 |
| Two languages: the head is the smallest share that fits, the same share in every language | Every slide holds the same units in both languages, as the planner requires; each language at the same point of the verse, as SPL-5's even cut keeps them. Filling each language on its own would leave one language a verse ahead on the next slide |
| `joinPrevious` on a unit too long for its own slide hands it back to the mode | As built for SPL-5: a verse that can't fit a slide is never put whole on one by a forced join |

## Open questions

1. **Join one-liners (SPL-3):** remove it, or keep it as a fourth choice beside `Fill Slides`? Both are written above; E09-T04 builds either.
2. **The typed-in translation's picker** (`List numbered as`, in the inspector; the user's note 6): move it next to the add field and the builder, where the book names are typed? A recommendation was given to the user in the session; nothing is decided or built until the user says so.
