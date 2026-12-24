# Damaged and hostile PDF files against the parser and the editing code, without a window: a copy of
# the source gets a small driver (below) that takes the files from one pack, one after the other.
# A file fails when the program crashes, hangs or is slow, when the parser had to be saved by its
# exception handler (it read or wrote outside its memory), or when the object index points outside
# the document. Files that failed are kept in the folder for logs as fuzz-*.pdf (those of the run
# before are deleted, nothing else there is).
# python tests/fuzztest.py [number of random files] [seed] [folder for logs]
import os,re,sys,shutil,struct,subprocess,tempfile,time,random,zlib,base64,atexit,glob
here=os.path.dirname(os.path.abspath(__file__));root=os.path.dirname(here);sys.path.insert(0,here)
import make_pdf as M
COUNT=int(sys.argv[1]) if len(sys.argv)>1 else 4000;SEED=int(sys.argv[2]) if len(sys.argv)>2 else 1
T=tempfile.mkdtemp(prefix='inkfuzz');atexit.register(shutil.rmtree,T,True);LOGS=sys.argv[3] if len(sys.argv)>3 else os.path.join(tempfile.gettempdir(),'inkfuzz-failed')
SLOW=5000                         # ms for one small file
PARTS=int(os.environ.get('INKPDF_PARTS','4'))
DRIVER=r'''
.data
 .p2align 3
fz_two: .single 612.0
fz_word: .short 'A','b',0xD55C,'1'
.bss
 .p2align 4
fz_av: .skip 8
fz_rip: .skip 8
fz_buf: .skip 8
fz_cur: .skip 8
fz_end: .skip 8
fz_out: .skip 8
fz_n: .skip 8
fz_first: .skip 8
fz_t0: .skip 8
fz_rec: .skip 64
fz_path: .skip 2048
fz_tmp: .skip 2048
.text
# fz_doc: rcx = {length, bytes}: it becomes the document
PROC fz_doc,16
 mov rbx,rcx
 mov rax,[rip+docbuf]
 mov [rip+wp],rax
 mov ecx,[rbx]
 add rcx,4096
 call doc_ensure
 mov rdi,[rip+docbuf]
 lea rsi,[rbx+4]
 mov ecx,[rbx]
 mov [rip+doclen],rcx
 rep movsb
 call fz_again
 LEAVE_
fz_again:                  # the index is read again. eax = 1 when that went well
 sub rsp,40
 call seal_doc
 mov dword ptr [rip+an_page],-1
 mov dword ptr [rip+ed_struct],0
 lea rax,[rip+doc_index]
 call guard
 mov [rip+ix_ok],eax
 add rsp,40
 ret
PROC fz_page               # ecx = page -> eax = 1 when it was read
 mov ebx,ecx
 mov rax,[rip+pgw]
 mov edx,[rip+fz_two]
 mov [rax+rbx*4],edx
 lea rax,[rip+an_boxes]
 mov ecx,ebx
 call guard
 test eax,eax
 jz 9f
 lea rax,[rip+an_text]
 call guard
9: LEAVE_
PROC fz_one,32             # rcx = {length, bytes}
 LOC _w,0
 mov rbx,rcx
 lea rdi,[rip+fz_rec+4]
 xor eax,eax
 mov ecx,15
 rep stosd
 mov dword ptr [rip+fz_av],0
 mov qword ptr [rip+fz_rip],0
 inv GetTickCount
 mov [rip+fz_t0],rax
 inv fz_doc,rbx
 mov [rip+fz_rec+4],eax
 mov ecx,[rip+errcode]
 mov [rip+fz_rec+8],ecx
 test eax,eax
 jz .Lfz_merge
 xor ecx,ecx               # every object lies in the document or in the memory of its streams
 mov rdx,[rip+objtab]
1: cmp ecx,[rip+objmax]
 jae 4f
 mov rax,[rdx]
 add rdx,16
 inc ecx
 test rax,rax
 jz 1b
 mov r8,rax
 sub r8,[rip+docbuf]
 cmp r8,[rip+doclen]
 jbe 1b
 cmp rax,[rip+a_doc]
 jb 2f
 cmp rax,[rip+a_doc+8]
 jbe 1b
2: inc dword ptr [rip+fz_rec+12]
 jmp 1b
4: cmp dword ptr [rip+encrypted],0
 jne .Lfz_merge
 xor r12d,r12d
5: inv fz_page,r12
 test eax,eax
 jz 55f
 inc dword ptr [rip+fz_rec+16]
 mov eax,[rip+nruns]
 add [rip+fz_rec+20],eax
 mov r8d,[rip+tpos]
 add r8d,r8d
 inv RtlComputeCrc32,"dword ptr [rip+fz_rec+24]",+runtext,r8
 mov [rip+fz_rec+24],eax
 lea rax,[rip+ob_scan_g]
 call guard
 cmp dword ptr [rip+nruns],0
 je 55f
 cmp dword ptr [rip+fz_rec+28],0 # one line of the first page with text: replaced, read again
 jne 55f
 mov rcx,[rip+runlist]
 lea rax,[rip+group]
 call guard
 test eax,eax
 jz 55f
 mov r13,[rip+doclen]
 lea rax,[rip+ed_replace]
 lea rcx,[rip+fz_word]
 mov edx,4
 call guard
 inc eax
 mov [rip+fz_rec+28],eax   # 1 refused, 2 done
 cmp eax,2
 jne 53f
 call fz_again
 test eax,eax
 jz 53f
 inv fz_page,r12
 test eax,eax
 jz 53f
 inc dword ptr [rip+fz_rec+28] # 3 and the page still reads
53: mov [rip+doclen],r13
 call fz_again
55: inc r12d
 cmp r12d,6
 jb 5b
 mov r13,[rip+doclen]      # the page tree: turn the first page (the first call counts them)
 mov dword ptr [rip+npages],-1
 lea rax,[rip+ed_rotpage]
 xor ecx,ecx
 mov edx,90
 call guard
 mov eax,[rip+leafn]
 mov [rip+npages],eax
 mov [rip+doclen],r13
 call fz_again
 lea rax,[rip+ed_rotpage]
 xor ecx,ecx
 mov edx,90
 call guard
 inc eax
 mov [rip+fz_rec+32],eax
.Lfz_merge:                # and merged into the first document of the pack
 inv CreateFileW,+fz_tmp,0x40000000,0,0,2,0x80,0
 mov r12,rax
 lea rdx,[rbx+4]
 inv WriteFile,r12,rdx,"dword ptr [rbx]",_w,0
 inv CloseHandle,r12
 inv fz_doc,[rip+fz_first]
 mov dword ptr [rip+npages],3
 lea rax,[rip+segs]
 lea rcx,[rip+fz_tmp]
 mov qword ptr [rax],0
 mov dword ptr [rax+8],0
 mov dword ptr [rax+12],3
 mov [rax+16],rcx
 mov qword ptr [rax+24],0
 mov dword ptr [rip+segn],2
 lea rax,[rip+ed_merge]
 call guard
 lea ecx,[rax+1]
 mov [rip+fz_rec+36],ecx
 test eax,eax
 jnz 6f
 call src_free
 mov qword ptr [rip+im_name],0
 jmp 7f
6: call fz_again
 test eax,eax
 jz 7f
 inc dword ptr [rip+fz_rec+36]
 inv fz_page,3
7: inv GetTickCount
 sub eax,[rip+fz_t0]
 mov [rip+fz_rec+40],eax
 mov eax,[rip+fz_av]
 mov [rip+fz_rec+44],eax
 mov rax,[rip+fz_rip]
 mov [rip+fz_rec+48],rax
 LEAVE_
PROC fz_main,32
 LOC _got,0
 LOC _size,8
 .irp v,FZIN,FZOUT,FZTMP
 STR rcx,"\v"
 call u8w
 inv GetEnvironmentVariableW,rax,+fz_path,1000
 test eax,eax
 jz 9f
 .ifc "\v","FZIN"
 inv CreateFileW,+fz_path,0x80000000,1,0,3,0x80,0
 mov rsi,rax
 .endif
 .ifc "\v","FZOUT"
 inv CreateFileW,+fz_path,0x40000000,3,0,2,0x80,0
 mov [rip+fz_out],rax
 .endif
 .ifc "\v","FZTMP"
 inv lstrcpynW,+fz_tmp,+fz_path,1000
 .endif
 .endr
 inv GetFileSizeEx,rsi,_size
 mov rdx,[rbp+_size]
 add rdx,4096
 inv VirtualAlloc,0,rdx,0x3000,4
 mov [rip+fz_buf],rax
 mov [rip+fz_cur],rax
 mov [rip+fz_first],rax
 add rax,[rbp+_size]
 mov [rip+fz_end],rax
 inv ReadFile,rsi,[rip+fz_buf],"dword ptr [rbp+_size]",_got,0
2: mov rbx,[rip+fz_cur]
 cmp rbx,[rip+fz_end]
 jae 8f
 mov eax,[rip+fz_n]
 mov [rip+fz_rec],eax
 inv fz_one,rbx
 inv WriteFile,[rip+fz_out],+fz_rec,64,_got,0
 inc dword ptr [rip+fz_n]
 mov eax,[rbx]
 lea rbx,[rbx+rax+4]
 mov [rip+fz_cur],rbx
 jmp 2b
8: inv ExitProcess,0
9: LEAVE_
'''
def build():
    shutil.copytree(os.path.join(root,'src'),os.path.join(T,'src'));shutil.copy(os.path.join(root,'build.ps1'),T)
    def edit(f,*p):
        f=os.path.join(T,'src',f);t=open(f,encoding='utf-8').read()
        for a,b in p: assert t.count(a)==1,(f,a);t=t.replace(a,b)
        open(f,'w',encoding='utf-8',newline='\n').write(t)
    edit('main.s',(' inv QueryPerformanceFrequency,+qfreq\n',' call fz_main\n inv QueryPerformanceFrequency,+qfreq\n'))
    edit('pdf.s',(' lea r9,[rip+throw_av]\n',' lea r9,[rip+text_start]\n sub r8,r9\n mov [rip+fz_rip],r8\n inc dword ptr [rip+fz_av]\n lea r9,[rip+throw_av]\n'))
    edit('shim.rs',('    include_str!("data.s"),','    include_str!("fuzz.s"),\n    include_str!("data.s"),'))
    open(os.path.join(T,'src','fuzz.s'),'w',encoding='utf-8',newline='\n').write(DRIVER)
    r=subprocess.run(['powershell','-NoProfile','-ExecutionPolicy','Bypass','-File',os.path.join(T,'build.ps1'),'-OutDir',os.path.join(T,'out')],capture_output=True,text=True)
    assert r.returncode==0,(r.stdout+r.stderr)[-3000:]
    S=[]
    for l in open(os.path.join(T,'out','inkpdf.map')):
        m=re.match(r'\s*[0-9a-f]{4}:[0-9a-f]{8}\s+(\S+)\s+([0-9a-f]{16})',l)
        if m: S.append((int(m[2],16),m[1]))
    S.sort();t0=next(a for a,n in S if n=='text_start')
    def where(r):
        b=[x for x in S if x[0]<=t0+r and not x[1].startswith('.L')]
        return '%s+%x'%(b[-1][1],t0+r-b[-1][0]) if b else hex(r)
    return os.path.join(T,'out','inkpdf.exe'),where

# ---- the files ----------------------------------------------------------------------------
def pdf(objs,**k):
    f=os.path.join(T,'x.pdf');M.build(objs,f,**k);return open(f,'rb').read()
def one(content,res=b'',more={},**k):   # a page with that content
    return pdf({1:b'<</Type/Catalog/Pages 2 0 R>>',2:b'<</Type/Pages/Kids[3 0 R]/Count 1/MediaBox[0 0 612 792]>>',3:b'<</Type/Page/Parent 2 0 R/Contents 4 0 R/Resources<</Font<</F1 5 0 R>>'+res+b'>>>>',
        4:M.st(b'',content,''),5:b'<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>',**more},**k)
HI=b'BT /F1 12 Tf 72 700 Td (Hi there) Tj ET'
def cid(cm): return one(b'BT /F2 12 Tf 72 700 Td <00010002> Tj ET',b'/X 0',{3:b'<</Type/Page/Parent 2 0 R/Contents 4 0 R/Resources<</Font<</F2 6 0 R>>>>>>',
    6:b'<</Type/Font/Subtype/Type0/BaseFont/X/Encoding/Identity-H/DescendantFonts[7 0 R]/ToUnicode 8 0 R>>',7:b'<</Type/Font/Subtype/CIDFontType2/BaseFont/X/DW 1000/W[1[500 600] 5 9 700]>>',8:M.st(b'',cm,'')})
def objstm(hdr,body,first):
    d=hdr+body;p=b'%%PDF-1.5\n1 0 obj\n<</Type/Catalog/Pages 2 0 R>>\nendobj\n2 0 obj\n<</Type/Pages/Kids[3 0 R]/Count 1/MediaBox[0 0 612 792]>>\nendobj\n3 0 obj\n<</Type/Page/Parent 2 0 R/Contents 4 0 R/Resources<</Font 7 0 R>>>>\nendobj\n4 0 obj\n'+M.st(b'',HI,'')+b'\nendobj\n5 0 obj\n<</Type/ObjStm/N 3/First %d/Length %d>>stream\n'%(first,len(d))+d+b'\nendstream\nendobj\n'
    return p.replace(b'%%PDF',b'%PDF')+b'trailer\n<</Size 9/Root 1 0 R>>\nstartxref\n0\n%%EOF\n'
def crafted():
    base=one(HI);form=lambda n,k,x=b'':M.st(b'/Type/XObject/Subtype/Form/BBox[0 0 9 9]/Resources<</XObject<</X %d 0 R>>/Font<</F1 5 0 R>>>>'%n,b'/X Do '*k+x,'')
    ap=lambda s:one(HI,more={2:b'<</Type/Pages/Kids[3 0 R]/Count 1/MediaBox[0 0 612 792]>>',3:b'<</Type/Page/Parent 2 0 R/Contents[4 0 R 6 0 R]/Resources<</Font<</F1 5 0 R>>>>>>',6:M.st(b'',s,'')})
    yield 'good',base
    yield 'missing parts',one(HI,more={3:b'<</Type/Page/Parent 2 0 R/Contents[99 0 R 4 0 R 5 0 R null 98 0 R]/Resources<</Font<</F1 6 0 R>>/XObject<</X 97 0 R/Y 7 0 R>>>>>>',6:b'<</Type/Font/Subtype/Type1/BaseFont/Helvetica/ToUnicode 5 0 R>>',7:b'<</Subtype/Form>>',4:M.st(b'',b'/X Do /Y Do '+HI,'')})
    yield 'kids loop',pdf({1:b'<</Type/Catalog/Pages 2 0 R>>',2:b'<</Type/Pages/Kids[2 0 R 2 0 R]>>'})
    yield 'kids loop with an empty node',pdf({1:b'<</Type/Catalog/Pages 2 0 R>>',2:b'<</Type/Pages/Kids[3 0 R 3 0 R 3 0 R]>>',3:b'<</Type/Pages/Kids[2 0 R 2 0 R]>>'})
    yield 'forms calling themselves',one(b'/X Do '*40,b'/XObject<</X 6 0 R>>',{6:form(6,40)})
    yield 'forms in forms',one(b'/X Do '*30+HI,b'/XObject<</X 10 0 R>>',{**{10+i:form(11+i,30) for i in range(7)},17:form(99,0,HI)})
    yield 'big form often',one(b'/X Do '*3000,b'/XObject<</X 6 0 R>>',{6:form(99,0,b'0 0 m '*60000)})
    yield 'objects never closed',base[:-40]+b'\n1 0 obj<<'*60000+base[-40:]
    yield 'strings never closed',base[:-40]+b'\n9 0 obj('*60000+base[-40:]
    yield 'streams never closed',base[:-40]+b'\n9 0 obj<</A 1>>stream\n'*30000+base[-40:]
    yield 'numbers never ending',base[:-40]+b'\n9 0 obj['+b'1 '*300000+base[-40:]
    for f in (-40,-100000,1<<20,1<<31,1<<40,(1<<62)+5): yield 'object stream first %d'%f,objstm(b'6 0 7 0 8 0 ',b'<</F1 6 0 R>>',f)
    for f in (-60,99999,1<<33): yield 'object stream offset %d'%f,objstm(b'6 0 7 %d 8 0 '%f,b'<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>',12)
    for a,b in ((b'FFFFFFFF00000001',b'FFFFFFFF00000001'),(b'7FFFFFFF00000001',b'7FFFFFFF00000004'),(b'0000000100000001',b'FFFFFFFFFFFFFFFF'),(b'0001',b'FFFFFFFFFFFFFFFF'),(b'0001',b'FFFF')):
        yield 'cmap char '+a.decode(),cid(b'1 beginbfchar <'+a+b'> <0041> endbfchar')
        yield 'cmap range '+(a+b).decode(),cid(b'1 beginbfrange <'+a+b'> <'+b+b'> <0041> endbfrange')
        yield 'cmap list '+(a+b).decode(),cid(b'1 beginbfrange <'+a+b'> <'+b+b'> [<0041> <0042>] endbfrange')
    for n in (1048575,1048576,3000000,99999999,2000000000,4294967295): yield 'root %d'%n,base.replace(b'/Root 1 0 R',b'/Root %d 0 R'%n)
    for n in (1048575,1048576,1<<40,-1): yield 'size %d'%n,base.replace(b'/Size 6',b'/Size %d'%n)
    for s in (b'Q\nq\n5 w /InkMask gs 1 2 3 4 re f Q',b'Q q 1 gs',b'Q q '+b'q '*50+b'1 0 0 1 0 0 cm 1 1 m 9 9 l S',b'Q q /InkSt99999999999999 Do Q',b'Q q '+b'1 '*99+b'cm Q',b'Q q ( 1'): yield 'object %s'%s[:20],ap(s)
    for s in (b'(\\',b'BI ID',b'BI /W 9 ID EI',b'<',b'<<',b'[',b'%',b'q '*999+HI,b'Q '*999+HI,b'BT /F1 1e300 Tf 1e300 0 0 1e300 9e99 9e99 Tm (x) Tj ET',b'BT /F1 0 Tf (x) Tj ET',b'BT /F1 12 Tf 0 Tz (x) Tj (y) Tj ET',b'BT /F1 12 Tf [(a) 99999999999999999999 (b) -9e99 (c)] TJ ET'):
        yield 'content %s'%s[:20],one(s)
        yield 'content and text %s'%s[:20],one(HI+b' '+s)
    yield 'one line of 5000 runs',one(b'BT /F1 1 Tf 72 700 Td '+b'(ab) Tj -200 TJ '*5000+b'ET')
    yield 'long text',one(b'BT /F1 1 Tf 72 700 Td ('+b'ab '*40000+b') Tj ET')
    yield 'text of a million',one(b'BT /F1 1 Tf 72 700 Td '+(b'('+b'ab '*20000+b') Tj ')*30+b'ET')
    for z in (b'\x78\x9c',b'\x78\x9c\x03',b'\x78\x9c'+bytes(range(256)),zlib.compress(HI*50)[:40],b'\x01\xff\xff\x00\x00'+b'a'*9): yield 'flate %s'%z[:6].hex(),one(b'',more={4:b'<</Filter/FlateDecode/Length %d>>stream\n'%len(z)+z+b'\nendstream'})
    yield 'flate of 200 MB',one(b'',more={4:M.st(b'',b' '*200000000)})
    yield 'empty',b'';yield 'one byte',b'%';yield 'only a header',b'%PDF-1.4\n'
    for i in range(0,len(base),23): yield 'cut at %d'%i,base[:i]
# ---- the same page packed in every way that is read: the text must come out the same ------
def rle(d):
    o=bytearray();i=0
    while i<len(d):
        j=i
        while j<len(d) and d[j]==d[i] and j-i<128: j+=1
        if j-i>1: o+=bytes([257-(j-i),d[i]]);i=j;continue
        while j<len(d) and j-i<128 and d[j:j+1]!=d[j+1:j+2]: j+=1
        o+=bytes([j-i-1])+d[i:j];i=j
    return bytes(o+b'\x80')
def tiff(d,w,pred=0):              # packed by libtiff: another hand than the one above
    import io;from PIL import Image
    f=io.BytesIO();h=len(d)//w;Image.frombytes('L',(w,h),d).save(f,'TIFF',compression='tiff_lzw',tiffinfo={278:h,**({317:2} if pred else {})});im=Image.open(io.BytesIO(f.getvalue()));o,n=im.tag_v2[273],im.tag_v2[279]
    assert len(o)==1 and im.tag_v2.get(317,1)==(2 if pred else 1);return f.getvalue()[o[0]:o[0]+n[0]]
def packed():
    r=random.Random(7);w=[bytes(r.choice(b'abcdefghijklmnopqrstuvwxyzABC0123456789') for _ in range(r.randrange(2,9))) for _ in range(3000)]
    d=b'BT /F1 8 Tf 40 780 Td 9 TL '+b''.join(b'('+b' '.join(r.choice(w) for _ in range(12))+b') Tj T* ' for _ in range(700))+b'ET ';d+=b' '*(-len(d)%60)
    Z=zlib.compress
    def f(n,h,z): return 'packed '+n,one(b'',more={4:b'<<'+h+b'/Length %d>>\nstream\n'%len(z)+z+b'\nendstream'})
    yield f('plain',b'',d);yield f('flate',b'/Filter/FlateDecode',Z(d))
    yield f('lzw',b'/Filter/LZWDecode',M.lzw(d));yield f('lzw late',b'/Filter[/LZW]/DecodeParms[<</EarlyChange 0>>]',M.lzw(d,0));yield f('lzw of libtiff',b'/Filter/LZWDecode',tiff(d,60))
    yield f('lzw of libtiff, tiff predictor',b'/Filter/LZWDecode/DecodeParms<</Predictor 2/Columns 60>>',tiff(d,60,1))
    yield f('run length',b'/Filter/RunLengthDecode',rle(d));yield f('lzw in 85',b'/Filter[/ASCII85Decode/LZWDecode]/DecodeParms[null null]',base64.a85encode(M.lzw(d))+b'~>')
    yield f('hex of run length',b'/Filter[/AHx/RL]',rle(d).hex().encode()+b'>')
    for c,b,n in ((1,8,60),(3,8,20),(4,8,15),(1,16,30),(1,1,480),(1,4,7)): yield f('png %d %d %d'%(c,b,n),b'/Filter/FlateDecode/DecodeParms<</Predictor 15/Colors %d/BitsPerComponent %d/Columns %d>>'%(c,b,n),Z(M.png(d,(c*b*n+7)//8,max(1,(c*b+7)//8))))
    yield f('png in the second place',b'/Filter[/A85/Fl]/DecodeParms[null<</Predictor 12/Columns 60>>]',base64.a85encode(Z(M.png(d,60,1)))+b'~>')
NUMS=[b'0',b'-1',b'1',b'2',b'3',b'255',b'256',b'65535',b'65536',b'1048575',b'1048576',b'2147483647',b'2147483648',b'4294967295',b'4294967296',b'99999999999999999999',b'-2147483649',b'1e9',b'.',b'-',b'0.00001',b'9223372036854775807']
WORDS=[b'<<',b'>>',b'[',b']',b'(',b')',b'<',b'>',b'/',b'%',b'\\',b' obj',b'endobj',b'stream\n',b'endstream',b' 0 R',b'/Kids',b'/Length',b'/Filter/FlateDecode',b'/Filter/LZWDecode',b'/Filter/RunLengthDecode',b'/DecodeParms<</Predictor 12/Columns 4>>',b'/Contents',b'/Resources',b'/Font',b'null',b'true',b'BT',b'ET',b'Tj',b'TJ',b'Do',b'q ',b'Q ',b'cm',b'BI',b'ID',b'EI',b'\xfeINKEOF\xfe',b'\0']
def spoil(r,d,n=None):
    d=bytearray(d)
    for _ in range(n or r.choice((1,1,2,3,6))):
        if not d: break
        k=r.randrange(9);i=r.randrange(len(d))
        if k==0: d[i]=r.randrange(256)
        elif k==1: d[i]^=1<<r.randrange(8)
        elif k==2: j=min(len(d),i+r.choice((1,4,20,100)));del d[i:j]
        elif k==3: j=min(len(d),i+r.choice((4,20,100)));x=r.randrange(len(d));d[x:x]=d[i:j]
        elif k==4: d[i:i]=r.choice(WORDS)
        elif k==8: d[i:i]=b' '+r.choice(NUMS)+b' '
        else:                      # a number becomes another one
            m=list(re.finditer(rb'-?\d+',bytes(d)))
            if m: m=r.choice(m);d[m.start():m.end()]=r.choice(NUMS) if r.random()<.6 else b'%d'%r.randrange(20)
    return bytes(d)
def rand(n):
    r=random.Random(SEED);pk=[d for n,d in packed()][2:]
    app={**M.o,3:b'<</Type/Page/Parent 2 0 R/Contents[6 0 R 20 0 R 21 0 R 22 0 R]>>',20:M.st(b'',b'q\n',''),21:M.st(b'',b'\nQ\nq\n0 0 1 RG 3 w 1 J 1 j 100 100 m 150 160 l 170 130 l S\nQ\nq\n',''),22:M.st(b'',b'\nQ\nq\n/InkMask gs 0 0 0 rg 10 10 50 20 re f\nQ',''),23:b'<</A 1>>'}
    seeds=[M.o,M.tree,M.pii(),M.img(),M.many(3),app]
    raw=[pdf(s,xs=x) for s in seeds for x in (False,True)]
    def inner(s):                  # spoiled before the streams are packed
        s=dict(s)
        for _ in range(r.choice((1,1,2,4))):
            k=r.choice(list(s));b=s[k];m=re.match(rb'(<<.*?)/Length \d+>>\s*stream\r?\n(.*)\nendstream$',b,re.S)
            if not m: s[k]=spoil(r,b,1);continue
            h,z=m[1],m[2]
            if r.random()<.3: s[k]=spoil(r,b,1);continue
            try:
                if b'ASCII85' in h: z=zlib.decompress(base64.a85decode(z.replace(b'~>',b'')))
                elif b'Flate' in h: z=zlib.decompress(z)
            except (ValueError,zlib.error): s[k]=spoil(r,b,1);continue   # spoiled before
            h=h.split(b'/Filter')[0].replace(b'<<',b'',1) if b'/Filter' in h else h.replace(b'<<',b'',1)
            s[k]=M.st(h,spoil(r,z),r.choice(('','fl','fl','85')))
        return s
    for i in range(n):
        if r.random()<.05: yield 'packed %d.'%i,spoil(r,r.choice(pk))
        elif r.random()<.45: yield 'raw %d'%i,spoil(r,r.choice(raw))
        else: yield 'inner %d'%i,pdf(inner(r.choice(seeds)),xs=r.random()<.5)

# ---- running them -------------------------------------------------------------------------
def run(exe,where,cases,tag):
    first=('first',open(os.path.join(T,'first.pdf'),'rb').read());bad=[];recs={};todo=list(cases);env=dict(os.environ,FZIN=os.path.join(T,tag+'.in'),FZOUT=os.path.join(T,tag+'.out'),FZTMP=os.path.join(T,tag+'.pdf'))
    while todo:
        pack=[first]+todo
        with open(env['FZIN'],'wb') as f:
            for n,d in pack: f.write(struct.pack('<I',len(d))+d)
        open(env['FZOUT'],'wb').close();p=subprocess.Popen([exe],env=env);seen=-1;t=time.time();why=None
        while p.poll() is None:
            time.sleep(.05);k=os.path.getsize(env['FZOUT'])//64
            if k!=seen: seen=k;t=time.time()
            elif time.time()-t>10: p.kill();p.wait();why='hangs';break
        R=open(env['FZOUT'],'rb').read();k=len(R)//64
        for i in range(k):
            q=struct.unpack_from('<11iI',R,i*64);rip=struct.unpack_from('<q',R,i*64+48)[0];n,d=pack[i];recs[n]=q
            w=['index points outside: %d'%q[3]]*(q[3]>0)+['fault in %s'%where(rip)]*(q[11]>0)+['slow: %d ms'%q[10]]*(q[10]>SLOW)
            if w: bad.append((n,', '.join(w),d))
        if k>=len(pack): break
        bad.append((pack[k][0],why or 'crash %x'%(p.returncode&0xffffffff),pack[k][1]));todo=pack[k+1:]
        if not k: break            # not even the good file that starts every pack
    return bad,recs
if __name__=='__main__':
    from concurrent.futures import ThreadPoolExecutor
    t0=time.time();exe,where=build();M.build(M.o,os.path.join(T,'first.pdf'));print('built, %ds'%(time.time()-t0),flush=True)
    C=list(crafted())+list(packed());R=list(rand(COUNT));L=[C[i::2] for i in range(2)]+[R[i::PARTS] for i in range(PARTS)]
    with ThreadPoolExecutor(len(L)) as ex: X=list(ex.map(lambda i:run(exe,where,L[i],'p%d'%i),range(len(L))))
    bad=[b for x in X for b in x[0]];recs={k:v for x in X for k,v in x[1].items()}
    for f in glob.glob(os.path.join(glob.escape(LOGS),'fuzz-*.pdf')): os.remove(f)
    for i,(n,w,d) in enumerate(bad):
        os.makedirs(LOGS,exist_ok=True);open(os.path.join(LOGS,'fuzz-%03d.pdf'%i),'wb').write(d)
        if i<60: print('FAIL',n,'-',w)
    g=recs.get('good',(0,)*12);fails=len(bad)
    if not(g[1]==1 and g[4]==1 and g[7]==3 and g[8]==2 and g[9]==3): print('FAIL the good file:',g);fails+=1
    pl=recs.get('packed plain',(0,)*12)
    for n,q in recs.items():
        if n.startswith('packed ') and n[-1]!='.' and (q[1:3]+q[4:7]!=pl[1:3]+pl[4:7] or not q[5]): print('FAIL the text is not the same:',n,q);fails+=1
    q=recs.get('missing parts',(0,)*12)
    if q[5]!=1 or q[7]!=3: print('FAIL a page that points at objects which are not there:',q);fails+=1
    v=list(recs.values());print('%d files: %d opened, %d with text, %d edited, %d turned, %d merged; slowest %d ms'%(len(C)+len(R),sum(q[1]==1 for q in v),sum(q[5]>0 for q in v),sum(q[7]==3 for q in v),sum(q[8]==2 for q in v),sum(q[9]==3 for q in v),max([q[10] for q in v] or [0])))
    e=[n for n,q in recs.items() if q[7]==2 or q[9]==2]
    if e: print('changed, but the result does not read:',len(e),e[:10])
    print('all passed' if not fails else 'FAILED: %d (files in %s)'%(fails,LOGS),'%ds'%(time.time()-t0));sys.exit(bool(fails))
