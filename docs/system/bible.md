# Bible

The books of the Bible, the table that finds a book by its name (IN-4), the parser that reads the pasted list into references (IN-1 to IN-3, IN-5), and the passages a reference gives in one or more translations, with their reference text (SRC-7). Everything here is in `Sources/SlidesCore/Bible/` and is plain values. The verse sources are in [translations](translations.md); how two numberings are mapped is in [numbering](numbering.md); what is still to come (choosing the list's numbering) is in the [references design](../designs/references-and-verses.md).

## Books

| Type | What it is |
|---|---|
| `Book` | One of the 66 books of the Protestant canon: `number` (1–66, `GEN` = 1, `MAL` = 39, `MAT` = 40, `REV` = 66) and `code`, the USFM code (`GEN` … `REV`). `Book(number:)` and `Book(code:)` give nil for anything else; `Book.all` is the 66 in order. `hasOneChapter` is true for `OBA`, `PHM`, `2JN`, `3JN`, `JUD`. Books sort by number and encode as their code (`"JHN"`). It has no display name: names belong to a translation or to `BookNames` |
| `VerseLocation` | A book, a chapter and a verse, in one translation's numbering. Verse 0 is a Psalm's title where the translation keeps it outside the numbered verses. Sorts by book, chapter, verse |

## BookNames

`BookNames.match(_ text:)` gives `.book(Book)`, `.ambiguous([Book])` (the candidates in canon order) or `.notFound`. `BookNames.standard` is the table in the core's resources, in Russian, Ukrainian and English.

**Matching is exact after normalizing.** The same normalizing is applied to every table entry and to the input, so they meet in one dictionary key:

1. stress marks removed (combining grave and acute); `й` and `ї` stay letters;
2. `ё` becomes `е`; every apostrophe (`’`, `ʼ`, `‘`, `` ` ``) becomes `'`;
3. dots removed;
4. a leading ordinal becomes its number, in the first of these forms that fits:
   - a number or a Roman numeral, with or without an ending, then a space: `1-е`, `1-я`, `1-й`, `1е`, `1я`, `1-ое`, `1-ше`, `2-ге`, `3-тє`, `1-а`, `1st`, `2nd`, `3rd`, `4th`; `I`, `II`, `III`, `IV` in Latin letters, or `І`, `ІІ`, `ІІІ` in Cyrillic ones;
   - a number and a lower-case ending glued to a capitalized name: `1-яЦарств`, `1яЦарств`, `1stJohn`. Only a lower-case ending before a capital counts, so `1Ездры` keeps its `Е` and `1thess` its `th`;
   - a number and a hyphen glued to the name: `1-Кор`.

   Word ordinals (`Первая`, `Перша`, `First`) are not rewritten: the table lists them;
5. lower case, and every space removed.

So `1-е Коринфянам`, `1 Кор.`, `1Кор`, `1-Кор` and `І Кор` are one key, and so are `ПЕСНЬ ПЕСНЕЙ` and `Песнь песней`. A name that is only a prefix (`Иоа`) or has an extra letter matches nothing; `suggestions(for:)` offers the books it probably meant (below). Empty and digits-only text match nothing.

**A name listed for several books** is decided by the fixed table (`preferred` in the data file); without an entry there it is ambiguous. Each `preferred` key is also a name of its book.

| Short form | Book | Tie it decides |
|---|---|---|
| `1 Цар`, `2 Цар` | 1 Samuel, 2 Samuel | A tie in the data today: the same letters are 1–2 Kings in Ukrainian (`1 Царів`). They are read the Russian way |
| `Ин` | John | None in the data today |
| `Иона`, `Ион` | Jonah | None in the data today |
| `Ис` | Isaiah | None in the data today |
| `Иак` | James | None in the data today |
| `Иуд` | Jude | None in the data today |
| `Флп` | Philippians | None in the data today |
| `Флм` | Philemon | None in the data today |

In the data only `1 Цар` and `2 Цар` are names of two books. The other entries are short forms that are easy to mix up (`Ин` and `Иона`, `Флп` and `Флм`, `Иак` and `Иуд`); each is a name of one book only, and its entry only decides a tie that a loaded translation's names could create later. A test checks that the only names several books share are `1 Цар`, `2 Цар` and the English short forms below.

Russian names the four books of Kingdoms: `1 Царств` and `2 Царств` are 1–2 Samuel, `3 Царств` and `4 Царств` are 1–2 Kings. English short forms that openbibleinfo lists for several books stay ambiguous: `Jud`, `Jd`, `Ju` (Judges, Jude), `Ph` (Philippians, Philemon), `Jo` (five books), `Ma`, `Ez`, `Ha`, `Hb`, `Ze`.

**A loaded translation's book names** are added with `adding([Book: String])`, or all of a source's at once with `adding(_ source: any VerseSource)`, each returning a new table; the command-line tool adds every translation it loads ([cli](cli.md#slides-cli-make)). They match like the others and win no ties: an added name that another book already has comes out ambiguous, unless the fixed table decides it.

**Prefix search.** `books(withNamePrefix:)` gives the books that have a name beginning with the typed text, for a list that narrows while a name is typed (the app's reference builder). The text is normalized exactly as names are, so `ин`, `JOHN`, `от иоа`, `Иоа́н` and `1-е Кор` find what `ин`, `john`, `отиоа`, `иоан` and `1кор` find; an ordinal is read only once the name after it has begun (`1-е` alone is `1е`, which begins Ezra's `1 Езд`; `1-е К` is `1к`). Each book comes once, best first: the book `match` gives for the text itself (so `1 Цар` puts 1 Samuel before 1 Kings), then by the length of the book's shortest matching name, then in canon order (`Jo`: Joshua, Job, Joel, Jonah, John, then the books whose names only begin with `jo`). A number alone (`1`, `3 `, `1.`) is the start of a numbered book's name: it gives the numbered books (`1SA` to `3JN`) with a name of that number and a letter after it, by the same order, so `1` finds 1 Samuel (`1 Царств`) and 1 Corinthians but not Genesis (the Ukrainian `1 книга Мойсеева`), and `3` finds 1 Kings (`3 Царств`) and 3 John; `12` finds none. Empty text gives none. The keys are kept sorted by their UTF-8 bytes (re-sorted by `adding`), so the keys with a prefix are one run found by a binary search: a call over the standard table (5,421 names) takes about 20 µs in a debug build.

**Suggestions** (IN-5). `suggestions(for:)` gives up to three books for a name the table doesn't know, best first; none for a name it knows (in either reading of a list marker: `1. Ин` gets none), and none for empty or digits-only text. It only suggests: `match` never reads a name as a suggested book. Three sources, each over the table's normalized keys (`BookNameSuggestions.swift`), in this order:

1. **a prefix:** a name that begins with the typed text (`Иоа`: `Иоанна`), or that the typed text begins with (`Матфеи`: `Матф`);
2. **edits:** a name one edit away (a letter wrong, missing or extra, or two neighbours swapped: `Аглатам` is one edit from `Галатам`), two edits for names of eight letters and more, none under four letters, where one edit reaches dozens of short forms. Letters are counted after a leading number, and a name is only compared with names of the same number, so a number is never changed: `4 Кор` and `4 Петра` get nothing, `1 Кориф` gets 1 Corinthians only;
3. **the other keyboard layout:** the text with each letter swapped between US QWERTY and Russian ЙЦУКЕН (`By` is `Ин`, `Кгер` is `Ruth`), matched exactly. Only letter keys are swapped, so a name with a letter that sits on a punctuation key of the other layout (`б`, `ж`, `х`, `ъ`, `э`, `ю`) can't be found this way.

**Order:** the sources in that order; within one, the smaller difference in length (the book's closest name), then canon order; a book is listed once, under its first source; at most three. A name with a list marker is searched in both readings, which `BookNames.readings(of:)` gives (the parser's lookup uses the same). Pinned by `BookNameSuggestionsTests`:

| Typed | Suggestions |
|---|---|
| `Иоа` | John |
| `Иоана` | John (a prefix, `Иоан`), Jonah (one edit, `Иона`) |
| `Матфеи` | Matthew |
| `By` | John |
| `1. Иоа` | John, 1 John (both readings, the same length difference) |
| `Jonh`, `4 Кор`, `Мл`, `Зюзя` | none: the table lists `Jonh` for John (openbibleinfo's misspellings); the others have no near match |

**Speed:** the keys are split once per table (`adding` too) into their number and letters, grouped by number and letter count, so the edit search looks only at names of the same number whose length is within the limit. Each name also keeps its letters as a 64-bit set; one edit adds at most one letter to the set and takes at most one away, so a name whose set differs by more than the limit either way is skipped without counting. The edits are counted only within the limit of the diagonal, stopping at the first row past it. The slowest search in the test (the best of five, eight names) takes about 0.3 ms in a debug build; the test asserts under 5 ms.

## The data file

`Sources/SlidesCore/Resources/book-names.json` (about 140 KB, names only, no Bible text), with its MIT notice `book-names.NOTICE.md` next to it. `SlidesCore` copies its `Resources` folder as it is.

- **Shape:** `{"books": {"GEN": ["Бытие", "Быт", "Genesis", …], …}, "preferred": {"Ин": "JHN", …}}`. Names are written as people type them; normalizing happens in `BookNames`. The 66 codes are in canon order, each book's names sorted.
- **Origin:** [openbibleinfo/Bible-Passage-Reference-Parser-Languages](https://github.com/openbibleinfo/Bible-Passage-Reference-Parser-Languages), commit `e3d85f0c96aef958cab3d23d13d14fad8d6ac3d9`, files `data/rus.yaml`, `data/ukr.yaml`, `data/eng.yaml`. MIT, © 2026 Stephen Smith. The files were safety-checked before use.
- **How it was built:** once, by `spikes/book-names/build_book_names.py <source-folder> <output>` (Python, `yaml.safe_load`; reruns give identical bytes). It:
  - keeps the 66 books and drops the deuterocanon;
  - puts every name under every book the source lists it for, so the source's own ambiguous short forms stay ambiguous;
  - writes out the source's ordinal variables for numbered books (`1-я Царств`, `Перша Самуїлова`, `First Samuel`);
  - removes stress marks, and turns Latin look-alike vowels inside Cyrillic words (`Апокáліпсис`) into Cyrillic;
  - drops two Ukrainian names filed under the wrong book (`Послання до Филипійців` under Philemon, `Послання до Тита` under 2 John);
  - adds Russian forms the source lacks (the `ADDED` list in the script; each is a name of one book only): `Иис Нав`, `Притч`, `Притчей`, `Еккл`, `Екклесиаста`, `Песнь песней`, `Песня песней` (ProPresenter's Synodal name), `Псалтырь`, `Исайя`, `Исайи`, `Плач Иер`, `Бытия`, `Чисел`, `Числ`, `Второзакония`, `Есфири`, `Матфей`, `Матф`, `Лук`, `Иоанн`, `Иоан`, `1 Иоанн`–`3 Иоанн`, `1 Иоан`–`3 Иоан`, `Деяния апостолов`, `Деяния святых апостолов`, `1 Послание к Коринфянам`, `2 Послание к Коринфянам`, `1`/`2 Послание к Фессалоникийцам`, `1 Фесс`, `2 Фесс`, `1`/`2 Послание к Тимофею`, `1 Тимофей`, `2 Тимофей`, `Иаков`, `1 Петр`, `2 Петр`, `Откровение Иоанна`, `Откровение Иоанна Богослова`, `Апокалипсис`, `Апок`, `Ион`;
  - checks that each of the 66 books has at least one Russian, one Ukrainian and one English name.

  The file has 607 Russian, 1,371 Ukrainian and 3,637 English names (5,421 different names in all). The English names include the misspellings openbibleinfo lists on purpose (`Geneeses`).
- **Editing:** the file is ours now. Edit it by hand: add a name to its book's list, or an entry to `preferred` for a short form that should not be ambiguous. Tests in `BookNamesTests` cover each book by a Russian and an English name, the numbered books, the fixed table and the ambiguous forms.

## References

| Type | What it is |
|---|---|
| `Reference` | What one entry of the list asks for: a `book` and one or more `spans`, in the order written. `Reference.verses(book, 3, 16)` is `3:16`; `verses(book, 3, 16, 18)` is `3:16-18` |
| `Reference.Span` | From a `start` to an `end` point, both included. It may cross chapters |
| `Reference.Point` | A `chapter` and a `verse`. A point without a verse is the start of the chapter when it starts a span (its title, where it has one) and the end of the chapter when it ends one: only a translation can fill that in |
| `ParsedEntry` | One entry of the list as read: `raw` (the entry as typed, trimmed, without invisible format characters, a bullet at its start, or quotes or brackets around it), `line` (1-based), the `outcome`, and `standaloneText`: the entry as it would be typed on a line of its own. That is `raw`, with the book name it took from the entry before it in front (`Ин 3:16; 4:1` → `Ин 4:1`; `1 Кор 13:4; 14:1` → `1 Кор 14:1`); for an entry with its own name, or with no book to take, it is `raw`. Parsed alone, `standaloneText` gives the same outcome, with any offset moved by the added name |

Each item of the numbers the parser reads is one span: a verse or a range in one chapter, a range across chapters, a whole chapter or a run of whole chapters (points without a verse); a list is several spans, in the order written.

## ReferenceParser

`ReferenceParser(names:).parse(_ list:)` turns the pasted text into one `ParsedEntry` per entry, in order. `names` defaults to `BookNames.standard`. No entry is ever dropped, and the parser never asks whether a chapter or verse exists: that is the passage builder's question, so `Ин 99:99` is a reference.

1. **Invisible format characters are dropped** from the whole list first: a BOM (U+FEFF, from a pasted file), zero-width spaces and joiners and direction marks (U+200B–U+200F), the word joiner (U+2060) and the soft hyphen (U+00AD).
2. **The list** is split into lines on any line break (`\n`, `\r\n`, `\r`, U+2028), and each line into entries on `;`, and on a comma before another reference (IN-5): the text after the comma, up to the next `,`, `;` or line end, holds a letter, and when it starts with a digit it is a numbered book's name and its numbers (a digit after a letter):
   - `Ин 3:16, Рим 8:28`, `Ин 3:16, 1 Кор 13:4` and `Ин 3:16,18, Рим 8:28` are two entries each; `Ин 3:16, 18` and `Ин 3:16, 4:1` are one, the comma inside the numbers;
   - a comma followed by a digit starts no entry otherwise: `Ин 3:16, 18a` and `Ин 3:16,18 x` are one entry each (the note is text after the numbers), and so is `Ин 3:16, 2 Пет` while it is being typed;
   - a comma inside brackets or quotes (`(`, `[`, `«`, a straight `"`) ends no entry: `Ин 3:16 (утро, вечер)` is one entry, with its text after the numbers. A bracket or quote is open until it closes or the line or the entry (`;`) ends, so an unclosed one never swallows the next line;
   - in a list of several entries, a comma with only spaces after it up to `;` or the line end is a separator left over and is dropped: `Ин 3:16, Рим 8:28,` and `Ин 3:16,` `Рим 8:28,` on two lines are two references each. One entry alone keeps it: `Ин 3:16,` is `malformedNumbers` at its end, waiting for the next number, which the builder's partial reading relies on.

   An entry cut off by a comma is like any other: it is counted, it takes its book from the entry before it on the line when it has none (`Ин 3:16, Рим 8:28; 9:1` gives Romans 9:1), and `Job(name:list:)` makes it an entry of its own, so the command-line tool numbers it.

   Entries are trimmed of spaces, tabs and no-break spaces. Then a **bullet** at the very start (`•`, `*`, or a dash followed by a space: `- Ин 3:16`, `– Ин 3:16`) is dropped, and then **quotes or brackets around the whole entry** (`"…"`, `'…'`, `«…»`, `“…”`, `„…“`, `„…”`, `‘…’`, `(…)`, `[…]`, `{…}`), as often as they come, each time trimmed again: `• «Ин 3:16»` is `Ин 3:16`. A pair counts only when neither of its marks is inside, so `(Ин 3:16) (x)` keeps its brackets (and its name `(Ин` is not found), and `Ин 3:16 (чтение)` is trailing text as before. A dash inside a name (`1-е Коринфянам`) and one with no space after it (`-Ин`) stay; list markers (`1.`, `(1)`) are read at the lookup, as before. Empty lines and empty entries (`Ин 3:16;;`, a trailing `;`) are skipped.
3. **Dashes and spaces are evened out:** every dash (`-`, `‐`, `‒`, `–`, `—`, `―`, `−` and the small and fullwidth forms) becomes `-`, every space (tab, no-break space) a plain space. This is one character for one, so offsets point into `raw`. Everything else about spelling is `BookNames`' job.
4. **Name and numbers:** the numbers start at the first digit that comes after a letter, and the name is the text before it, trimmed. So `1 Кор 13:4-7` has the name `1 Кор`, `2-е Коринфянам 1:3` the name `2-е Коринфянам`, `Ин3:16` the name `Ин`. A dash inside the name (`1-е`, `1–е`) is part of the name. An entry with no letter at all (`4:1`) is numbers only, and so is one that starts with `CH:` and has no digit after a letter (`4:1 (чтение)`: numbers, then text). A numbered book's name alone (`1 Кор`) is a name with no numbers.
5. **The numbers** are items separated by commas, read in the order written; each item is a point or a range of two points (`P-P`), and a point is `N` or `N:N`. Spaces are allowed around `:`, `-` and `,` (`3 : 16 - 18`); numbers are ASCII digits. Each item becomes one span of the `Reference`:
   - **before any `:`** a bare number is a chapter: `Пс 22` is the whole Psalm, `Пс 22-23` the Psalms 22 to 23, `Пс 22,23` the two, `Пс 22,23:1` Psalm 22 and verse 23:1;
   - **with a `:`** an item is `CH:V`, `CH:V-V` or `CH:V-CH:V` (`Ин 3:16-4:2`); after it, a bare number is a verse of the chapter the item before it **ended** in: `Ин 3:16,18,20-22`; `Мф 5:3,5:5-6:2,6:4`; in `3:16-18,4:1-5:2,7` the `7` is 5:7. A whole chapter sets no chapter for the bare numbers after it: only a `:` does;
   - **a one-chapter book** (`Book.hasOneChapter`, also when the book is taken from the entry before) has no chapter to name, so every bare number is a verse of chapter 1: `Иуд 3` is verse 3, `Иуд 1` verse 1, `Иуд 3-5` the verses 3 to 5, `Иуд 3,5` the verses 3 and 5; `Иуд 1:3` reads too. A numbered book's leading number is part of its name (step 4), so `2 Ин 5` is 2 John's verse 5 and `1 Ин 3` 1 John's chapter 3.

   No forms: a range whose start names no verse and whose end does (`3-4:2`), a number left unfinished (`3:16-`, `3:16,`, `3:`), a stray separator (`3:16:2`, `3:16,,18`), a zero anywhere, and a range that runs backwards within what the parser can see (`3:18-16`, `9-8`, `9:1-8:5`). They are `malformedNumbers`. Whether the chapters and verses exist, and so a range that runs backwards only in a translation, is the passage builder's question.
6. **The book** is looked up with `BookNames.match`, with the name as typed (dashes and spaces evened out). A name that starts with a list marker pasted from a numbered list (`1.`, `12)`, `(3)`: digits only) is looked up twice, with and without the marker, and every book either reading gives is a candidate:
   - one book in all: that book. `1) Ин`, `(1) Ин`, `12. Ин`, `2) Пс` and `1. Иак` read without the marker; `1. Царств`, `1. Кор`, `1. Петра`, `1. Тим` read with it;
   - several: ambiguous, with all of them in canon order. `1. Ин` and `1. Иоан` are John or 1 John, `1. John` the same, `2. Corinthians` 1 or 2 Corinthians (the table lists `Corinthians` alone for 1 Corinthians), `3. Jo` the five `Jo` books or 3 John;
   - none: not found, with the name as typed.

   A number without a marker (`1 Ин`, 1 John) and a Roman numeral with a dot (`I. John`, `II. Кор`) stay part of the name.
7. **An entry without a name** takes the book of the entry before it on the same line, even when that entry's numbers were not read; if that entry's book was not found or ambiguous, this one gets the same outcome. A book is never carried to the next line.

**Outcomes**, the first that applies:

| Outcome | When | Example |
|---|---|---|
| `.notAReference(.noNumbers, at:)` | A name with no digit after it; `at` is the end of the entry. The name is not looked up | `Ин` → at 2 |
| `.notAReference(.noBook, at: 0)` | Numbers only, and no entry before it on the line | `4:1` as the first entry of a line |
| `.bookNotFound(name:)` | `BookNames` knows no such name; `name` is as typed | `Иоа 3:16` → `Иоа` |
| `.bookAmbiguous(name:candidates:)` | The name is several books' and the fixed table doesn't decide it; candidates in canon order | `Jo 3:16` → Joshua, Job, Joel, Jonah, John |
| `.notAReference(.malformedNumbers, at:)` | The numbers are no reference form (`3:`, `3:16-`, `3:16,`, `3:16:2`, `3-4:2`), or hold a zero, a number too long for an `Int`, or a range backwards within the numbers; `at` is the offending number or separator, the end's first number of a backwards range, or the end of the entry when a number is missing there. A form problem anywhere comes before a backwards range, and a backwards range before trailing text | `Ин 3:18-16` → at 8 (the `16`); `Ин 9:1-8:5` → at 7 (the `8`); `Ин 3-4:2` → at 6 (the `:`); `Ин 3:` → at 5 |
| `.notAReference(.trailingText, at:)` | A form followed by other text; `at` is the first character of that text, after the spaces. Junk after a chapter is trailing text | `Ин 3:16 (чтение)` → at 8 (the bracket); `Ин 3.16` → at 4 (the dot); `Ин 3 16` → at 5 |
| `.reference(_)` | Everything read | `Притчи 9:1-6` → `PRO`, 9:1 to 9:6; `Пс 22` → `PSA`, 22 to 22 without verses |

`Outcome.sentence(bookNamesFrom:)` says an outcome that gives no passage in one sentence (`no book called "Нечто"`, `"Ин" could be Иоанна or 1 Иоанна`), naming an ambiguous book's candidates by the given translation's own names, by code where it lacks one. A `bookNotFound` stays what it is: the app's Review row and the command-line tool's report ask `suggestions(for:)` for it themselves ([app](app.md#the-review-list), [cli](cli.md#slides-cli-make)); the sentence has no suggestions in it. The names in these sentences are joined by `Explanation.alternatives(_:)` (`A`, `A or B`, `A, B or C`), public so the command-line tool's `; did you mean …?` joins its suggestions the same way.

`at` is an offset in `raw`, in characters, from 0 up to and including the length of `raw`: it equals the length when the problem is at the end (`Ин` has no numbers, `Ин 3:` lacks a verse). A backwards range (`3:18-16`) is never swapped.

### Partial reading

`partialReading(of text:)` reads one entry's text as far as it has got, for the app's reference builder, by the parser's own steps: the same invisible characters dropped, the same splitting (with the comma rule, bullets and quotes), the same name and numbers, the same lookup with a list marker's two readings, the same number forms. It gives a `PartialReading`:

| Field | What it holds |
|---|---|
| `name`, `nameRange` | The text before the numbers, trimmed, as typed, and where it is |
| `books` | `BookNames.Match` for the name as the parser looks it up: `.book`, `.ambiguous` (also a list marker's two readings, `1. Ин`) or `.notFound` (also for an empty name) |
| `chapter`, `verses` | The first item's: its chapter once read (chapter 1 for a one-chapter book's bare verse, `Иуд 3`), and its verse or range within that chapter once read; nil for a whole chapter. Never a backwards range (`3:18-16` keeps `18`); a list or a range across chapters keeps only its first item's start (`3:16,18` and `3:16-4:2` keep `16`) |
| `itemsBefore` | The items before the last one, each as the `Reference.Span` it reads as, in order (`3:16,18-20`: 3:16); empty for one item |
| `lastItem` | The last item, the one being typed, as far as it was read (`PartialReading.Item`); nil without numbers. `range`: where it is in the text, up to where the reading stopped, empty where the next item will go when nothing of it is typed yet (`Ин 3:16,`); `chapterBefore`: the chapter a bare number in it is a verse of, the one the item before ended in once a `:` was read (`3:16,18`: 3; `Иуд 3,5`: 1), nil for the first item and after whole chapters; `start` and `end`: its points once read (a point without a verse is a chapter; an end that runs backwards is not kept: `3:18-16`, and `3:16-4`, verse 4 of chapter 3); `waiting`: `.verse(chapter:)` after a `:` (`3:`, `3:16-4:`) or `.end` after a `-` (`3:16-`, `22-`); `span`: the span it reads as once nothing waits. A reading made with the short initializer is one item, the one `chapter` and `verses` describe |
| `numbersRange` | Where the numbers that were read are, up to where their reading stopped (`Ин 3:16 (x)`: the `3:16`); nil without numbers |
| `stage` | What the text waits for: `.name` (the name is no single book, or nothing is typed), `.chapter` (one book, no chapter), `.verse` (a chapter, not yet a reference), `.complete` |
| `problem` | Why it isn't a reference when the stage alone doesn't say: `parse`'s own outcome for numbers that are no form, or text after the numbers; a second entry after `;`, a line break or a comma before text with a letter (`Ин 3:16, Рим`) is text after the first, at the separator. nil when the text only stops before the next number to type (`Ин`, `Ин 3:`, `Ин 3:16-`, `Ин 3:16,`) and when the name is no single book |

`stage` is `.complete` exactly when `parse` of the same text gives one entry, a `.reference` (`Ин 3` too: a whole chapter), and then `books` is that reference's book, `chapter` and `verses` its first span's, as above, and `itemsBefore` and `lastItem`'s span are its spans. Offsets are in the text as given, in characters, counting the spaces around the entry and any invisible characters `parse` drops; `problem`'s `at` is moved the same way. The numbers are read even when the name is no book, so `Нечто 3:16` keeps its chapter and verse.

## Passages

A reference fetched from one or more translations (one or two in the app).

| Type | What it is |
|---|---|
| `Passage` | The `reference`, `typedIn` (the `TranslationInfo` the reference is typed in, which need not be shown), the `translations` in order, `bookNames` (each translation's own name for the book, same order), `verseCounts` (each translation's last verse number of each chapter of the book, same order; the reference text needs them) and the `units`. Every unit has a verse in at least one translation. `numbersDiffer` (SRC-9) is true when some shown verse has another chapter or verse number than the typed-in verse it stands with (`Пс 22` in the Synodal and the KJV: true; `Ин 3:16`: false) |
| `VerseUnit` | One row of a passage: one typed-in verse, and `verses`, one array per translation in the passage's order, each `Verse` with its `location` (in that translation's numbering) and `text`. Usually one verse each; an empty array where that translation has no verse for it, and several where the numberings differ |
| `VerseUnit.id` | A `VerseUnitID` (translation ID, book number, chapter, verse): the typed-in translation's ID and the unit's typed-in verse. It stays the same whichever translations are shown, so manual breaks can be stored by unit. With one translation typed in and shown it is that verse's location, as before numberings were mapped. `VerseUnitID(translationID:location:)` builds one from a `VerseLocation` |

### PassageBuilder

`PassageBuilder.passage(for: reference, typedIn: source, from: sources)` reads the reference in the numbering of `typedIn`, the translation it was typed in. Every check and every verse count reads `typedIn`'s data, never a numbering table. `typedIn` need not be one of `sources`. The units follow `typedIn`'s verses, one per verse.

1. **Each span is resolved against `typedIn`:**
   - a start without a verse is the chapter's title (verse 0) where the chapter has one, else verse 1. A span that names its first verse never includes the title: `Пс 22` starts at the title, `Пс 22:1-6` doesn't;
   - an end without a verse is the chapter's last verse (`verseCounts(in:)`);
   - the span's chapters must exist, then its named verses (`Ин 3:99-22:1` is no chapter 22); a named verse that is a gap in the data doesn't exist. A range that ends past the chapter's last verse is an error, never cut short (`Ин 3:16-4:99`), and so is a run of chapters past the book's end (`Ин 20-22`);
   - every verse from start to end that exists is taken, in order; gaps strictly inside are skipped. A span across a chapter end reads through the next chapter's title, where it has one.
2. **Spans keep their order** (a verse list stays as written: `Мф 6:1-2,5:48`); a location that an earlier span already gave is not repeated, so unit IDs stay unique: `Ин 3:18-20,16-19` gives 18, 19, 20, 16, 17, and `Пс 22,22:3` the Psalm once.
3. **Each source is lined up with the typed-in verses** through `VerseMapper(from: typedIn's numbering, to: the source's)`, one mapper per source, built once per passage ([numbering](numbering.md)). Each typed-in verse, in order, takes from each source the verses it maps to that exist there (`text(at:)`) and that no earlier unit of the passage took; what is left, in order, is that side's verses, possibly none. So a verse two typed-in verses map to is shown once, with the first, and the second unit's side is empty (the planner flags it `noCounterpart`). The unit's ID is the typed-in verse. A typed-in verse with no verse on any side gives no unit. With equal numberings every verse maps to itself, so a source gives its verse at the same location.

**Errors** (`PassageError`; `sentence` says each in one sentence, `no chapter 32 in Притчи`; `sentence(chapterEndsFrom: typedIn)` adds, for a verse past its chapter's end, where the chapter ends by `typedIn`'s data, `no verse 40 in Иоанна 3: the chapter ends at verse 36`: the app's Review rows and the command-line tool's report both say it). `noTranslation`, then the numbering of each source, then `bookMissing` are checked before any span; then each span in turn (its chapters, its named verses, its direction); last, whether any source has a verse:

| Error | When |
|---|---|
| `.noTranslation` | `sources` is empty |
| `.noNumberingTable(translation:scheme:)` | A source (by ID) and `typedIn` have different schemes, and `scheme`, one of the two, has no numbering table |
| `.badNumbering(translation:entry:)` | A table pair or an edition correction met on the way to the source (by ID) can't be read; `entry` is its text |
| `.bookMissing(book:, translation:)` | `typedIn` or a source lacks the book; says `"Made-up Notes" has no Иоанна`: the translation's name and the book's name in `typedIn` (its code when `typedIn` itself lacks it) |
| `.noSuchChapter(book:chapter:)` | A span's start or end chapter isn't in `typedIn`. `book` is `typedIn`'s own name: `noSuchChapter("Притчи", 32)` |
| `.backwardsSpan` | A span ends before it starts once its points are filled in. The parser already refuses what it can see (`3:18-16`, `9-8`, `9:1-8:5` are `malformedNumbers`), so a parsed reference never gives it; a span built otherwise can (4:1 to the end of chapter 3) |
| `.noSuchVerse(book:chapter:verse:)` | A named verse isn't in `typedIn`: past the chapter's end (`Притчи 9:1-40` → `("Притчи", 9, 40)`) or a gap in the data. Also when no source has any verse of the reference: it names the reference's first typed-in verse |

### The reference text

`passage.referenceText(forUnits: range, translation: index)` is the reference of any run of units in one translation: its book name (`bookNames[index]`) and its own numbers, taken from that translation's verses in the units. `referenceText(translation:)` is the whole passage. A range reaching outside the units is clamped to them. The group name, the slide labels and the reference boxes all come from it (SRC-7).

| Run | Text |
|---|---|
| one verse | `Притчи 9:1` |
| verses in a row | `Притчи 9:1-6` |
| with a verse skipped | `Иоанна 3:16,18` |
| a list | runs collapse: `Иоанна 3:16-18,20` |
| across a chapter end | `Матфея 5:48-6:4`; through a title: `Псалом 22:6-23:1` |
| verses skipped at a chapter end | `Иоанна 3:16,4:1`; `Матфея 5:1-47,6:1` |
| a list across chapters | `Матфея 5:3,5:5-6:2,6:4`; `Матфея 5:3,7:1-2,5` |
| a whole chapter | its verses: `Псалом 22:1-6` |
| a run that starts with a Psalm title | the same; verse 0 is never shown as a number |
| a Psalm title alone | `Псалом 22` |
| the translation has no verse in the run | empty; the reference box stays empty |

- Items (single verses or runs) are joined by a comma, with no space; the dash is the ASCII hyphen.
- An item names its chapter unless it and the item before it are both within that one chapter; a run across chapters names both ends. So `3:16,18,20-22`, but `5:3,5:5-6:2,6:4`.
- A run continues into the next chapter only from that translation's last verse of the chapter (`verseCounts`) to the next chapter's verse 1; the next chapter's title between them doesn't break it. Each translation uses its own counts: when the other translation's chapter 5 ends at 47, its `5:47` and `6:1` are a run.
- Titles alone in several chapters show the first one's chapter.

**Reading it back.** The text written for the translation the list is typed in parses back to the same numbered verses, for every row of the table above (`ReferenceRoundTripTests` walks it, the parser taking the translation's book names). Psalm titles are the exception, because verse 0 is never written as a number:
- a title reads back only inside a run across chapters: `Псалом 22:6-23:1` gives 23's title again;
- a run that starts or ends at a title reads back without it: a whole Psalm's `Псалом 22:1-6` gives verses 1 to 6;
- a title alone (`Псалом 22`, also titles alone in several chapters) reads back as its whole Psalm, title and verses.

## Decisions

| What | Why |
|---|---|
| A number before any `:` is a chapter; after one, a bare number is a verse of the chapter the item before it ended in | `Пс 22` and `Пс 22-23` are whole Psalms in every list we have seen. A one-chapter book is the exception: it has no chapter to name, so `Иуд 3` is verse 3 |
| The parser reads back every form the reference text writes | A group's name pasted into a list must give the same verses |
| A unit's ID is its typed-in verse's location | Manual breaks are stored by unit; an index would point at another verse as soon as the other translation changes the rows. Units follow the typed-in verses one for one, so the ID is unique and stays the same whichever translations are shown (it changed from "the first shown verse" with E05-T02; with one translation typed in and shown it is the same) |
| A whole-chapter reference shows the Psalm's title; a reference that names verses doesn't | The title belongs to the Psalm, not to verse 1; pairing it with verse 1 breaks the pairing with the KJV |
| A passage formats its own reference text | The group name, the labels and the reference boxes must agree, in each translation's names and numbers |
| Sources with another numbering are lined up through the mapping, never by equal location | Pairing by equal location would put the wrong verses side by side (Synodal Psalm 22 is KJV Psalm 23) |
| A verse two typed-in verses map to is shown once, with the first | Showing it twice would put the same text on two slides; an empty, flagged side says what happened |
| A verse a reference names twice gives one unit | Unit IDs must be unique: manual breaks and the app's lists find a unit by its ID |
| A list across chapters names the chapter on every item outside the previous item's one chapter (`5:3,5:5-6:2,6:4`) | A bare number after a run that crosses chapters is easy to misread; `;` would split the entry when the text is pasted back |
| A run crosses a chapter end only from the chapter's last verse | Otherwise `3:16` and `4:1` would show as `3:16-4:1`, claiming verses that aren't on the slide |
| A backwards span is an error, and a location no source has gives no unit | An empty passage or an empty row would reach the slides with no text and an empty reference |
