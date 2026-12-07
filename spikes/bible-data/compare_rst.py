"""Spike S5: compare eBible russyn (converted by usfm_to_json.py) with a copy of ProPresenter's RST.

Usage:
  python3 -I compare_rst.py RUSSYN_JSON RST_SQLITE [--show CLASS] [--refs N]

RST_SQLITE is the .sqlite3 extracted from a COPY of rst-ru.rvbible; it is opened read-only.
The report prints references only, never RST text; --show CLASS prints both sides of
the first verses in one class, for looking at by hand.

Sections:
  1. verse counts, verses missing on either side
  2. numbering differences: verses whose text sits under another number on the other side
  3. text differences on shared verse numbers, classified by stepwise normalization
  4. the gate: the ticket's test verses after the proposed cleaner, on both sides
"""
import argparse, collections, difflib, json, re, sqlite3, unicodedata

BOOK_NAMES = {}  # index -> eBible name, filled on load; used for readable references
BOOK_USFM = {}   # index -> USFM book code, filled on load


# ---------------------------------------------------------------- loading

def load_russyn(path):
    with open(path, encoding='utf-8') as f:
        data = json.load(f)
    verses = {}
    for b in data['books']:
        BOOK_NAMES[b['index']] = b['name']
        BOOK_USFM[b['index']] = b['usfm']
        for c, chapter in enumerate(b['chapters'], 1):
            for v, text in enumerate(chapter, 1):
                if text is not None:
                    verses[(b['index'], c, v)] = text
    return verses


def load_rst(path):
    con = sqlite3.connect(f'file:{path}?mode=ro', uri=True)
    q = '''select b.ZBOOK_INDEX, c.ZCHAPTER_NUMBER, v.ZVERSE_NUMBER, v.ZVERSE_CONTENT
           from ZVERSE v join ZCHAPTER c on v.ZTOCHAPTER = c.Z_PK join ZBOOK b on c.ZTOBOOK = b.Z_PK'''
    verses, dup = {}, []
    for b, c, v, t in con.execute(q):    # keyed by chapter NUMBER: Romans has two rows numbered 14
        if (b, c, v) in verses:
            dup.append((b, c, v))
        verses[(b, c, v)] = t
    rows = con.execute('select ZBOOK_INDEX, count(*) from ZCHAPTER join ZBOOK on ZTOBOOK = ZBOOK.Z_PK '
                       'group by ZTOBOOK, ZCHAPTER_NUMBER having count(*) > 1').fetchall()
    con.close()
    return verses, dup, rows


def ref(key):
    b, c, v = key
    return f'{BOOK_NAMES.get(b, b)} {c}:{v}'


# ---------------------------------------------------------------- the proposed cleaner
# Each rule converts a file-format artifact only (SRC-8). Applied per source.

DASH = '—'


PARTICLE_HYPHEN = re.compile(r'(?i)\b(кое|кой)--|--(?=(нибудь|либо|то|ка|таки)\b)')


def rst_hyphens(t):
    """RST's `--` also stands for a word hyphen before these particles (что--нибудь)."""
    return PARTICLE_HYPHEN.sub(lambda m: m.group(0).replace('--', '-'), t)


def clean_rst(t):
    t = re.sub(r'\s+', ' ', t).strip()                    # stray whitespace
    t = t.replace('^^', '')                                # superscription markup
    t = rst_hyphens(t)
    t = re.sub(r' ?-- ?', f' {DASH} ', t)                  # otherwise an ASCII stand-in for a spaced dash
    t = t.replace('`', '“').replace("'", '”')    # TeX-style quotes -> russyn's marks. Swapped per
                                                           # character: 191 verses only open or only close a
                                                           # quote, and ' never sits between two letters
    return re.sub(r'\s+', ' ', t).strip()


# Slips of the russyn file at one place each, where the printed word is not in doubt.
# Keyed by (book index, chapter, verse): [(from, to)]. Each `from` must occur exactly once.
RUSSYN_ERRATA = {
    (4, 7, 2): [('се- мейств', 'семейств')],                 # Num 7:2: a typesetting line break left in
    (6, 5, 6): [('перемëр', 'перемёр')],                     # Josh 5:6: Latin e-diaeresis for Cyrillic yo
    (15, 5, 6): [('своими- Афарсахеями', 'своими — Афарсахеями')],  # Ezra 5:6: dash typed as `word-`
    (20, 10, 31): [('отсечëтся', 'отсечётся')],              # Prov 10:31: Latin e-diaeresis for yo
    (52, 4, 6): [('Господь- мститель', 'Господь — мститель')],  # 1 Thess 4:6: dash typed as `word-`
}


def clean_russyn(key, t):
    t = re.sub(r'\s+', ' ', t).strip()
    for wrong, right in RUSSYN_ERRATA.get(key, ()):
        assert t.count(wrong) == 1, (key, wrong)
        t = t.replace(wrong, right)
    t = re.sub(r'(?<=\S) - (?=\S)', f' {DASH} ', t)        # spaced hyphen stands for a dash
    t = re.sub(r'(?<=[,;:.!?”])-( |$)', f' {DASH} ', t)    # `,- ` -> `, — ` (the comma stays)
    t = re.sub(r' -$', f' {DASH}', t)                      # verse-final ` -` -> ` —`
    return re.sub(r'\s+', ' ', t).strip()


# ---------------------------------------------------------------- stepwise normalization for classifying
# Each step is applied to BOTH sides on top of the previous ones. A class is counted for a verse
# when its step shrinks the difference between the two sides.

def step_ws(t):        return re.sub(r'\s+', ' ', t).strip()
def step_super(t):     return t.replace('^^', '')
def step_dash(t):
    t = re.sub(r'\s*--\s*', DASH, rst_hyphens(t))
    t = re.sub(r'\s+-\s+', DASH, t)
    t = re.sub(r'(?<=[,;:.!?”"])-(\s|$)', DASH, t)
    return re.sub(r'\s*' + DASH + r'\s*', DASH, t)
def step_quotes(t):    return re.sub(r'[`\'“”«»„"]', '"', t)
def step_brackets(t):  return re.sub(r'\s+', ' ', t.replace('[', '').replace(']', '')).strip()
def step_latin_e(t):   return t.replace('ë', 'ё')
def step_yo(t):        return t.replace('ё', 'е').replace('Ё', 'Е')
def step_case(t):      return t.lower()
def step_dash_any(t):  return re.sub(r'\s*' + DASH + r'\s*', ' ', t)          # a dash on one side only
def step_punct(t):
    t = ''.join(' ' if unicodedata.category(ch).startswith('P') else ch for ch in t)
    return re.sub(r'\s+', ' ', t).strip()

STEPS = [
    ('whitespace', step_ws),
    ('^^ superscription markup', step_super),
    ('dash form (-- / spaced -)', step_dash),
    ('quote form (`...\' / “...”)', step_quotes),
    ('[added words] brackets', step_brackets),
    ('Latin ë typed for ё', step_latin_e),
    ('ё vs е', step_yo),
    ('capitalization', step_case),
    ('dash present on one side only', step_dash_any),
    ('other punctuation', step_punct),
]


def opcodes(a, b, split=False):
    """Differing (rst fragment, russyn fragment) pairs; by word when split is true."""
    if a == b:
        return []
    x, y = (a.split(), b.split()) if split else (a, b)
    sm = difflib.SequenceMatcher(None, x, y, autojunk=False)
    j = ' '.join if split else ''.join
    return [(j(x[i1:i2]), j(y[j1:j2])) for op, i1, i2, j1, j2 in sm.get_opcodes() if op != 'equal']


def _no_letters(f, g):
    return not any(ch.isalpha() for ch in f + g)


def _unquoted_same(f, g):
    q = '`\'\u201c\u201d"'
    return f.lower().strip(q) == g.lower().strip(q) or _no_letters(f, g)


# A step's class is counted only for fragment pairs that are purely of that kind, so a
# comma inside an extra clause counts as wording, not as punctuation.
PURE = {
    'whitespace': lambda f, g: not f.strip() and not g.strip(),
    '^^ superscription markup': lambda f, g: '^' in f + g,
    'dash form (-- / spaced -)': lambda f, g: _no_letters(f, g),
    'quote form (`...\' / \u201c...\u201d)': _unquoted_same,
    '[added words] brackets': lambda f, g: _no_letters(f, g),
    'Latin \u00eb typed for \u0451': lambda f, g: True,
    '\u0451 vs \u0435': lambda f, g: True,
    'capitalization': lambda f, g: f != g and f.lower() == g.lower(),
    'dash present on one side only': lambda f, g: _no_letters(f, g),
    'other punctuation': lambda f, g: _no_letters(f, g),
}


def distance(a, b):
    return sum(max(len(f), len(g)) for f, g in opcodes(a, b))


def classify(a, b):
    """Return (classes present, residual wording distance, {class: [(rst frag, russyn frag)]})."""
    found, patterns = [], {}
    before = opcodes(a, b)
    d = sum(max(len(f), len(g)) for f, g in before)
    for name, fn in STEPS:
        if d == 0:
            break
        a, b = fn(a), fn(b)
        after = opcodes(a, b)
        nd = sum(max(len(f), len(g)) for f, g in after)
        if nd < d:
            gone = collections.Counter(before) - collections.Counter(after)
            pure = [x for x in gone.elements() if PURE[name](*x)]
            if pure:
                found.append(name)
                patterns[name] = pure
        before, d = after, nd
    if d:
        found.append('wording (words differ)')
        patterns['wording (words differ)'] = opcodes(a, b, split=True)
    return found, d, patterns


def words(t):
    return step_punct(step_case(step_yo(step_brackets(step_quotes(step_dash(step_super(step_ws(t)))))))).split()


def wording_kind(f, g):
    """Wording fragments are summarized by shape, not text: RST text is never printed in the report."""
    if not f:
        return f'russyn has {min(len(g.split()), 5)}{"+" if len(g.split()) > 5 else ""} more words'
    if not g:
        return f'RST has {min(len(f.split()), 5)}{"+" if len(f.split()) > 5 else ""} more words'
    if len(f.split()) == len(g.split()) == 1:
        return 'one word spelled differently'
    return 'words replaced'


def fmt(k):
    if isinstance(k, str):
        return k
    f, g = k
    return f'{f!r}->{g!r}' if max(len(f), len(g)) <= 3 else f'({len(f)} chars)->({len(g)} chars)'


# ---------------------------------------------------------------- numbering

def chapter_map(verses):
    m = collections.defaultdict(dict)
    for (b, c, v), t in verses.items():
        m[(b, c)][v] = ' '.join(words(t))
    return m


def similar(a, b):
    return difflib.SequenceMatcher(None, a, b, autojunk=False).ratio()


def numbering_differences(rst, eb):
    """Verses whose text sits under another number on the other side, or is merged into a neighbour.

    Returns (moves, unmatched): moves are (chapter, description) pairs; unmatched are verses whose
    text matches nothing nearby on the other side (content found in one edition only).
    """
    R, E = chapter_map(rst), chapter_map(eb)
    moves, unmatched = [], []
    for bc in sorted(set(R) | set(E)):
        r, e = R.get(bc, {}), E.get(bc, {})
        rows = []
        for v in sorted(set(r) | set(e)):
            if v in r and v in e and similar(r[v], e[v]) >= 0.6:
                continue
            if v not in e:   # RST only: merged into a russyn neighbour?
                if v - 1 in e and similar(e[v - 1], r.get(v - 1, '') + ' ' + r[v]) >= 0.8:
                    rows.append(f'RST {v - 1}+{v} = russyn {v - 1}')
                else:
                    unmatched.append(('RST', bc + (v,)))
                continue
            cands = [(similar(e[v], r[w]), f'RST {w}') for w in r if abs(w - v) <= 3]
            cands += [(similar(e[v], r[w] + ' ' + r[w + 1]), f'RST {w}+{w + 1}')
                      for w in r if w + 1 in r and abs(w - v) <= 3]
            s, where = max(cands, default=(0.0, None))
            if s >= 0.8 and where != f'RST {v}':
                rows.append(f'russyn {v} = {where}')
            else:
                unmatched.append(('russyn', bc + (v,)))
        if rows:
            moves.append((bc, rows))
    return moves, unmatched


def rsc_sizes(path, rst, eb):
    """Chapters whose last verse number differs from the rsc scheme's maxVerses."""
    with open(path, encoding='utf-8') as f:
        max_verses = json.load(f)['maxVerses']
    print('chapters whose size differs from nida rsc maxVerses:')
    for side, verses in (('RST', rst), ('russyn', eb)):
        last = collections.Counter()
        for b, c, v in verses:
            last[(b, c)] = max(last[(b, c)], v)
        off = [f'{BOOK_NAMES[b]} {c} ({n} vs {max_verses[BOOK_USFM[b]][c - 1]})'
               for (b, c), n in sorted(last.items())
               if str(n) != str(max_verses[BOOK_USFM[b]][c - 1])]
        print(f'  {side} ({len(off)}): ' + '; '.join(off))


# ---------------------------------------------------------------- gate

GATE = [  # (label, book index, chapter, first verse, last verse or None for whole chapter)
    ('Иоанна 3:16-17', 43, 3, 16, 17),
    ('Притчи 9:1-6', 20, 9, 1, 6),
    ('Псалом 22', 19, 22, 1, None),
    ('Псалом 50:1-4', 19, 50, 1, 4),
    ('Екклесиаст 3:1-8', 21, 3, 1, 8),
    ('Числа 7:12-14', 4, 7, 12, 14),
    ('Римлянам 14:24-26', 45, 14, 24, 26),
]


def gate(rst, eb):
    print('\n## 4. Gate: test verses after the proposed cleaner (clean_rst vs clean_russyn)')
    total = bad = 0
    for label, b, c, v1, v2 in GATE:
        last = v2 or max(k[2] for k in rst if k[:2] == (b, c))
        rows = []
        for v in range(v1, last + 1):
            key = (b, c, v)
            total += 1
            if key not in rst or key not in eb:
                rows.append(f'{ref(key)} missing on {"RST" if key not in rst else "russyn"}')
                bad += 1
                continue
            a, e = clean_rst(rst[key]), clean_russyn(key, eb[key])
            if a != e:
                bad += 1
                classes, _, _ = classify(a, e)
                rows.append(f'{ref(key)}: {", ".join(classes)}')
        print(f'- {label}: {last - v1 + 1} verses, {len(rows)} differ' + ''.join(f'\n    {r}' for r in rows))
    print(f'gate: {total - bad}/{total} verses equal after cleaning')


# ---------------------------------------------------------------- main

def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('russyn_json')
    ap.add_argument('rst_sqlite')
    ap.add_argument('--show', help='print both sides for verses in this class (substring of the class name)')
    ap.add_argument('--refs', type=int, default=3, help='references printed per class')
    ap.add_argument('--rsc', help="nida versification rsc.json: compare each side's chapter sizes with it")
    ap.add_argument('--top', type=int, default=8, help='fragment pairs printed per class')
    args = ap.parse_args()

    eb = load_russyn(args.russyn_json)
    rst, dup, dup_chapters = load_rst(args.rst_sqlite)

    print('## 1. Verse counts')
    print(f'russyn: {len(eb)} verses; RST: {len(rst)} verse rows, {len(dup)} duplicate keys; '
          f'chapter numbers used twice in RST: {[(BOOK_NAMES[b], n) for b, n in dup_chapters]}')
    only_r, only_e = sorted(set(rst) - set(eb)), sorted(set(eb) - set(rst))
    print(f'only in RST ({len(only_r)}): ' + '; '.join(map(ref, only_r)))
    print(f'only in russyn ({len(only_e)}): ' + '; '.join(map(ref, only_e)))

    print('\n## 2. Numbering: chapters where a verse\'s text does not sit under the same number')
    moves, unmatched = numbering_differences(rst, eb)
    for (b, c), rows in moves:
        print(f'- {BOOK_NAMES[b]} {c}: ' + '; '.join(rows))
    print(f'verses whose text matches nothing within 3 verses on the other side, i.e. content in one '
          f'edition only ({len(unmatched)}): '
          + '; '.join(f'{side} {ref(k)}' for side, k in unmatched))

    if args.rsc:
        rsc_sizes(args.rsc, rst, eb)

    print('\n## 3. Text differences on shared verse numbers')
    shared = sorted(set(rst) & set(eb))
    per_class, resolved, examples = collections.Counter(), collections.Counter(), collections.defaultdict(list)
    patterns = collections.defaultdict(collections.Counter)
    wording = []
    for key in shared:
        a, e = rst[key], eb[key]
        if a == e:
            resolved['identical'] += 1
            continue
        classes, residual, pats = classify(a, e)
        resolved[classes[-1] if residual == 0 else 'wording (words differ)'] += 1
        for cl in classes:
            per_class[cl] += 1
            examples[cl].append(key)
        for cl, pairs in pats.items():
            for f, g in pairs:
                patterns[cl][wording_kind(f, g) if cl.startswith('wording') else (f, g)] += 1
        if residual:
            wording.append((residual, key))
    print(f'{len(shared)} shared verses; {resolved["identical"]} identical byte for byte')
    print('verses showing each class (a verse can show several):')
    for name, _ in STEPS + [('wording (words differ)', None)]:
        if per_class[name]:
            print(f'  {per_class[name]:6d}  {name:40s} e.g. ' + '; '.join(map(ref, examples[name][:args.refs])))
    print('verses equal once the steps up to and including this one are applied:')
    acc = resolved['identical']
    print(f'  {acc:6d}  (identical)')
    for name, _ in STEPS + [('wording (words differ)', None)]:
        acc += resolved[name]
        print(f'  {acc:6d}  + {name}')
    print('commonest fragment pairs per class (RST fragment -> russyn fragment; * = only shown with --show):')
    for name, _ in STEPS[1:] + [('wording (words differ)', None)]:
        if patterns[name]:
            print(f'  {name}: ' + ', '.join(f'{fmt(k)} x{n}' for k, n in patterns[name].most_common(args.top)))
    big = sorted(wording, reverse=True)[:10]
    print('largest wording differences (chars): ' + '; '.join(f'{ref(k)} ({d})' for d, k in big))

    print('\n## 3b. Same text, both cleaned (clean_rst vs clean_russyn), all shared verses')
    eq = sum(clean_rst(rst[k]) == clean_russyn(k, eb[k]) for k in shared)
    print(f'{eq}/{len(shared)} equal after the proposed cleaner alone')

    gate(rst, eb)

    if args.show:
        print(f'\n## show: {args.show}')
        keys = [k for cl, ks in examples.items() if args.show in cl for k in ks][:args.refs]
        for k in keys:
            print(ref(k), '\n  R:', rst[k], '\n  E:', eb[k])


if __name__ == '__main__':
    main()
