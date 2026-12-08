# Hand-test notes

What the user's first hand test of the app asked for: entries that are easy to add, edit and delete, one meaning of "issue", and the typed-in choice by the add field. The splitting mode that fills every slide is built.

Extends IN-6, IN-8, IN-9 and PRV-2, which are built ([app](../system/app.md)); the parts below say which.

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

Fill slides (SPL-8) is built: [planning](../system/planning.md#fill-slides-fillslides), [cli](../system/cli.md), [app](../system/app.md#the-selected-entry-spl-7). Join one-liners (SPL-3) was removed by the user, 2026-12-08.

### The typed-in picker (IN-9)

Today the choice of the translation the list is typed in (`List numbered as`) is a row of the inspector's `Translations` section, far from the add field where the book names are typed. The user: it confused me. The choice decides the book names the builder offers and the numbering references are read in, and changing it reads the whole list again.

- **Where:** a second line of the add field's bar, under the field and its `Add` button, at the leading edge: the label `Typed in` and a pop-up (the regular control size) with the translation's name. A line of its own, because at the list's narrowest, 300 pt, the field, `Add` and a labelled pop-up don't fit one line without crowding the field. Not in the inspector.
- **When:** while the list's two translations number verses differently (`translationsNumberDifferently`, as today); the second line is not there otherwise, and the bar is as `Add` left it. It doesn't depend on the builder: it is there with the builder closed, as changing it reads the whole list again.
- **What:** the same choice and the same model action as now (`typedInChoiceID`, through `setTranslations`): the choices are the two chosen translations by name; choosing language 1's is the default, language 2's is remembered; one undo step; the list is read again in the numbering chosen. Nothing about it changes but its place.
- **Paste keeps it:** the settings row on the Paste screen still shows `List numbered as` while the translations differ, where the list is typed before it is read; there is no add field there. The inspector no longer has it on either screen.
- **Words:** the label `Typed in`; the tooltip `The translation whose book names and verse numbers the list is typed in; changing it reads the list again`; for VoiceOver the control's name `Typed in` with its value the chosen translation's name, and the hint `Reads the whole list again in this translation's numbering`.
- **Pictures:** `16b-review-adding` (the dense two-language list at the narrowest list column, the add field holding text) shows the line; `15b-review-dense` too; `17-review-empty` (one language) shows the bar without it; `09-preview-two-languages-inspector-smallest` shows the inspector without the row.

## Decisions

| What | Why |
|---|---|
| An issue is an entry that needs attention, an overflow or a verse without a counterpart; a tight fit and a part aren't | Those three are what most likely needs editing; a tight fit fits and a part is the plan working as asked. The count and `Next Issue` must agree on one meaning |
| The count is the number of `Next Issue`'s stops, one per entry or slide | A slide with two issues is one place to go to; the number then says how many presses visit all of them |
| `Before you save` lists the issues, and only entries hold `Save` | The sheet, the count and `Next Issue` say the same thing; a slide is written as it is, an entry would be lost |
| `Edit Reference` and `Delete` on ↩ and ⌫, acting only while the list has the focus | The keys the list already uses, now shown in a menu; a menu key equivalent must never take ↩ or ⌫ from the add field or a row's field |
| The `Add` button does exactly what ↩ does | One action, two ways in; the button shows the way the field always had |
| The typed-in picker moves to the add field's bar, on a line of its own, while it matters, and the inspector loses it | It decides what is typed in that field, and the user looked for it there; the narrowest list column has no room for a labelled pop-up beside the field and `Add` |
