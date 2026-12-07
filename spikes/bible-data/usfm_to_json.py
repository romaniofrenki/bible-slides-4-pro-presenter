"""Spike S5: convert a folder of eBible.org USFM files into one verse-data JSON file.

Usage:
  python3 -I usfm_to_json.py USFM_DIR OUT_JSON --id russyn --name "..." --language ru --versification rsc

Output shape:
  {"id", "name", "language", "versification",
   "books": [{"usfm": "GEN", "index": 1, "name": "Бытие", "chapters": [["v1 text", "v2 text", ...], ...]}]}

Rules (what is converted and why: docs/research/2026-12-07-synodal-data.md):
- Verse text = the \\v text plus every continuation (\\p \\m \\q1 \\q2 \\pi ...), joined with one space.
- All text between \\c and \\v 1 (a \\d Psalm superscription, and any \\m or \\q line before the
  first verse, e.g. Ps 72 "Псалом Асафа.") goes in front of verse 1, in order: that is where
  ProPresenter's RST stores superscriptions. eBible's own VPL keeps \\d but drops the \\m lines.
- Character markup is unwrapped: \\w ...|attrs\\w*, \\nd, \\wj, \\tl keep their words;
  \\add ...\\add* (translator-added words, italic in print) becomes [...].
- Footnotes \\f ...\\f*, headings (\\s1, \\mt1, \\toc*) and blank lines (\\b) are not verse text.
- BOM stripped; runs of whitespace collapsed to one space; ends trimmed.
Any marker not listed here stops the run, so nothing unknown slips into the text.
"""
import argparse, collections, gzip, json, os, re

USFM_ORDER = ('GEN EXO LEV NUM DEU JOS JDG RUT 1SA 2SA 1KI 2KI 1CH 2CH EZR NEH EST JOB PSA PRO '
              'ECC SNG ISA JER LAM EZK DAN HOS JOL AMO OBA JON MIC NAM HAB ZEP HAG ZEC MAL '
              'MAT MRK LUK JHN ACT ROM 1CO 2CO GAL EPH PHP COL 1TH 2TH 1TI 2TI TIT PHM HEB JAS '
              '1PE 2PE 1JN 2JN 3JN JUD REV').split()
INDEX = {code: i + 1 for i, code in enumerate(USFM_ORDER)}

PARAGRAPH = {'p', 'm', 'q', 'q1', 'q2', 'q3', 'pi', 'pi1', 'mi', 'nb', 'li', 'li1', 'pc'}
IGNORED_BLOCK = {'s', 's1', 's2', 'mt', 'mt1', 'mt2', 'toc1', 'toc2', 'toc3', 'b', 'rem', 'ide'}
UNWRAP = {'w', 'nd', 'wj', 'tl'}            # keep the words, drop the markup
BRACKET = {'add': ('[', ']')}              # translator-added words
TOKEN = re.compile(r'\\(\+?)([a-z]+[0-9]*)(?:(\*)| ?)')   # an opening marker eats one space
FOOTNOTE = re.compile(r'\\f .*?\\f\*', re.S)
ATTRS = re.compile(r'\|[^\\]*')


def parse(text, counts):
    """Return (usfm_id, name, {chapter: {verse: [parts]}}) for one USFM file."""
    text = text.lstrip('\ufeff')
    n_fn = len(FOOTNOTE.findall(text))
    if n_fn:
        counts['footnotes \\f dropped'] += n_fn
        text = FOOTNOTE.sub('', text)
    book_id = name = None
    chapters = {}
    chapter = verse = None
    preamble = None          # text after \c and before the first \v: goes in front of verse 1
    target = None
    pos = 0
    tokens = list(TOKEN.finditer(text)) + [None]
    for i, m in enumerate(tokens):
        end = m.start() if m else len(text)
        plain = text[pos:end]
        pos = m.end() if m else len(text)
        # route the plain text that follows the previous token
        if target is not None and plain:
            target.append(ATTRS.sub('', plain))
        if m is None:
            break
        plus, tag, star = m.group(1), m.group(2), m.group(3) or ''
        counts['\\' + plus + tag + star] += 1
        nxt = tokens[i + 1]
        seg = text[pos:(nxt.start() if nxt else len(text))]
        if tag == 'id':
            book_id = seg.split()[0]
            target = None
            pos += len(seg)
        elif tag == 'h':
            name = seg.strip()
            target = None
            pos += len(seg)
        elif tag == 'c':
            chapter = int(seg.split()[0])
            chapters[chapter] = {}
            verse, target = None, None
            preamble = []
            pos += len(seg)
        elif tag == 'v':
            mv = re.match(r'\s*(\d+)\s?', seg)
            verse = int(mv.group(1))
            pos += mv.end()
            chapters[chapter][verse] = target = []
            if preamble is not None and ''.join(preamble).strip():
                if verse != 1:
                    raise SystemExit(f'{book_id} {chapter}: text before verse {verse}')
                target.extend(preamble + [' '])
                counts['chapters with text put before verse 1'] += 1
            preamble = None
        elif tag == 'd':
            target = preamble if preamble is not None else None
            if target is None:
                raise SystemExit(f'{book_id} {chapter}: \\d after a verse')
        elif tag in PARAGRAPH:
            # continues the current verse, or the text waiting for verse 1
            target = chapters[chapter][verse] if verse is not None else preamble
        elif tag in IGNORED_BLOCK:
            target = None
        elif tag in UNWRAP:
            pass
        elif tag in BRACKET:
            if target is not None:
                target.append(BRACKET[tag][1 if star else 0])
        else:
            raise SystemExit(f'unknown marker \\{plus}{tag}{star} in {book_id}')
    return book_id, name, chapters


def clean(parts):
    t = re.sub(r'\s+', ' ', ''.join(parts)).strip()
    return re.sub(r'\[ ', '[', re.sub(r' \]', ']', t))   # "\+add  it" leaves a space inside the bracket


def convert(usfm_dir, meta, counts):
    books = {}
    for fn in sorted(os.listdir(usfm_dir)):
        if not fn.endswith('.usfm'):
            continue
        with open(os.path.join(usfm_dir, fn), encoding='utf-8') as f:
            raw = f.read()
        if raw.startswith('\ufeff'):
            counts['BOM stripped'] += 1
        book_id, name, chapters = parse(raw, counts)
        if book_id not in INDEX:
            raise SystemExit(f'{fn}: book {book_id} is not one of the 66')
        out = []
        for c in range(1, max(chapters) + 1):
            verses = chapters.get(c, {})
            if not verses:
                raise SystemExit(f'{book_id} {c}: chapter missing')
            row = []
            for v in range(1, max(verses) + 1):
                if v not in verses:
                    counts['verse gaps (stored as null)'] += 1
                    row.append(None)
                else:
                    t = clean(verses[v])
                    if not t:
                        counts['empty verses'] += 1
                    row.append(t)
            out.append(row)
        books[book_id] = {'usfm': book_id, 'index': INDEX[book_id], 'name': name, 'chapters': out}
    missing = [b for b in USFM_ORDER if b not in books]
    if missing:
        counts['books missing: ' + ' '.join(missing)] += 1
    return dict(meta, books=[books[b] for b in USFM_ORDER if b in books])


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('usfm_dir')
    ap.add_argument('out_json')
    ap.add_argument('--id', required=True)
    ap.add_argument('--name', required=True)
    ap.add_argument('--language', required=True)
    ap.add_argument('--versification', required=True)
    a = ap.parse_args()
    counts = collections.Counter()
    data = convert(a.usfm_dir, {'id': a.id, 'name': a.name, 'language': a.language,
                                'versification': a.versification}, counts)
    blob = json.dumps(data, ensure_ascii=False, separators=(',', ':')).encode('utf-8')
    with open(a.out_json, 'wb') as f:
        f.write(blob)
    n_verses = sum(1 for b in data['books'] for ch in b['chapters'] for v in ch if v is not None)
    n_ch = sum(len(b['chapters']) for b in data['books'])
    print(f'{a.id}: {len(data["books"])} books, {n_ch} chapters, {n_verses} verses')
    print(f'size: {len(blob):,} bytes raw, {len(gzip.compress(blob, 9)):,} bytes gzip -9')
    for k, n in sorted(counts.items(), key=lambda kv: -kv[1]):
        print(f'  {n:7d}  {k}')


if __name__ == '__main__':
    main()
