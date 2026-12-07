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
# (scheme, action, from, to, reason). `action` is "replace" (the pair with this `from` gets these
# targets), "add" (a new pair) or "remove" (the pair with this `from` goes). `to` is a list of
# targets, each `BOOK C:V` or `BOOK C:V-V` within one chapter; an empty list is "no counterpart".
CORRECTIONS = []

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
    """Applies the scheme's corrections; returns the notice's lines (before, after, reason)."""
    lines = []
    for corrected_scheme, action, source, targets, reason in CORRECTIONS:
        if corrected_scheme != scheme:
            continue
        for reference in [source] + targets:
            parse(reference)
        found = [index for index, pair in enumerate(pairs) if pair["from"] == source]
        if action == "add":
            assert not found, "an added pair's `from` is already in the table: " + source
            pairs.append({"from": source, "to": list(targets)})
            lines.append((scheme, None, (source, targets), reason))
        elif action == "replace":
            assert len(found) == 1, "a replaced pair isn't in the table: " + source
            before = pairs[found[0]]
            pairs[found[0]] = {"from": source, "to": list(targets)}
            lines.append((scheme, (source, before["to"]), (source, targets), reason))
        elif action == "remove":
            assert len(found) == 1, "a removed pair isn't in the table: " + source
            before = pairs.pop(found[0])
            lines.append((scheme, (source, before["to"]), None, reason))
        else:
            raise ValueError("unknown action: " + action)
    return lines


def canon_key(pair):
    book, chapter, first, _ = parse(pair["from"])
    return book, chapter, first


def table_text(scheme, pairs):
    rows = [json.dumps(pair, ensure_ascii=False) for pair in pairs]
    body = ",\n".join("    " + row for row in rows)
    return '{\n  "scheme": "' + scheme + '",\n  "pairs": [\n' + body + "\n  ]\n}\n"


def written(pair):
    if pair is None:
        return "none"
    source, targets = pair
    return "`" + source + "` → " + (", ".join("`" + t + "`" for t in targets) if targets else "nothing")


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
            lines.append("| `" + scheme + "` | " + written(before) + " | " + written(after) + " | " + reason + " |")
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
