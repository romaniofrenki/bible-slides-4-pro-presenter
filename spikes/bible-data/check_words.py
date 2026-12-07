"""Spike S5: prove the converter keeps every word, without trusting its parser or eBible's VPL.

Usage:
  python3 -I check_words.py USFM_DIR CONVERTED_JSON

Each USFM file is stripped line by line, a different method from usfm_to_json.py's tokenizer:
lines that are not verse text by design (\\id \\h \\toc \\mt \\s headings, \\c) are dropped,
footnotes \\f...\\f* and |attributes removed, then every marker. The words left, in order,
must equal the words of the converted book, compared as runs of letters and digits so that
punctuation and the brackets around added words don't count.
"""
import argparse, json, os, re

NOT_TEXT = re.compile(r'^\\(id|h|toc\d|mt\d?|s\d?|c|b)\b')
FOOTNOTE = re.compile(r'\\f .*?\\f\*')
MARKER = re.compile(r'\\\+?[a-z]+\d*(\*| ?)')   # USFM: an opening marker includes one space after it
WORD = re.compile(r'\w+')   # runs of letters/digits: markup can't split or join them


def source_words(path):
    with open(path, encoding='utf-8-sig') as f:
        lines = f.read().splitlines()
    out = []
    for line in lines:
        if NOT_TEXT.match(line):
            continue
        line = re.sub(r'\\v \d+', ' ', FOOTNOTE.sub(' ', line))
        line = MARKER.sub('', re.sub(r'\|[^\\]*', '', line))   # a closing marker can sit inside a word
        out += WORD.findall(line)
    return out, lines


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('usfm_dir')
    ap.add_argument('converted_json')
    a = ap.parse_args()
    with open(a.converted_json, encoding='utf-8') as f:
        books = {b['usfm']: b for b in json.load(f)['books']}
    total = bad = 0
    for fn in sorted(os.listdir(a.usfm_dir)):
        if not fn.endswith('.usfm'):
            continue
        src, lines = source_words(os.path.join(a.usfm_dir, fn))
        book = books[lines[0].split()[1]]
        conv = WORD.findall(' '.join(v for ch in book['chapters'] for v in ch if v))
        total += len(src)
        if src != conv:
            bad += 1
            i = next((k for k, (x, y) in enumerate(zip(src, conv)) if x != y), min(len(src), len(conv)))
            print(f'{book["usfm"]}: source {len(src)} words, converted {len(conv)}; first difference at word {i}: '
                  f'{src[i:i + 4]} vs {conv[i:i + 4]}')
    print(f'{len(books)} books, {total:,} source words, {bad} books differ')


if __name__ == '__main__':
    main()
