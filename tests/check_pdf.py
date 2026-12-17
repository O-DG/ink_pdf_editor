"""Independent strict reader: follows startxref/Prev exactly, without any repair.

usage: check_pdf.py file.pdf...   (fontTools is used to verify embedded subsets if present)"""
import re,zlib,sys,base64,io
def load(path):
    d=open(path,'rb').read(); pos=int(re.findall(rb'startxref\s+(\d+)\s+%%EOF\s*$',d)[-1]); X={};tr=None;secs=0
    while pos is not None:
        secs+=1
        if d[pos:pos+4]==b'xref':
            p=pos+4
            while True:
                m=re.compile(rb'\s*(\d+) (\d+)\s*\n').match(d,p)
                if not m: break
                p=m.end()
                for i in range(int(m[2])):
                    e=d[p:p+20]; assert re.fullmatch(rb'\d{10} \d{5} [nf][ \r][\r\n]',e),e
                    if e[17:18]==b'n': X.setdefault(int(m[1])+i,(1,int(e[:10]),int(e[11:16])))
                    else: X.setdefault(int(m[1])+i,(0,0,0))
                    p+=20
            t=d[d.index(b'trailer',p):d.index(b'startxref',p)]
        else:
            m=re.compile(rb'(\d+) 0 obj').match(d,pos);assert m,('bad startxref',pos,d[pos:pos+20])
            t=d[pos:d.index(b'stream',pos)];dat=stream(d,pos,X)
            w=[int(x) for x in re.search(rb'/W\s*\[([^\]]*)',t)[1].split()];sz=int(re.search(rb'/Size (\d+)',t)[1])
            ix=re.search(rb'/Index\s*\[([^\]]*)',t);ix=[int(x) for x in ix[1].split()] if ix else [0,sz];q=0
            for a,n in zip(ix[::2],ix[1::2]):
                for i in range(n):
                    v=[];
                    for k in w: v.append(int.from_bytes(dat[q:q+k],'big'));q+=k
                    X.setdefault(a+i,tuple(v))
            assert q==len(dat)
        tr=tr or t; pr=re.search(rb'/Prev (\d+)',t);pos=int(pr[1]) if pr else None
    for n,(ty,o,g) in X.items():
        if ty==1: assert re.compile(rb'%d %d obj'%(n,g)).match(d,o),(n,o,d[o:o+20])
        assert n<int(re.search(rb'/Size (\d+)',tr)[1]),('size',n)
    return d,X,tr,secs
def stream(d,o,X):
    s=d.index(b'stream',o);h=d[o:s];L=re.search(rb'/Length\s+(\d+)( 0 R)?',h);n=int(L[1])
    if L[2]: n=int(re.compile(rb'\d+ 0 obj\s*(\d+)').match(d,X[n][1])[1])
    b=s+6; b+= 2 if d[b:b+2]==b'\r\n' else 1; r=d[b:b+n]; assert d[b+n:].lstrip()[:9]==b'endstream',('len',o)
    if b'ASCII85' in h: r=base64.a85decode(r.rstrip()[:-2])
    if b'FlateDecode' in h: r=zlib.decompress(r)
    return r
def fonts(path):
    try: from fontTools.ttLib import TTFont
    except ImportError: return
    d,X,tr,s=load(path); 
    for n,(ty,o,g) in X.items():
        if ty==1 and b'/FontFile2' in d[o:o+500] and b'INKAAA' in d[o:o+500]:
            f=int(re.search(rb'/FontFile2 (\d+)',d[o:o+500])[1]);t=stream(d,X[f][1],X);F=TTFont(io.BytesIO(t),checkChecksums=2)
            for gn in F.getGlyphOrder(): F['glyf'][gn].getCoordinates(F['glyf'])
            print('  subset font ok: %d bytes, %d glyphs, tables %s'%(len(t),len(F.getGlyphOrder()),F.keys()))
if __name__=='__main__':
    for p in sys.argv[1:]:
        d,X,tr,s=load(p);print(p,len(d),'bytes',len(X),'objs',s,'xref sections OK');fonts(p)
