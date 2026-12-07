import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from txtfmt import parse, g, rtf_to_plain
def color(c):
    if not c: return None
    return tuple(round(float(c.get(k,['0'])[0]),3) for k in ('red','green','blue','alpha'))
def elem_summary(e, show_text=True):
    el=g(e,'element')
    b=g(el,'bounds')
    o=g(b,'origin') or {}; sz=g(b,'size') or {}
    t=g(el,'text') or {}
    f=g(t,'attributes','font') or {}
    rtf=g(t,'rtf_data') or ''
    return dict(name=g(el,'name'), x=g(o,'x','0') if False else (o.get('x',['0'])[0]), y=o.get('y',['0'])[0],
                w=sz.get('width',['0'])[0], h=sz.get('height',['0'])[0],
                font=g(f,'name'), size=g(f,'size'), scale=g(t,'scale_behavior','NONE') or 'NONE',
                valign=g(t,'vertical_alignment') or 'TOP', align=g(t,'attributes','paragraph_style','alignment') or 'LEFT',
                margins=g(t,'margins'), text=(rtf_to_plain(rtf)[:160] if show_text else None))
def main(path, kind):
    d=parse(open(path).read())
    if kind=='pres':
        ai=g(d,'application_info'); print('app', g(ai,'application_version'), 'name', g(d,'name'))
        cues={g(c,'uuid','string'):c for c in d.get('cues',[])}
        for cg in d.get('cue_groups',[]):
            grp=g(cg,'group')
            print(f"GROUP {g(grp,'name')!r} color={color(g(grp,'color'))} appGroup={g(grp,'application_group_identifier','string')}")
            for cu in cg.get('cue_identifiers',[]):
                c=cues.get(g(cu,'string'))
                if not c: print('   missing cue'); continue
                for a in c.get('actions',[]):
                    print(f"   action {g(a,'type')} label={g(a,'label','text')!r}")
                    bs=g(a,'slide','presentation','base_slide')
                    if bs:
                        for e in bs.get('elements',[]): print('      ', elem_summary(e))
    else:
        print('app', g(d,'application_info','application_version'))
        for s in d.get('slides',[]):
            print(f"SLIDE {g(s,'name')!r} uuid={g(s,'base_slide','uuid','string')} size={g(s,'base_slide','size')}")
            for e in g(s,'base_slide').get('elements',[]): print('      ', elem_summary(e))
main(sys.argv[1], sys.argv[2])
