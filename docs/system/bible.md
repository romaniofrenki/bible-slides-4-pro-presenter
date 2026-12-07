# Bible

The books of the Bible and the table that finds a book by its name (IN-4). Everything here is in `Sources/SlidesCore/Bible/` and is plain values. The rest of the plan (references, verse sources, passages) is in the [references design](../designs/references-and-verses.md).

## Books

| Type | What it is |
|---|---|
| `Book` | One of the 66 books of the Protestant canon: `number` (1–66, `GEN` = 1, `MAL` = 39, `MAT` = 40, `REV` = 66) and `code`, the USFM code (`GEN` … `REV`). `Book(number:)` and `Book(code:)` give nil for anything else; `Book.all` is the 66 in order. `hasOneChapter` is true for `OBA`, `PHM`, `2JN`, `3JN`, `JUD`. Books sort by number and encode as their code (`"JHN"`). It has no display name: names belong to a translation or to `BookNames` |
| `VerseLocation` | A book, a chapter and a verse, in one translation's numbering. Verse 0 is a Psalm's title where the translation keeps it outside the numbered verses. Sorts by book, chapter, verse |

## BookNames

`BookNames.match(_ text:)` gives `.book(Book)`, `.ambiguous([Book])` (the candidates in canon order) or `.notFound`. `BookNames.standard` is the table in the core's resources, in Russian, Ukrainian and English.

**Matching is exact after normalizing.** The same normalizing is applied to every table entry and to the input, so they meet in one dictionary key:

1. lower case;
2. stress marks removed (combining grave and acute); `й` and `ї` stay letters;
3. `ё` becomes `е`; every apostrophe (`’`, `ʼ`, `‘`, `` ` ``) becomes `'`;
4. dots removed;
5. a leading ordinal followed by a space becomes its number: `1-е`, `1-я`, `1-й`, `1е`, `1я`, `1-ое`, `1-ше`, `2-ге`, `3-тє`, `1-а`, `1st`, `2nd`, `3rd`, `4th`, and the Roman `I`, `II`, `III`, `IV`. Word ordinals (`Первая`, `Перша`, `First`) are not rewritten: the table lists them;
6. every space removed.

So `1-е Коринфянам`, `1 Кор.` and `1Кор` are one key, and so are `ПЕСНЬ ПЕСНЕЙ` and `Песнь песней`. A name that is only a prefix (`Иоан`) or has an extra letter matches nothing: near matches are IN-5, which comes later. Empty and digits-only text match nothing.

**A name listed for several books** is decided by the fixed table (`preferred` in the data file); without an entry there it is ambiguous. Each `preferred` key is also a name of its book.

| Short form | Book | Other meaning |
|---|---|---|
| `Ин` | John | Jonah (`Иона`) |
| `Иона`, `Ион` | Jonah | John (`Ин`) |
| `Ис` | Isaiah | Joshua (`Иис Нав`) |
| `Иак` | James | Jude |
| `Иуд` | Jude | James (`Иак`) |
| `Флп` | Philippians | Philemon |
| `Флм` | Philemon | Philippians |
| `1 Цар`, `2 Цар` | 1 Samuel, 2 Samuel | 1 Kings, 2 Kings in Ukrainian (`1 Царів`) |

Russian names the four books of Kingdoms: `1 Царств` and `2 Царств` are 1–2 Samuel, `3 Царств` and `4 Царств` are 1–2 Kings. English short forms that openbibleinfo lists for several books stay ambiguous: `Jud`, `Jd`, `Ju` (Judges, Jude), `Ph` (Philippians, Philemon), `Jo` (five books), `Ma`, `Ez`, `Ha`, `Hb`, `Ze`.

**A loaded translation's book names** are added with `adding([Book: String])`, which returns a new table. They match like the others and win no ties: an added name that another book already has comes out ambiguous, unless the fixed table decides it.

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
  - adds Russian forms the source lacks: `Иис Нав`, `Иис. Нав.`, `Притч`, `Еккл`, `Песнь песней`, `Деяния апостолов`, `Деяния святых апостолов`, `Откровение Иоанна`, `Апокалипсис`, `Ион`;
  - checks that each of the 66 books has at least one Russian, one Ukrainian and one English name.

  At the first build the file had 570 Russian, 1,371 Ukrainian and 3,637 English names (5,386 in all). The English names include the misspellings openbibleinfo lists on purpose (`Geneeses`).
- **Editing:** the file is ours now. Edit it by hand: add a name to its book's list, or an entry to `preferred` for a short form that should not be ambiguous. Tests in `BookNamesTests` cover each book by a Russian and an English name, the numbered books, the fixed table and the ambiguous forms.
