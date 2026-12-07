"""One-time converter: the Copenhagen Alliance's versification mappings -> our numbering tables.

Usage (the source folder is the checked copy of nida-institute/versification's
`versification-mappings/standard-mappings` at the commit in SOURCE_COMMIT):

    python3 -I spikes/numbering/build_numbering_tables.py <standard-mappings folder> Sources/SlidesCore/Resources/numbering

It reads only `rsc.json` and `eng.json` with the standard library's `json` and runs nothing from the
source. For each scheme it converts the published `mappedVerses` one for one into pairs
(`{"from": "PSA 22:0-6", "to": ["PSA 23:0-6"]}`), drops the pairs of books outside the 66 of the
Protestant canon, leaves `maxVerses` out (verse counts come only from a translation's own data),
applies CORRECTIONS below, sorts the pairs in canon order of `from` (a stable sort, so pairs with the
same start keep the source's order), and writes `<scheme>.json` and `NOTICE.md`, which lists every
correction. A rerun gives identical bytes.

The table files are ours after this: a correction is made here, in CORRECTIONS, with its reason, and
the files are rebuilt, so the notice always lists what was changed.
"""

import json
import re
import sys

SOURCE_REPOSITORY = "https://github.com/nida-institute/versification"
SOURCE_COMMIT = "519af776ab65d89a51e37f750779250f940459ef"
SCHEMES = ["rsc", "eng"]

BOOKS = [
    "GEN", "EXO", "LEV", "NUM", "DEU", "JOS", "JDG", "RUT", "1SA", "2SA",
    "1KI", "2KI", "1CH", "2CH", "EZR", "NEH", "EST", "JOB", "PSA", "PRO",
    "ECC", "SNG", "ISA", "JER", "LAM", "EZK", "DAN", "HOS", "JOL", "AMO",
    "OBA", "JON", "MIC", "NAM", "HAB", "ZEP", "HAG", "ZEC", "MAL",
    "MAT", "MRK", "LUK", "JHN", "ACT", "ROM", "1CO", "2CO", "GAL", "EPH",
    "PHP", "COL", "1TH", "2TH", "1TI", "2TI", "TIT", "PHM", "HEB", "JAS",
    "1PE", "2PE", "1JN", "2JN", "3JN", "JUD", "REV",
]
assert len(BOOKS) == 66

# Our corrections to the published pairs, for the two bundled translations (the Synodal in `rsc`,
# the KJV in `eng`), each decided by reading both bundled texts of the chapter:
# (scheme, the published pair's `from` or None, the pairs that take its place, reason).
# None adds the pairs; an empty list removes the published pair. A pair is (from, [targets]),
# each `BOOK C:V` or `BOOK C:V-V` within one chapter; no targets means "no counterpart".
# The reasons are locations only, never Bible text.
CORRECTIONS = [
    ("rsc", "LEV 14:55", [("LEV 14:55", ["LEV 14:55-56"])],
     "The Synodal's 14:55 holds the KJV's 14:55 and 14:56; the table paired it with 14:56 only, which left the KJV's 14:55 unpaired."),
    ("rsc", "NEH 7:67", [],
     "The Synodal and the KJV number Nehemiah 7 alike, verse 68 included, but the two tables place verse 68 differently in the common numbering (`rsc` joins it to 67, `eng` keeps its number), which paired verses 67–69 wrongly. Both tables now leave the chapter as it is."),
    ("rsc", "NEH 7:68", [], "As for NEH 7:67."),
    ("rsc", "NEH 7:69-73", [], "As for NEH 7:67."),
    ("eng", "NEH 7:69-73", [], "As for `rsc` NEH 7:67."),
    ("rsc", "PSA 84:0-14", [("PSA 84:0", ["PSA 85:1"]), ("PSA 84:1-14", ["PSA 85:1-14"])],
     "The bundled Synodal splits the title of its Psalm 84 over 84:0 and 84:1, and both are the KJV's title 85:0; the table paired 84:0 with nothing."),
    ("rsc", "PSA 86:0-1", [("PSA 86:1", ["PSA 87:0"])],
     "The Synodal's 86:1 is the title, the KJV's 87:0, which the table paired with nothing; the Synodal's 86:2 holds the KJV's 87:1 and 87:2, so 86:1 no longer shares 87:1."),
    ("rsc", "PSA 115:0", [("PSA 115:0", [])],
     "Title only in the Synodal; the table paired it with the KJV's 116:10, which is the Synodal's 115:1."),
    ("rsc", "PSA 147:0", [("PSA 147:0", [])],
     "Title only in the Synodal; the table paired it with the KJV's 147:12, which is the Synodal's 147:1."),
    ("rsc", "ISA 3:19", [("ISA 3:19", ["ISA 3:19-20"])],
     "The Synodal's 3:19 holds the KJV's 3:19 and 3:20; the table paired it with 3:20 only, which left the KJV's 3:19 unpaired."),
    ("rsc", "ISA 63:19", [],
     "The Synodal and the KJV number Isaiah 63:19 to 64:12 alike, but the two tables split the common 63:19 differently (`eng` keeps the KJV's 64:1 at 64:1), which paired the KJV's 64:1 and 64:2 with the Synodal's 64:2. Both tables now leave these chapters as they are."),
    ("rsc", "ISA 64:1", [], "As for ISA 63:19."),
    ("rsc", "ISA 64:2-12", [], "As for ISA 63:19."),
    ("eng", "ISA 64:2-12", [], "As for `rsc` ISA 63:19."),
    ("rsc", None, [("ACT 19:40", ["ACT 19:40-41"])],
     "The Synodal's 19:40 holds the KJV's 19:40 and 19:41; the table didn't pair the KJV's 19:41."),
    ("rsc", "2CO 11:32", [("2CO 11:32", ["2CO 11:32-33"])],
     "The Synodal's 11:32 holds the KJV's 11:32 and 11:33; the table paired it with 11:33 only, which left the KJV's 11:32 unpaired."),
    ("rsc", None, [("2CO 13:12", ["2CO 13:12-13"]), ("2CO 13:13", ["2CO 13:14"])],
     "The Synodal's 13:12 holds the KJV's 13:12 and 13:13, and its 13:13 is the KJV's 13:14; the table paired the verses by number."),
    ("eng", "1SA 20:42", [("1SA 20:42", ["1SA 20:42", "1SA 21:1"])],
     "The KJV's 20:42 holds the common 20:42 and 21:1 (the Synodal's 20:42 and 20:43); the table paired it with 21:1 only, which left the Synodal's 20:42 unpaired."),
    ("eng", "PSA 51:0", [("PSA 51:0", ["PSA 51:1-2"])],
     "The KJV's title holds both verses of the common title, the Synodal's 50:1 and 50:2; the table paired it with the second only."),
    ("eng", "PSA 52:0", [("PSA 52:0", ["PSA 52:1-2"])],
     "The KJV's title holds both verses of the common title, the Synodal's 51:1 and 51:2; the table paired it with the second only."),
    ("eng", "PSA 54:0", [("PSA 54:0", ["PSA 54:1-2"])],
     "The KJV's title holds both verses of the common title, the Synodal's 53:1 and 53:2; the table paired it with the second only."),
    ("eng", "PSA 60:0", [("PSA 60:0", ["PSA 60:1-2"])],
     "The KJV's title holds both verses of the common title, the Synodal's 59:1 and 59:2; the table paired it with the second only."),
    ("eng", None, [("PSA 66:0", ["PSA 66:1"])],
     "The KJV's title 66:0 is the start of the common 66:1 (the Synodal's 65:1 holds the title and the KJV's 66:1); the table paired it with nothing."),
]

REFERENCE = re.compile(r"^([1-3A-Z]{3}) (\d+):(\d+)(?:-(\d+))?$")


def parse(reference):
    """(book index, chapter, first verse, last verse) of a reference in the tables' notation."""
    match = REFERENCE.match(reference)
    if not match:
        raise ValueError("not a reference in the tables' notation: " + reference)
    book, chapter, first, last = match.groups()
    first = int(first)
    last = int(last) if last is not None else first
    if last < first:
        raise ValueError("a backwards range: " + reference)
    return BOOKS.index(book) if book in BOOKS else None, int(chapter), first, last


def is_canon(reference):
    return reference.split(" ")[0] in BOOKS


def pairs_of(mapped):
    """The published pairs of the 66 books, one for one, and how many were dropped."""
    pairs, dropped = [], 0
    for source, target in mapped.items():
        if not (is_canon(source) and is_canon(target)):
            dropped += 1
            continue
        parse(source)
        parse(target)
        pairs.append({"from": source, "to": [target]})
    return pairs, dropped


def correct(scheme, pairs):
    """Applies the scheme's corrections; returns the notice's lines (scheme, before, after, reason)."""
    lines = []
    for corrected_scheme, source, replacements, reason in CORRECTIONS:
        if corrected_scheme != scheme:
            continue
        for new_source, targets in replacements:
            for reference in [new_source] + targets:
                parse(reference)
        before = None
        if source is not None:
            found = [index for index, pair in enumerate(pairs) if pair["from"] == source]
            assert len(found) == 1, "a corrected pair isn't in the table: " + source
            before = pairs.pop(found[0])
        pairs.extend({"from": new_source, "to": list(targets)} for new_source, targets in replacements)
        lines.append((scheme, before, replacements, reason))
    return lines


def canon_key(pair):
    book, chapter, first, _ = parse(pair["from"])
    return book, chapter, first


def table_text(scheme, pairs):
    rows = [json.dumps(pair, ensure_ascii=False) for pair in pairs]
    body = ",\n".join("    " + row for row in rows)
    return '{\n  "scheme": "' + scheme + '",\n  "pairs": [\n' + body + "\n  ]\n}\n"


def written(pair):
    targets = pair["to"]
    return "`" + pair["from"] + "` → " + (", ".join("`" + t + "`" for t in targets) if targets else "nothing")


def written_all(pairs):
    return "; ".join(written({"from": source, "to": targets}) for source, targets in pairs) if pairs else "removed"


def notice_text(corrections):
    lines = [
        "# The numbering tables: origin and licence",
        "",
        "`rsc.json` and `eng.json` are derived from the versification mappings of",
        "[nida-institute/versification](" + SOURCE_REPOSITORY + "),",
        "commit `" + SOURCE_COMMIT + "` (files `versification-mappings/standard-mappings/rsc.json` and `eng.json`),",
        "by the Copenhagen Alliance Versification Working Group",
        "(rsc: Peter Kirk, corrected by Matjaž Črnivec; eng: Reinier de Blois and Neil Rees).",
        "",
        "They are licensed under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/),",
        "the licence of the original data. Credit: Copenhagen Alliance Versification Working Group,",
        "nida-institute/versification.",
        "",
        "**The data was changed.** It was converted to our shape (one pair per entry, each with a list of",
        "targets), the pairs of the deuterocanonical books were dropped, `maxVerses` was left out (verse",
        "counts come from each translation's own data), and the pairs below were corrected so that they",
        "pair the two bundled translations (the Synodal in `rsc`, the King James Version in `eng`) right.",
        "How the files were built: `docs/system/numbering.md`; the script is",
        "`spikes/numbering/build_numbering_tables.py`.",
        "",
        "## Corrections",
        "",
    ]
    if not corrections:
        lines.append("None.")
    else:
        lines.append("| Table | Before | After | Why |")
        lines.append("|---|---|---|---|")
        for scheme, before, after, reason in corrections:
            lines.append("| `" + scheme + "` | " + (written(before) if before else "none") + " | "
                         + written_all(after) + " | " + reason + " |")
    return "\n".join(lines) + "\n"


def main():
    if len(sys.argv) != 3:
        sys.exit("usage: build_numbering_tables.py <standard-mappings folder> <output folder>")
    source_folder, output_folder = sys.argv[1], sys.argv[2]
    corrections = []
    for scheme in SCHEMES:
        with open(source_folder + "/" + scheme + ".json", encoding="utf-8") as file:
            published = json.load(file)
        pairs, dropped = pairs_of(published["mappedVerses"])
        read = len(published["mappedVerses"])
        lines = correct(scheme, pairs)
        corrections += lines
        pairs.sort(key=canon_key)
        sources = [pair["from"] for pair in pairs]
        assert len(sources) == len(set(sources)), "two pairs with the same `from` in " + scheme
        with open(output_folder + "/" + scheme + ".json", "w", encoding="utf-8", newline="\n") as file:
            file.write(table_text(scheme, pairs))
        print(scheme + ": read " + str(read) + ", dropped " + str(dropped) + ", corrected " + str(len(lines))
              + ", wrote " + str(len(pairs)) + " pairs")
    with open(output_folder + "/NOTICE.md", "w", encoding="utf-8", newline="\n") as file:
        file.write(notice_text(corrections))


if __name__ == "__main__":
    main()
