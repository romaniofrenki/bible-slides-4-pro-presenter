---
status: in-review
depends_on: [E13-T01]
---

# E13-T03: The Review list as a library column

The Review list reads as ProPresenter's library column: a heading with the count, rows with the group's color square, the reference as typed, how it was read and the slide count, the issue row in amber, and a rounded add field ([design](../../designs/new-look.md#the-window)).

Covers: IN-6 (its look).

## Acceptance

- [x] The model gives the heading's count (`5 references`, `1 reference`, none for an empty list), each row's first line (the reference as typed) and second (as read, nil when the same text), and `Issue` for a row that needs attention, each with a view-free test.
- [x] A row is the design's: the color square (or the warning mark, or nothing), the two lines, the trailing count or `Issue`; the issue row tinted amber with an amber edge. Marks, pins, candidates and editing in place work as before.
- [x] The add field is a capsule with `+` and `Add a reference`; `Add` and `Typed in` as before, unclipped at 1000 × 700 (`16c`).
- [x] VoiceOver reads a row as before, with the new lines.
- [x] `swift test` and `Scripts/check-app.sh` pass; the app doc's Review list and Review pane say what changed.

## Sub-tickets

- [x] The model's words and their tests.
- [x] The row, the heading and the add field.

## Notes

- **A changed rule, not a weakened test.** The design makes a row's first line the reference as typed and its second how it was read, nil when it is the same text. That replaces the old rule (the reading as the title, the typed text under it only when its numbers differed). `ReviewRow.title` and `typedText` gave way to `text` (first line) and `reading` (second line); `slideCount` to `trailingText` (`2 slides`, `Issue`, nil while nothing is planned). The tests that pinned the old rule (`aReadRowShows…`, `aRowThatNeedsAttention…`, `theTypedTextShowsWhenItWasntReadAsTyped`) now pin the new one, and two edit and add tests that read `title` after the change read `text`. New tests: the reading left out when typed as read, a row with nothing planned, the heading's count (`ScreenTextTests`).
- **VoiceOver:** the read row's mark is now the color square, labeled `Was read` as the check was; the row still reads as one element: the mark, the typed text, the reading, the count. `Issue` is hidden from VoiceOver: the warning mark already says `Needs attention`.
- **Width:** the column opens at 256 (its smallest), as the mockup; the divider still moves it up to 560. At 1000 × 700 the capsule, `Add` and `Typed in` fit (`16c`).
- **The add field** is the system's text field without its bezel inside a capsule on `ground` with a `rule` edge; its edge takes the accent color, 2 pt, while it has the caret, in place of the system focus ring (which would draw a rectangle inside the capsule). `Add` is the system's bordered button, capsule-shaped and at the large size, so it stands as tall as the capsule. The placeholder lost its ellipsis (`Add a reference`), as the design writes it.
- **Pictures looked at:** `80-new-look` next to the mockup's column, `15-review-states`, `15b-review-dense`, `16-review-editing`, `16c-review-adding-smallest`, `17-review-empty`.
- **Still differs from the mockup, and why:**
  - the add field stands at the foot of the column, not right under the last row: moving it into the list would change the list's focus and keys, which the ticket keeps as they are;
  - the text starts 4 pt further right than the mockup's: the mark column stays 18 pt so the warning mark and the square line up the text alike;
  - the mockup's `От Иоанна` and `Псалтирь` are book names the bundled Synodal writes as `Иоанна` and `Псалом`; the reading is the translation's;
  - the selected row is the system's selection; in the walk the app is never active, so it draws grey, not the accent.
- **Doubtful:** in the walk's pictures the capsule's leading end shows a 1 pt straight edge just outside its curve (grey, or accent while focused). It stayed with a rounded rectangle in place of `Capsule` and with the edge drawn under the field instead of over it; it may be how the walk's bitmap draws the field's layer. Not checked on a live window.
- **Untested here:** the look on a live, active window (the selection's accent, the focus edge while typing), and VoiceOver itself reading a row.
