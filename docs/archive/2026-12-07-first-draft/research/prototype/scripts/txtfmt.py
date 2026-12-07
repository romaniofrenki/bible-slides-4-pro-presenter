"""Minimal parser for protoc --decode text output -> nested dicts (lists for repeated). stdlib only."""
import re, sys
def _unescape(s):
    out=bytearray(); i=0
    while i<len(s):
        c=s[i]
        if c=='\\':
            n=s[i+1]
            if n in '01234567':
                out.append(int(s[i+1:i+4],8)); i+=4; continue
            m={'n':10,'t':9,'r':13,'"':34,"'":39,'\\':92}
            out.append(m.get(n,ord(n))); i+=2; continue
        out+=c.encode('utf-8'); i+=1
    return out.decode('utf-8','replace')
class QStr(str):
    """marks a quoted (string/bytes) value"""
def _quote(s):
    out=[]
    for b in s.encode('utf-8'):
        c=chr(b)
        if c=='\\': out.append('\\\\')
        elif c=='"': out.append('\\"')
        elif c=='\n': out.append('\\n')
        elif 32<=b<127: out.append(c)
        else: out.append('\\%03o'%b)
    return '"'+''.join(out)+'"'
def dump(d, indent=0):
    lines=[]; pad='  '*indent
    for k,vs in d.items():
        for v in vs:
            if isinstance(v,dict):
                lines.append(f'{pad}{k} {{'); lines.append(dump(v,indent+1)); lines.append(f'{pad}}}')
            elif isinstance(v,QStr): lines.append(f'{pad}{k}: {_quote(v)}')
            else: lines.append(f'{pad}{k}: {v}')
    return '\n'.join(l for l in lines if l!='')
LINE=re.compile(r'^\s*([A-Za-z0-9_]+)(?::\s*(.*?)|\s*\{)\s*$')
def parse(text):
    root={}; stack=[root]
    for line in text.splitlines():
        if not line.strip(): continue
        if line.strip()=='}': stack.pop(); continue
        m=LINE.match(line)
        if not m: raise ValueError(line)
        k,v=m.group(1),m.group(2)
        cur=stack[-1]
        if v is None:
            node={}; cur.setdefault(k,[]).append(node); stack.append(node)
        else:
            if v.startswith('"'): v=QStr(_unescape(v[1:-1]))
            cur.setdefault(k,[]).append(v)
    return root
def g(d,*path,default=None):
    for p in path:
        if isinstance(d,dict) and p in d: d=d[p][0]
        else: return default
    return d
RTF_U=re.compile(r'\\u(-?\d+) ?')
def rtf_to_plain(rtf):
    # very rough: drop header groups, convert \uNNNN, \\\n -> newline, \super N\nosupersub keep number
    s=rtf
    s=re.sub(r'\{\\fonttbl.*?\}\s*\n','',s,flags=re.S)
    s=re.sub(r'\{\\colortbl.*?\}\s*\n','',s,flags=re.S)
    s=re.sub(r'\{\\\*\\expandedcolortbl.*?\}\s*\n','',s,flags=re.S)
    s=s.replace('\\\n','\n')
    s=RTF_U.sub(lambda m: chr(int(m.group(1))%65536),s)
    s=re.sub(r"\\'([0-9a-f]{2})",lambda m: bytes([int(m.group(1),16)]).decode('cp1252'),s)
    s=re.sub(r'\\[a-zA-Z]+-?\d* ?','',s)
    s=s.replace('{','').replace('}','')
    return s.strip()
