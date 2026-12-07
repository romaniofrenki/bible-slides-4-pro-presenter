# Usage: protoc -I spikes/proto -I spikes/pro-generator --decode rv.data.Presentation all.proto < X.pro > X.txt; python3 spikes/fit/oracle_extract.py X.txt > slides.json
"""Dump every text box of a decoded presentation as a flat list in boxes.json's schema
(group, label, name, w, h, rtf) plus cue (slide index in its group), in group and slide order."""
import json, os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'pro-generator'))
from txtfmt import parse, g

d = parse(open(sys.argv[1]).read())
cues = {g(c, 'uuid', 'string'): c for c in d.get('cues', [])}
out = []
for cg in d.get('cue_groups', []):
    gname = g(cg, 'group', 'name')
    for i, ci in enumerate(cg.get('cue_identifiers', [])):
        c = cues[g(ci, 'string')]
        a = c['actions'][0]
        for e in g(a, 'slide', 'presentation', 'base_slide').get('elements', []):
            el = g(e, 'element')
            rtf = g(el, 'text', 'rtf_data')
            if not rtf:
                continue
            sz = g(el, 'bounds', 'size')
            out.append(dict(group=gname, cue=i, label=g(a, 'label', 'text'), name=g(el, 'name'),
                            w=float(sz['width'][0]), h=float(sz['height'][0]), rtf=rtf))
json.dump(out, sys.stdout, ensure_ascii=False, indent=0)
