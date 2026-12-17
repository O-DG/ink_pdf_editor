"""Writes small test PDFs: classic xref (a.pdf) and object/xref streams (ax.pdf)."""
import os, zlib, base64
def build(objs,path,root=1,xs=False):
    out=bytearray(b'%PDF-1.5\n%\xe2\xe3\xcf\xd3\n'); n=max(objs)+1
    if not xs:
        off={}
        for k in sorted(objs): off[k]=len(out); out+=b'%d 0 obj\n'%k+objs[k]+b'\nendobj\n'
        x=len(out); out+=b'xref\n0 %d\n0000000000 65535 f \n'%n
        for k in range(1,n): out+=(b'%010d 00000 n \n'%off[k] if k in off else b'0000000000 00000 f \n')
        out+=b'trailer\n<</Size %d/Root %d 0 R>>\nstartxref\n%d\n%%%%EOF\n'%(n,root,x)
    else:
        comp=[k for k in sorted(objs) if b'stream' not in objs[k]]; ent={0:(0,0,65535)}
        for k in sorted(objs):
            if k not in comp: ent[k]=(1,len(out),0); out+=b'%d 0 obj\n'%k+objs[k]+b'\nendobj\n'
        hdr=b'';body=b''
        for i,k in enumerate(comp): hdr+=b'%d %d '%(k,len(body)); body+=objs[k]+b' '; ent[k]=(2,n,i)
        z=zlib.compress(hdr+body); ent[n]=(1,len(out),0)
        out+=b'%d 0 obj\n<</Type/ObjStm/N %d/First %d/Filter/FlateDecode/Length %d>>stream\r\n'%(n,len(comp),len(hdr),len(z))+z+b'\nendstream\nendobj\n'
        x=len(out); ent[n+1]=(1,x,0)
        d=b''.join(bytes([ent.get(i,(0,0,0))[0]])+ent.get(i,(0,0,0))[1].to_bytes(4,'big')+ent.get(i,(0,0,0))[2].to_bytes(2,'big') for i in range(n+2)); z=zlib.compress(d)
        out+=b'%d 0 obj\n<</Type/XRef/Size %d/W[1 4 2]/Root %d 0 R/Filter/FlateDecode/Length %d>>stream\n'%(n+1,n+2,root,len(z))+z+b'\nendstream\nendobj\nstartxref\n%d\n%%%%EOF\n'%x
    open(path,'wb').write(out)
def st(d,data,f='fl'):
    if f=='fl': z=zlib.compress(data); d+=b'/Filter/FlateDecode'
    elif f=='85': z=base64.a85encode(zlib.compress(data),adobe=False)+b'~>'; d+=b'/Filter[/ASCII85Decode/FlateDecode]'
    else: z=data
    return b'<<'+d+b'/Length %d>>\nstream\n'%len(z)+z+b'\nendstream'
c1=b"""BT /F1 24 Tf 72 720 Td (Hello PDF World) Tj 0 -40 Td /F2 14 Tf 0.8 0 0 rg
[(Kerned )-20(te)30(xt l)10(ine)] TJ 18 TL (next line via quote) ' 2 1 (spaced \\(dq\\) line) " 0 Tw 0 Tc 0 g T* (tail stays here) Tj ET
q 1 0 0 1 72 500 cm /X1 Do Q 0 0 1 RG 72 480 200 0 re S"""
c2=b"BT /F1 18 Tf 0 1 -1 0 200 100 Tm (Rotated page text) Tj ET"
o={1:b'<</Type/Catalog/Pages 2 0 R>>',2:b'<</Type/Pages/Kids[3 0 R 4 0 R 9 0 R]/Count 3/Resources 5 0 R/MediaBox[0 0 612 792]>>',
3:b'<</Type/Page/Parent 2 0 R/Contents 6 0 R>>',4:b'<</Type/Page/Parent 2 0 R/Rotate 90/Contents[7 0 R]>>',
5:b'<</Font<</F1 10 0 R/F2 11 0 R>>/XObject<</X1 8 0 R>>>>',6:st(b'',c1),7:st(b'',c2,'85'),
8:st(b'/Type/XObject/Subtype/Form/BBox[0 0 400 60]/Resources 5 0 R',b'BT /F2 16 Tf 10 20 Td (Inside a form object) Tj ET',''),
9:b'<</Type/Page/Parent 2 0 R/MediaBox[0 0 400 300]>>',10:b'<</Type/Font/Subtype/Type1/BaseFont/Helvetica/Encoding/WinAnsiEncoding>>',11:b'<</Type/Font/Subtype/Type1/BaseFont/Times-Bold>>'}

def make(folder):
    build(o, os.path.join(folder, 'a.pdf'))
    build(o, os.path.join(folder, 'ax.pdf'), xs=True)
