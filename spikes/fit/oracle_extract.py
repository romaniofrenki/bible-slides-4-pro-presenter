# Usage: protoc -I spikes/proto -I spikes/pro-generator --decode rv.data.Presentation all.proto < X.pro > X.txt; python3 spikes/fit/oracle_extract.py X.txt > slides.json
"""Dump every text box of a decoded presentation as a flat list in boxes.json's schema
(group, label, name, w, h, rtf) plus gi (group index), cue (slide index in its group), x, y,
pt (the element's font size from its text attributes) and margins, in group and slide order."""
import json, os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'pro-generator'))
from txtfmt import parse, g

d = parse(open(sys.argv[1]).read())
cues = {g(c, 'uuid', 'string'): c for c in d.get('cues', [])}
out = []
for gi, cg in enumerate(d.get('cue_groups', [])):
    gname = g(cg, 'group', 'name')
    for i, ci in enumerate(cg.get('cue_identifiers', [])):
        c = cues[g(ci, 'string')]
        a = c['actions'][0]
        for e in g(a, 'slide', 'presentation', 'base_slide').get('elements', []):
            el = g(e, 'element')
            rtf = g(el, 'text', 'rtf_data')
            if not rtf:
                continue
            sz, org = g(el, 'bounds', 'size'), g(el, 'bounds', 'origin') or {}
            num = lambda d, k: float(d[k][0]) if d and k in d else 0.0
            mg = g(el, 'text', 'margins') or {}
            out.append(dict(group=gname, gi=gi, cue=i, label=g(a, 'label', 'text'), name=g(el, 'name'),
                            x=num(org, 'x'), y=num(org, 'y'), w=num(sz, 'width'), h=num(sz, 'height'),
                            pt=float(g(el, 'text', 'attributes', 'font', 'size', default=0)),
                            margins={k: num(mg, k) for k in ('left', 'right', 'top', 'bottom')}, rtf=rtf))
json.dump(out, sys.stdout, ensure_ascii=False, indent=0)
