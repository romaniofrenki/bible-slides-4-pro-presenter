"""PoC: parse simple refs and read verse text from an extracted legacy .rvbible SQLite (read-only copy)."""
import re, sqlite3, sys, unicodedata
ALIASES = {  # tiny demo table: alias(lowercased, no dots) -> book index (1..66)
    'ин': 43, 'иоанн': 43, 'от иоанна': 43, 'john': 43, 'jn': 43,
    'пс': 19, 'псалом': 19, 'псалтирь': 19, 'ps': 19, 'psalm': 19, 'psalms': 19,
    'притч': 20, 'притчи': 20, 'prov': 20, '1 кор': 46, '1кор': 46, '1 cor': 46,
    'рим': 45, 'rom': 45, 'romans': 45,
}
REF = re.compile(r'^\s*(?P<book>(?:[1-4]\s*)?[^\d:]+?)\.?\s*(?P<c1>\d+)(?::(?P<v1>\d+))?'
                 r'(?:\s*[-‐-―]\s*(?:(?P<c2>\d+):)?(?P<v2>\d+))?\s*$')
def clean_rst(t):
    t = t.replace('^^', '')            # superscription markers
    t = t.replace('--', '—')      # em dash
    t = re.sub(r"`([^`']*)'", '«\\1»', t)  # `quote' -> «quote»
    return t.strip()
def parse(s):
    s = unicodedata.normalize('NFC', s)
    out = []
    for part in re.split(r';', s):
        m = REF.match(part)
        if not m: out.append(('UNPARSED', part)); continue
        key = re.sub(r'\s+', ' ', m['book'].strip().lower().rstrip('.'))
        b = ALIASES.get(key) or ALIASES.get(key.replace(' ', ''))
        c1 = int(m['c1']); v1 = int(m['v1'] or 1)
        c2 = int(m['c2'] or c1); v2 = int(m['v2'] or (v1 if m['v1'] else 999))
        out.append((b, c1, v1, c2, v2))
    return out
def fetch(db, b, c1, v1, c2, v2):
    con = sqlite3.connect(f'file:{db}?mode=ro', uri=True)
    q = '''select b.ZBOOK_NAME, c.ZCHAPTER_NUMBER, v.ZVERSE_NUMBER, v.ZVERSE_CONTENT from ZVERSE v
           join ZCHAPTER c on v.ZTOCHAPTER=c.Z_PK join ZBOOK b on c.ZTOBOOK=b.Z_PK
           where b.ZBOOK_INDEX=? and (c.ZCHAPTER_NUMBER*1000+v.ZVERSE_NUMBER) between ? and ?
           order by c.ZCHAPTER_NUMBER, v.ZVERSE_NUMBER'''
    return con.execute(q, (b, c1*1000+v1, c2*1000+v2)).fetchall()
if __name__ == '__main__':
    db = sys.argv[1]
    for ref in parse(sys.argv[2]):
        print('REF', ref)
        if ref[0] in (None, 'UNPARSED'): continue
        for bk, c, v, t in fetch(db, *ref):
            print(f'  {bk} {c}:{v}  {clean_rst(t)}')
