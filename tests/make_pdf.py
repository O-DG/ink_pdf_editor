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
def lzw(d,early=1):
    out=bytearray();acc=n=0
    def put(c,w):
        nonlocal acc,n
        acc=acc<<w|c;n+=w
        while n>=8: n-=8;out.append(acc>>n&255);acc&=(1<<n)-1
    tab={bytes([i]):i for i in range(256)};nx=258;w=9;put(256,9);cur=b''
    for b in d:
        s=cur+bytes([b])
        if s in tab: cur=s;continue
        put(tab[cur],w);tab[s]=nx;nx+=1;cur=bytes([b]);w=9+sum(nx-1+early>=x for x in(512,1024,2048))   # the reader is one code behind
        if nx==4095: put(tab[cur],w);put(256,w);tab={bytes([i]):i for i in range(256)};nx=258;w=9;cur=b''
    if cur: put(tab[cur],w);nx+=1;w=9+sum(nx-1+early>=x for x in(512,1024,2048))
    put(257,w)
    if n: put(0,8-n)
    return bytes(out)
def png(d,row,bpp):
    o=bytearray();up=bytes(row)
    for k,i in enumerate(range(0,len(d),row)):
        x=d[i:i+row];t=k%5;o.append(t)
        for j,v in enumerate(x):
            a=x[j-bpp] if j>=bpp else 0;b=up[j];c=up[j-bpp] if j>=bpp else 0;p=a+b-c
            pa,pb,pc=abs(p-a),abs(p-b),abs(p-c);o.append((v-(0,a,b,(a+b)//2,a if pa<=pb and pa<=pc else b if pb<=pc else c)[t])&255)
        up=x
    return bytes(o)
def st(d,data,f='fl'):
    if f=='fl': z=zlib.compress(data); d+=b'/Filter/FlateDecode'
    elif f=='lz': data+=b' '*(-len(data)%16); z=lzw(png(data,16,1)); d+=b'/Filter[/LZWDecode]/DecodeParms[<</Predictor 15/Columns 16>>]'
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

# nested page tree: inherited attributes, a link between pages, /P back references,
# an indirect stream length and nodes that must not be copied by a merge
tree={1:b'<</Type/Catalog/Pages 2 0 R/Outlines 20 0 R>>',
2:b'<</Type/Pages/Count 4/Kids[3 0 R 4 0 R 5 0 R]/MediaBox[0 0 500 700]/Resources 12 0 R>>',
3:b'<</Type/Pages/Parent 2 0 R/Count 2/Kids[6 0 R 7 0 R]/Rotate 90>>',4:b'<</Type/Page/Parent 2 0 R/Contents 10 0 R/Annots[13 0 R]>>',
5:b'<</Type/Pages/Parent 2 0 R/Count 1/Kids[8 0 R]/MediaBox[0 0 300 300]/CropBox[0 0 300 200]>>',
6:b'<</Type/Page/Parent 3 0 R/Contents 9 0 R>>',7:b'<</Type/Page/Parent 3 0 R/Rotate 0/Contents 9 0 R>>',8:b'<</Type/Page/Parent 5 0 R/Contents 10 0 R>>',
9:b'<</Length 11 0 R>>\nstream\nBT /F1 30 Tf 50 100 Td (Tree A) Tj ET\nendstream',10:st(b'',b'BT /F1 30 Tf 50 100 Td (Tree \\(5 0 R\\) B) Tj ET'),11:b'37',
12:b'<</Font<</F1<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>>>>>',
13:b'<</Type/Annot/Subtype/Link/Rect[50 90 250 140]/Border[0 0 2]/P 4 0 R/Dest[8 0 R/Fit]/Missing 99 0 R>>',20:b'<</Type/Outlines>>'}

def many(n):
    d={1:b'<</Type/Catalog/Pages 2 0 R>>',3:b'<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>'}
    for i in range(n):
        d[4+2*i]=b'<</Type/Page/Parent 2 0 R/Contents %d 0 R>>'%(5+2*i)
        d[5+2*i]=st(b'',b'BT /F1 60 Tf 60 400 Td (Page %d) Tj ET'%(i+1))
    d[2]=b'<</Type/Pages/Count %d/MediaBox[0 0 400 600]/Resources<</Font<</F1 3 0 R>>>>/Kids[%s]>>'%(n,b' '.join(b'%d 0 R'%(4+2*i) for i in range(n)))
    return d

def pii():                # private data on page 1, nothing on page 2
    cm=b"/CIDInit /ProcSet findresource begin 12 dict begin begincmap /CMapName /Adobe-Identity-UCS def /CMapType 2 def 1 begincodespacerange <0000> <FFFF> endcodespacerange 7 beginbfchar <0001> <D64D> <0002> <AE38> <0003> <B3D9> <0004> <C131> <0005> <BA85> <0006> <003A> <0007> <0020> endbfchar endcmap CMapName currentdict /CMap defineresource pop end end"
    c1=(b"BT /F1 14 Tf 72 700 Td (Name: Hong 901231-1234567 end) Tj 0 -30 Td (Tel: 010-1234-5678 or 02-123-4567) Tj 0 -30 Td (Mail: hong.gildong@example.co.kr please) Tj 0 -30 Td (Not: 123456-0000000 nor 2024-05-06) Tj "
        b"0 -30 Td /F2 14 Tf <0004000500060007000100020003> Tj 0 -30 Td <000100020003> Tj ET")
    c2=b"BT /F1 14 Tf 72 700 Td (Page two is plain: 12345) Tj ET"
    return {1:b'<</Type/Catalog/Pages 2 0 R>>',2:b'<</Type/Pages/Kids[3 0 R 4 0 R]/Count 2/MediaBox[0 0 612 792]/Resources<</Font<</F1 7 0 R/F2 8 0 R>>>>>>',
    3:b'<</Type/Page/Parent 2 0 R/Contents 5 0 R>>',4:b'<</Type/Page/Parent 2 0 R/Contents 6 0 R>>',5:st(b'',c1,''),6:st(b'',c2,''),
    7:b'<</Type/Font/Subtype/Type1/BaseFont/Helvetica/Encoding/WinAnsiEncoding>>',
    8:b'<</Type/Font/Subtype/Type0/BaseFont/MalgunGothic/Encoding/Identity-H/DescendantFonts[9 0 R]/ToUnicode 10 0 R>>',
    9:b'<</Type/Font/Subtype/CIDFontType2/BaseFont/MalgunGothic/CIDSystemInfo<</Registry(Adobe)/Ordering(Identity)/Supplement 0>>/DW 1000>>',10:st(b'',cm,'')}

def img():                # one picture, drawn 100 x 100 points at (100, 500)
    c=b"q 100 0 0 100 100 500 cm /Im1 Do Q BT /F1 14 Tf 72 700 Td (above the picture) Tj ET"
    return {1:b'<</Type/Catalog/Pages 2 0 R>>',2:b'<</Type/Pages/Kids[3 0 R]/Count 1/MediaBox[0 0 612 792]/Resources<</Font<</F1 5 0 R>>/XObject<</Im1 6 0 R>>>>>>',
    3:b'<</Type/Page/Parent 2 0 R/Contents 4 0 R>>',4:st(b'',c,''),5:b'<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>',
    6:st(b'/Type/XObject/Subtype/Image/Width 2/Height 2/ColorSpace/DeviceRGB/BitsPerComponent 8',bytes([255,0,0,0,255,0,0,0,255,255,255,0]),'')}

def table():              # page 1: a table with joined cells and a filled heading, one with rules across only; page 2: a chart and a frame, no table
    T=lambda x,y,s,z=11:b'BT /F1 %d Tf %d %d Td (%s) Tj ET\n'%(z,x,y,s);L=lambda *a:b'%d %d m %d %d l S\n'%a
    c=T(72,740,b'Before the table')+b'0.1 0.3 0.5 rg 72 680 400 40 re f 0 g .5 w\n'
    for y in(720,680,640,615,590): c+=L(72,y,472,y)
    c+=L(172,700,372,700)
    for x in(72,172,372,472): c+=L(x,590,x,720)
    c+=L(272,590,272,700)+b'1 g '+T(100,695,b'Kind')+T(255,706,b'Year')+T(205,686,b'First')+T(300,686,b'Second')+T(400,695,b'Note')+b'0 g '
    c+=T(78,655,b'Sales')+T(230,655,b'1,200')+T(330,655,b'1,350')+T(378,663,b'two lines of')+T(378,648,b'words here')
    c+=T(78,624,b'Costs')+T(240,624,b'800')+T(333,624,b'-90.5')+T(78,598,b'Total')+T(240,598,b'400')+T(330,598,b'1,440')
    c+=T(72,560,b'Between the tables')
    for y in(540,520,460): c+=L(72,y,372,y)
    for i,r in enumerate(((b'Item',b'Unit',b'Value'),(b'Length',b'mm',b'12.5'),(b'Weight',b'kg',b'3.2'),(b'Heat',b'deg',b'25'))):
        for x,s in zip((76,200,320),r): c+=T(x,526-i*20,s)
    c+=T(72,430,b'After the tables')
    d=b'30 30 552 732 re S\n'+T(72,740,b'Not a table')+L(100,500,100,700)+L(100,500,500,500)
    for i in range(6): d+=L(100,530+i*30,500,530+i*30)+T(75,526+i*30,b'%d'%(i*20),9)
    d+=b'.2 .4 .8 rg\n'+b''.join(b'%d 500 40 %d re f\n'%(130+i*75,h) for i,h in enumerate((50,90,120,70,140)))+b'0 g '+b''.join(T(135+i*75,485,b'M%d'%(i+1),9) for i in range(5))
    d+=b'72 380 440 60 re S '+T(82,415,b'Words in a box')+T(82,395,b'and a second line')
    return {1:b'<</Type/Catalog/Pages 2 0 R>>',2:b'<</Type/Pages/Kids[3 0 R 4 0 R]/Count 2/MediaBox[0 0 612 792]/Resources<</Font<</F1 7 0 R>>>>>>',
    3:b'<</Type/Page/Parent 2 0 R/Contents 5 0 R>>',4:b'<</Type/Page/Parent 2 0 R/Contents 6 0 R>>',5:st(b'',c,''),6:st(b'',d,''),7:b'<</Type/Font/Subtype/Type1/BaseFont/Helvetica/Encoding/WinAnsiEncoding>>'}

def make(folder):
    p=lambda n: os.path.join(folder, n)
    build(o, p('a.pdf'))
    build(pii(), p('pii.pdf'))
    build(img(), p('img.pdf'))
    build(table(), p('table.pdf'))
    build(o, p('ax.pdf'), xs=True)
    build({**o,6:st(b'',c1,'lz')}, p('al.pdf'), xs=True)
    build(tree, p('tree.pdf'))
    build(many(40), p('many.pdf'), xs=True)
    d=open(p('a.pdf'),'rb').read()
    open(p('locked.pdf'),'wb').write(d.replace(b'/Root 1 0 R',b'/Root 1 0 R/Encrypt<</Filter/Standard/V 1/R 2/P -4>>'))
    open(p('broken.pdf'),'wb').write(d[:300])
