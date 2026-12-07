"""Check: map every KJ21 verse eng->org->rsc and see if it exists in PP's RST (and vice versa)."""
import json, re, sqlite3, sys, collections
USFM = "GEN EXO LEV NUM DEU JOS JDG RUT 1SA 2SA 1KI 2KI 1CH 2CH EZR NEH EST JOB PSA PRO ECC SNG ISA JER LAM EZK DAN HOS JOL AMO OBA JON MIC NAM HAB ZEP HAG ZEC MAL MAT MRK LUK JHN ACT ROM 1CO 2CO GAL EPH PHP COL 1TH 2TH 1TI 2TI TIT PHM HEB JAS 1PE 2PE 1JN 2JN 3JN JUD REV".split()
def expand(m):
    out = {}
    for k, v in m.items():
        rk = re.match(r'(\w+) (\d+):(\d+)(?:-(\d+))?$', k); rv = re.match(r'(\w+) (\d+):(\d+)(?:-(\d+))?$', v)
        if not rk or not rv: continue
        kb, kc, ks, ke = rk[1], int(rk[2]), int(rk[3]), int(rk[4] or rk[3])
        vb, vc, vs = rv[1], int(rv[2]), int(rv[3])
        for i in range(ke - ks + 1):
            out[(kb, kc, ks + i)] = (vb, vc, vs + i)
    return out
def verses(db):
    con = sqlite3.connect(f'file:{db}?mode=ro', uri=True)
    return {(USFM[b-1], c, v) for b, c, v in con.execute(
        "select b.ZBOOK_INDEX,c.ZCHAPTER_NUMBER,v.ZVERSE_NUMBER from ZVERSE v join ZCHAPTER c on v.ZTOCHAPTER=c.Z_PK join ZBOOK b on c.ZTOBOOK=b.Z_PK where c.ZCHAPTER_NUMBER>0")}
eng = expand(json.load(open(sys.argv[3]))['mappedVerses'])
rsc = expand(json.load(open(sys.argv[4]))['mappedVerses'])
rsc_inv = {v: k for k, v in rsc.items()}
K, R = verses(sys.argv[1]), verses(sys.argv[2])
miss_naive = [x for x in K if x not in R]
def to_rst(x):
    org = eng.get(x, x)
    return rsc_inv.get(org, org)
mapped = {x: to_rst(x) for x in K}
miss = [x for x, y in mapped.items() if y not in R]
dup = [y for y, n in collections.Counter(mapped.values()).items() if n > 1]
print('KJ21 verses', len(K), 'RST verses', len(R))
print('naive same-number lookups missing in RST:', len(miss_naive))
print('after eng->org->rsc mapping missing in RST:', len(miss), sorted(miss)[:15])
print('collisions after mapping:', len(dup))
changed = sum(1 for x, y in mapped.items() if x != y)
print('KJ21 verses whose RST number differs:', changed, '(%.1f%%)' % (100*changed/len(K)))
byb = collections.Counter(x[0] for x, y in mapped.items() if x != y); print(byb.most_common(12))
