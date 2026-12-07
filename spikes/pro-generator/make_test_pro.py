"""Feasibility prototype: build a ProPresenter .pro (rv.data.Presentation) from theme slides.

stdlib only. Produces protobuf *text format*; encode with
  protoc -I proto_autogen -I work --encode rv.data.Presentation work/all.proto < out.txt > out.pro

Strategy (mirrors what ProPresenter's own Bible panel does, verified on Test.pro):
  * copy the theme slide's base_slide verbatim (elements, size, fonts, frames, shadows...)
  * give every element and the slide a fresh UUID
  * drop text.attributes.custom_attributes (PP drops them too)
  * replace text.rtf_data of the verse/reference boxes
  * one cue per slide, one ACTION_TYPE_PRESENTATION_SLIDE action per cue, action label = reference
  * one cue_group per Bible reference: name = reference, color = RGBA floats
"""
import copy, json, sys, uuid, os, re
sys.path.insert(0, os.path.dirname(__file__))
from txtfmt import parse, dump, QStr, g

def U():
    return {'string': [QStr(str(uuid.uuid4()).upper())]}

def rtf_escape(text):
    """Encode plain text the way Cocoa's RTF writer does: \\uc0\\uNNNN for non-ASCII."""
    out = []
    uc0 = False
    for ch in text:
        o = ord(ch)
        if ch == '\n':
            out.append('\\\n')
        elif ch in '\\{}':
            out.append('\\' + ch)
        elif o < 128:
            out.append(ch)
        else:
            if not uc0:
                out.append('\\uc0'); uc0 = True
            if o > 0xFFFF:  # astral -> surrogate pair, signed 16-bit
                o -= 0x10000
                for s in (0xD800 + (o >> 10), 0xDC00 + (o & 0x3FF)):
                    out.append('\\u%d ' % (s - 65536))
            else:
                out.append('\\u%d ' % (o if o < 32768 else o - 65536))
    return ''.join(out)

def verse_rtf_body(verses):
    """verses: list of (number, text). Superscript verse numbers like PP's Bible panel."""
    parts = []
    for n, t in verses:
        parts.append('\\super %d\\nosupersub %s' % (n, rtf_escape(t)))
    return ' '.join(parts)

BODY_RE = re.compile(r'^(.*\\f0\\fs\d+ \\cf\d+ )(.*)\}\s*$', re.S)

def replace_rtf(template_rtf, body_rtf):
    m = BODY_RE.match(template_rtf)
    if not m:
        raise ValueError('unexpected theme RTF layout:\n' + template_rtf)
    return QStr(m.group(1) + body_rtf + '}')

def strip_custom_attributes(el):
    attrs = g(el, 'text', 'attributes')
    if attrs and 'custom_attributes' in attrs:
        del attrs['custom_attributes']

def build_slide(theme_slide, fills):
    """fills: {element_name: rtf_body}"""
    bs = copy.deepcopy(g(theme_slide, 'base_slide'))
    bs['uuid'] = [U()]
    seen = set()
    for e in bs['elements']:
        el = g(e, 'element')
        el['uuid'] = [U()]
        strip_custom_attributes(el)
        name = g(el, 'name')
        if name in fills:
            t = g(el, 'text')
            t['rtf_data'] = [replace_rtf(g(t, 'rtf_data'), fills[name])]
            seen.add(name)
    missing = set(fills) - seen
    if missing:
        raise ValueError('theme slide lacks text boxes: %s' % missing)
    return bs

def build_cue(base_slide, label):
    return {
        'uuid': [U()],
        'completion_action_type': ['COMPLETION_ACTION_TYPE_LAST'],
        'hot_key': [{}],
        'actions': [{
            'uuid': [U()],
            'label': [{'text': [QStr(label)]}],
            'isEnabled': ['true'],
            'type': ['ACTION_TYPE_PRESENTATION_SLIDE'],
            'slide': [{'presentation': [{
                'base_slide': [base_slide],
                'chord_chart': [{'platform': ['PLATFORM_MACOS']}],
            }]}],
        }],
        'isEnabled': ['true'],
    }

def color(r, gg, b, a=1.0):
    return {'red': [repr(r)], 'green': [repr(gg)], 'blue': [repr(b)], 'alpha': [repr(a)]}

def main(theme_txt, spec_json, out_txt):
    theme = parse(open(theme_txt).read())
    slides_by_name = {g(s, 'name'): s for s in theme['slides']}
    spec = json.load(open(spec_json))
    pres = {
        'application_info': [{
            'platform': ['PLATFORM_MACOS'],
            'platform_version': [{'major_version': ['27'], 'minor_version': ['2'], 'patch_version': ['1']}],
            'application': ['APPLICATION_PROPRESENTER'],
            'application_version': [{'major_version': ['21'], 'minor_version': ['2'], 'build': [QStr('352452646')]}],
        }],
        'uuid': [U()],
        'name': [QStr(spec['name'])],
        'background': [{'color': [{'alpha': ['1']}]}],
        'chord_chart': [{'platform': ['PLATFORM_MACOS']}],
        'cue_groups': [],
        'cues': [],
        'ccli': [{}],
        'timeline': [{'duration': ['300']}],
    }
    for grp in spec['groups']:
        theme_slide = slides_by_name[grp['theme_slide']]
        cue_ids = []
        for sl in grp['slides']:
            fills = {box: (verse_rtf_body(val) if isinstance(val, list) else rtf_escape(val))
                     for box, val in sl['boxes'].items()}
            cue = build_cue(build_slide(theme_slide, fills), sl['label'])
            pres['cues'].append(cue)
            cue_ids.append({'string': cue['uuid'][0]['string']})
        group = {'uuid': [U()], 'name': [QStr(grp['name'])]}
        if grp.get('color'):
            group['color'] = [color(*grp['color'])]
        group['hotKey'] = [{}]
        pres['cue_groups'].append({'group': [group], 'cue_identifiers': cue_ids})
    open(out_txt, 'w').write(dump(pres) + '\n')

if __name__ == '__main__':
    main(*sys.argv[1:4])
