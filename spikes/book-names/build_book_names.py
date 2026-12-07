"""One-time converter: openbibleinfo's book-name YAML -> Sources/SlidesCore/Resources/book-names.json.

Usage (the source folder is the checked copy of
openbibleinfo/Bible-Passage-Reference-Parser-Languages at the commit named in book-names.NOTICE.md):

    python3 -I spikes/book-names/build_book_names.py <source-folder> Sources/SlidesCore/Resources/book-names.json

It reads only data/{rus,ukr,eng}.yaml with yaml.safe_load and runs nothing from the source.
It keeps the 66 Protestant books, expands the ordinal variables of numbered books into plain strings,
strips stress marks, drops the listed source slips, adds the listed usual forms the source lacks, and
writes the `preferred` table. Output is sorted, so a rerun gives identical bytes.

After the first build the JSON file is ours and is edited by hand; this script records how it began.
"""

import json
import re
import sys
import unicodedata

import yaml

LANGUAGES = ["rus", "ukr", "eng"]

OSIS_TO_USFM = {
    "Gen": "GEN", "Exod": "EXO", "Lev": "LEV", "Num": "NUM", "Deut": "DEU", "Josh": "JOS",
    "Judg": "JDG", "Ruth": "RUT", "1Sam": "1SA", "2Sam": "2SA", "1Kgs": "1KI", "2Kgs": "2KI",
    "1Chr": "1CH", "2Chr": "2CH", "Ezra": "EZR", "Neh": "NEH", "Esth": "EST", "Job": "JOB",
    "Ps": "PSA", "Prov": "PRO", "Eccl": "ECC", "Song": "SNG", "Isa": "ISA", "Jer": "JER",
    "Lam": "LAM", "Ezek": "EZK", "Dan": "DAN", "Hos": "HOS", "Joel": "JOL", "Amos": "AMO",
    "Obad": "OBA", "Jonah": "JON", "Mic": "MIC", "Nah": "NAM", "Hab": "HAB", "Zeph": "ZEP",
    "Hag": "HAG", "Zech": "ZEC", "Mal": "MAL",
    "Matt": "MAT", "Mark": "MRK", "Luke": "LUK", "John": "JHN", "Acts": "ACT", "Rom": "ROM",
    "1Cor": "1CO", "2Cor": "2CO", "Gal": "GAL", "Eph": "EPH", "Phil": "PHP", "Col": "COL",
    "1Thess": "1TH", "2Thess": "2TH", "1Tim": "1TI", "2Tim": "2TI", "Titus": "TIT",
    "Phlm": "PHM", "Heb": "HEB", "Jas": "JAS", "1Pet": "1PE", "2Pet": "2PE", "1John": "1JN",
    "2John": "2JN", "3John": "3JN", "Jude": "JUD", "Rev": "REV",
}
assert len(OSIS_TO_USFM) == 66

# Source slips: (language, book, alias) that name another book.
DROPPED = {
    ("ukr", "PHM", "Послання до Филипійців"),  # "to the Philippians", listed under Philemon
    ("ukr", "2JN", "Послання до Тита"),  # "to Titus", listed under 2 John
}

# Usual forms the source lacks (Russian church usage), as (language, book, alias).
ADDED = [
    ("rus", "JOS", "Иис Нав"),
    ("rus", "PRO", "Притч"),
    ("rus", "PRO", "Притчей"),
    ("rus", "ECC", "Еккл"),
    ("rus", "ECC", "Екклесиаста"),
    ("rus", "SNG", "Песнь песней"),
    ("rus", "SNG", "Песня песней"),
    ("rus", "PSA", "Псалтырь"),
    ("rus", "ISA", "Исайя"),
    ("rus", "ISA", "Исайи"),
    ("rus", "LAM", "Плач Иер"),
    ("rus", "GEN", "Бытия"),
    ("rus", "NUM", "Чисел"),
    ("rus", "NUM", "Числ"),
    ("rus", "DEU", "Второзакония"),
    ("rus", "EST", "Есфири"),
    ("rus", "MAT", "Матфей"),
    ("rus", "MAT", "Матф"),
    ("rus", "LUK", "Лук"),
    ("rus", "JHN", "Иоанн"),
    ("rus", "JHN", "Иоан"),
    ("rus", "1JN", "1 Иоанн"),
    ("rus", "2JN", "2 Иоанн"),
    ("rus", "3JN", "3 Иоанн"),
    ("rus", "1JN", "1 Иоан"),
    ("rus", "2JN", "2 Иоан"),
    ("rus", "3JN", "3 Иоан"),
    ("rus", "ACT", "Деяния апостолов"),
    ("rus", "ACT", "Деяния святых апостолов"),
    ("rus", "1CO", "1 Послание к Коринфянам"),
    ("rus", "2CO", "2 Послание к Коринфянам"),
    ("rus", "1TH", "1 Послание к Фессалоникийцам"),
    ("rus", "2TH", "2 Послание к Фессалоникийцам"),
    ("rus", "1TH", "1 Фесс"),
    ("rus", "2TH", "2 Фесс"),
    ("rus", "1TI", "1 Послание к Тимофею"),
    ("rus", "2TI", "2 Послание к Тимофею"),
    ("rus", "1TI", "1 Тимофей"),
    ("rus", "2TI", "2 Тимофей"),
    ("rus", "JAS", "Иаков"),
    ("rus", "1PE", "1 Петр"),
    ("rus", "2PE", "2 Петр"),
    ("rus", "REV", "Откровение Иоанна"),
    ("rus", "REV", "Откровение Иоанна Богослова"),
    ("rus", "REV", "Апокалипсис"),
    ("rus", "REV", "Апок"),
    ("rus", "JON", "Ион"),
]

# Our fixed table: short forms that could mean two books, resolved to the usual one.
# Each key is also added as an alias of its book.
PREFERRED = {
    "Ин": "JHN",
    "Иона": "JON",
    "Ион": "JON",
    "Ис": "ISA",
    "Иак": "JAS",
    "Иуд": "JUD",
    "Флп": "PHP",
    "Флм": "PHM",
    # Russian `1 Цар`/`2 Цар` are 1-2 Samuel (1-2 Царств); Ukrainian uses the same letters for 1-2 Kings (Царів).
    "1 Цар": "1SA",
    "2 Цар": "2SA",
}


def clean(text):
    """NFC, no stress marks, and Latin look-alike vowels inside Cyrillic words made Cyrillic."""
    decomposed = unicodedata.normalize("NFD", text)
    decomposed = decomposed.replace("́", "").replace("̀", "")
    text = unicodedata.normalize("NFC", decomposed)
    words = []
    for word in text.split(" "):
        if re.search("[а-яёіїєґ]", word, re.IGNORECASE) and re.search("[a-z]", word, re.IGNORECASE):
            word = word.translate(str.maketrans("aeiocpxyAEIOCPXY", "аеіосрхуАЕІОСРХУ"))
        words.append(word)
    return " ".join(words).strip()


def entries(language, data):
    """Yields (book code, alias) for the 66 books."""
    for item in data["books"]:
        osis = item["osis"]
        texts = item["texts"]
        if isinstance(osis, str):
            targets = [(osis, None)]
        else:
            targets = []
            for sub in osis:
                if isinstance(sub, str):  # a short form the source lists for several books
                    targets.append((sub, None))
                else:
                    targets.append((sub["osis"], sub.get("before")))
        for book, before in targets:
            code = OSIS_TO_USFM.get(book)
            if code is None:
                continue  # deuterocanon
            for text in texts:
                prefixes = [None] if before is None else before
                for prefix in prefixes:
                    alias = clean(text if prefix is None else f"{prefix} {text}")
                    if (language, code, alias) not in DROPPED:
                        yield code, alias


def main(source, output):
    books = {code: set() for code in OSIS_TO_USFM.values()}
    by_language = {}
    for language in LANGUAGES:
        with open(f"{source}/data/{language}.yaml", encoding="utf-8") as f:
            data = yaml.safe_load(f)
        aliases = {code: set() for code in books}
        for code, alias in entries(language, data):
            aliases[code].add(alias)
        by_language[language] = aliases
    for language, code, alias in ADDED:
        by_language[language][code].add(alias)
    for alias, code in PREFERRED.items():
        by_language["rus"][code].add(alias)

    for language, aliases in by_language.items():
        missing = [code for code, names in aliases.items() if not names]
        if missing:
            sys.exit(f"{language}: no names for {missing}")
        for code, names in aliases.items():
            books[code] |= names
        print(f"{language}: {sum(len(n) for n in aliases.values())} aliases")

    order = list(OSIS_TO_USFM.values())
    result = {
        "books": {code: sorted(books[code]) for code in order},
        "preferred": dict(sorted(PREFERRED.items())),
    }
    print(f"total: {sum(len(n) for n in books.values())} aliases for {len(books)} books")
    with open(output, "w", encoding="utf-8") as f:
        json.dump(result, f, ensure_ascii=False, indent=1)
        f.write("\n")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
