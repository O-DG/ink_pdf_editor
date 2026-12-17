"""End-to-end test: drives build/inkpdf.exe with window messages and reads its
state through the symbols in build/inkpdf.map. Needs Pillow.

usage: python tests/uitest.py
"""
import re,shutil,struct,tempfile
import ctypes as C,subprocess,time,sys,os
from ctypes import wintypes as W
from PIL import Image
u=C.windll.user32;g=C.windll.gdi32;u.SetProcessDpiAwarenessContext(C.c_void_p(-4))
for f in('GetDC','FindWindowExW','GetWindow','GetDlgItem','SendMessageW'): getattr(u,f).restype=C.c_void_p
for f in('CreateCompatibleDC','CreateCompatibleBitmap','SelectObject'): getattr(g,f).restype=C.c_void_p
ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT=os.environ.get('INKPDF_OUT') or os.path.join(ROOT,'build')   # folder given to build.ps1 -OutDir
EXE=os.path.join(OUT,'inkpdf.exe')
class App:
    def __init__(s,pdf=None):
        s.p=subprocess.Popen([EXE]+([pdf] if pdf else [])); s.h=None
        for _ in range(60):
            time.sleep(.1)
            if s.p.poll() is not None: raise SystemExit('exit code %x'%(s.p.returncode&0xffffffff))
            r=[]
            def cb(h,l):
                pid=W.DWORD();u.GetWindowThreadProcessId(W.HWND(h),C.byref(pid))
                b=C.create_unicode_buffer(64);u.GetClassNameW(W.HWND(h),b,64)
                if pid.value==s.p.pid and b.value=='InkPdfViewer': r.append(h)
                return 1
            T=C.WINFUNCTYPE(C.c_int,C.c_void_p,C.c_void_p);u.EnumWindows(T(cb),0)
            if r: s.h=W.HWND(r[0]);break
        time.sleep(1.2); s.dpi=u.GetDpiForWindow(s.h)
    def alive(s): assert s.p.poll() is None,'crashed %x'%(s.p.returncode&0xffffffff)
    def post(s,m,w=0,l=0,t=.05): u.PostMessageW(s.h,m,C.c_size_t(w),C.c_ssize_t(l));time.sleep(t);s.alive()
    def xy(s,x,y): return (int(y)&0xffff)<<16|(int(x)&0xffff)
    def cmd(s,i,t=.5): s.post(0x111,i,0,t)
    def drag(s,pts,hold=.15,dt=.015):
        s.post(0x200,0,s.xy(*pts[0]));s.post(0x201,1,s.xy(*pts[0]))
        for p in pts[1:]: s.post(0x200,1,s.xy(*p),dt)
        time.sleep(hold);s.post(0x202,0,s.xy(*pts[-1]),.3)
    def click(s,x,y,t=.5): s.post(0x201,1,s.xy(x,y));s.post(0x202,0,s.xy(x,y),t)
    def wheel(s,d,ctrl=0,x=None,y=None):
        p=W.POINT(*(x or 500,y or 400));u.ClientToScreen(s.h,C.byref(p));s.post(0x20A,((d&0xffff)<<16)|(8 if ctrl else 0),s.xy(p.x,p.y),.25)
    def edit(s): 
        h=u.GetDlgItem(s.h,100); return W.HWND(h) if h else None
    def gettext(s):
        b=C.create_unicode_buffer(4000);u.SendMessageW(s.edit(),0xD,4000,b);return b.value
    def settext(s,t): u.SendMessageW(s.edit(),0xC,0,C.c_wchar_p(t))
    def enter(s,t=.8): u.PostMessageW(s.edit(),0x100,13,0);time.sleep(t);s.alive()
    def title(s): b=C.create_unicode_buffer(400);u.GetWindowTextW(s.h,b,400);return b.value
    def shot(s,name=None):
        time.sleep(.4);s.alive();r=W.RECT();u.GetClientRect(s.h,C.byref(r));w,h=r.right,r.bottom
        dc=u.GetDC(None);m=g.CreateCompatibleDC(W.HDC(dc));b=g.CreateCompatibleBitmap(W.HDC(dc),w,h);g.SelectObject(W.HDC(m),C.c_void_p(b));u.PrintWindow(s.h,W.HDC(m),3)
        class B(C.Structure):_fields_=[('s',C.c_uint32),('w',C.c_int32),('h',C.c_int32),('p',C.c_uint16),('b',C.c_uint16),('r',C.c_uint32*6)]
        bi=B(40,w,-h,1,32);buf=C.create_string_buffer(w*h*4);g.GetDIBits(W.HDC(m),C.c_void_p(b),0,h,buf,C.byref(bi),0)
        g.DeleteDC(W.HDC(m));g.DeleteObject(C.c_void_p(b));u.ReleaseDC(None,W.HDC(dc))
        im=Image.frombuffer('RGB',(w,h),buf,'raw','BGRX',0,1)
        if name: im.save(name)
        return im
    def dialog(s):
        b=[]
        def cb(h,l):
            pid=W.DWORD();u.GetWindowThreadProcessId(W.HWND(h),C.byref(pid))
            c=C.create_unicode_buffer(64);u.GetClassNameW(W.HWND(h),c,64)
            if pid.value==s.p.pid and c.value=='#32770':
                t=u.GetDlgItem(W.HWND(h),0xFFFF);x=C.create_unicode_buffer(400)
                if t:u.GetWindowTextW(W.HWND(t),x,400)
                b.append((h,x.value))
            return 1
        T=C.WINFUNCTYPE(C.c_int,C.c_void_p,C.c_void_p);u.EnumWindows(T(cb),0);return b
    def kill(s): s.p.kill()

SYM={}
for l in open(os.path.join(OUT,'inkpdf.map')):
    m=re.match(r'\s*[0-9a-f]{4}:[0-9a-f]{8}\s+(\S+)\s+([0-9a-f]{16})',l)
    if m: SYM[m[1]]=int(m[2],16)&0xFFFFFFF
def peek(a,name,fmt='<i'):
    m=(C.c_void_p*4)();n=W.DWORD();h=C.c_void_p(int(a.p._handle))
    C.windll.psapi.EnumProcessModulesEx(h,m,32,C.byref(n),3)
    b=C.create_string_buffer(struct.calcsize(fmt));C.windll.kernel32.ReadProcessMemory(h,C.c_void_p(m[0]+SYM[name]),b,len(b),None)
    return struct.unpack(fmt,b.raw)[0]
fails=0
def ok(c,msg):
    global fails
    fails+=not c;print('ok  ' if c else 'FAIL',msg)

from PIL import ImageChops
import make_pdf,check_pdf
tmp=tempfile.mkdtemp(prefix='inkpdf');make_pdf.make(tmp);P=lambda n:os.path.join(tmp,n)
def pos(a): return peek(a,'scrollx'),peek(a,'scrolly')
def moved(a,pts,**k):
    s=pos(a);a.drag(pts,**k);e=pos(a);return s[0]-e[0],s[1]-e[1]

def test_pan():
    a=App(P('a.pdf'))
    for _ in range(5): a.wheel(120,1,500,400)
    ok(peek(a,'zoom','<d')>2,'ctrl+wheel zooms in')
    ok(moved(a,[(600,500),(550,460),(450,380)],hold=.3)==(-150,-120),'zoomed in: drag pans 1:1')
    ok(moved(a,[(450,380),(550,460),(600,500)],hold=.3)==(150,120),'zoomed in: drag back')
    s=pos(a);a.drag([(600,600),(600,560),(600,520),(600,480),(600,440)],hold=0);time.sleep(2)
    ok(pos(a)[1]-s[1]>170,'flick keeps moving');e=pos(a);time.sleep(.3);ok(pos(a)==e,'and comes to rest')
    a.cmd(32);x=pos(a)[0]                                    # whole page: it fits sideways
    a.drag([(600,300),(500,300),(400,300),(250,300)],hold=0);time.sleep(.8)
    ok(pos(a)[0]==x,'page fits: a sideways flick does not move it')
    a.drag([(600,600),(520,560),(440,500),(360,420),(300,330)],hold=0);time.sleep(1.5)
    ok(pos(a)[0]==x and pos(a)[1]>200,'page fits: a diagonal flick only scrolls down')
    for _ in range(14): a.wheel(-120,1,500,400)
    ok(peek(a,'zoom','<d')<.35,'ctrl+wheel zooms out')
    ok(moved(a,[(500,400),(560,430),(620,460)],hold=0)==(0,0),'document fits: locked on both axes')
    ok(abs(pos(a)[0]*2-(peek(a,'docw')-peek(a,'vieww')))<2,'and centred')
    a.kill()

def edit(a,x,y,new,old=None):
    a.post(0x200,0,a.xy(x,y),.2);a.click(x,y)
    ok(a.edit() is not None,'editor opens at %d,%d'%(x,y));got=a.gettext()
    if old is not None: ok(got==old,'shows %r'%got)
    n=peek(a,'doclen','<Q');a.settext(new);a.enter()
    ok(peek(a,'doclen','<Q')>n and not a.dialog(),'commit %r'%new)

def test_edit(name):
    print('---',name);f=P('edit_'+name);shutil.copy(P(name),f);a=App(f);a.cmd(60);a.cmd(11);n0=peek(a,'doclen','<Q');im0=a.shot()
    edit(a,350,150,'Edited 한글 World','Hello PDF World')
    edit(a,350,150,'다시 한글 편집','Edited 한글 World')
    edit(a,330,209,'Kerned line changed','Kerned text line')
    edit(a,330,233,'quote','next line via quote')
    edit(a,330,257,'dquote','spaced (dq) line')
    edit(a,350,422,'Form 수정됨','Inside a form object')
    edit(a,330,281,'','tail stays here')
    edit(a,600,600,'첫 줄\r\nsecond line','')
    a.cmd(12);a.drag([(300,560),(340,520),(380,600)]);a.cmd(13);a.drag([(265,130),(400,150),(515,170)])
    im1=a.shot();n1=peek(a,'doclen','<Q');box=(174,60,990,800);same=lambda p,q:ImageChops.difference(p.crop(box),q.crop(box)).getbbox() is None
    ok(peek(a,'hist_i')==10,'ten revisions')
    for _ in range(10): a.cmd(20,.2)
    ok(peek(a,'doclen','<Q')==n0 and same(a.shot(),im0),'undo everything restores the original')
    for _ in range(10): a.cmd(21,.2)
    ok(peek(a,'doclen','<Q')==n1 and same(a.shot(),im1),'redo everything')
    a.cmd(11);a.cmd(51,1);edit(a,300,325,'회전 쪽','Rotated page text')
    a.cmd(2);ok('*' not in a.title(),'saved');a.kill()
    src=open(P(name),'rb').read();out=open(f,'rb').read()
    ok(out.startswith(src),'original bytes untouched (incremental update)')
    check_pdf.load(f);check_pdf.fonts(f);ok(True,'strict xref check')
    a=App(f);a.cmd(60);a.cmd(11);a.click(350,150);ok(a.gettext()=='다시 한글 편집','reopened file shows the edit');a.kill()

k32=C.windll.kernel32;k32.GlobalAlloc.restype=C.c_void_p;k32.GlobalLock.restype=C.c_void_p
def drop(a,names,x,y):
    b=struct.pack('<IiiII',20,x,y,0,1)+''.join(P(f)+'\0' for f in names).encode('utf-16le')+b'\0\0'
    h=C.c_void_p(k32.GlobalAlloc(0x2042,len(b)));C.memmove(k32.GlobalLock(h),b,len(b));k32.GlobalUnlock(h)
    u.PostMessageW(a.h,0x233,h,C.c_void_p(0));time.sleep(1.2);a.alive()
def save(a,name):
    """The program's own save, without the name dialog a merge asks for"""
    n=peek(a,'doclen','<Q');b=C.create_string_buffer(n)
    k32.ReadProcessMemory(C.c_void_p(int(a.p._handle)),C.c_void_p(peek(a,'docbuf','<Q')),b,C.c_size_t(n),None)
    open(P(name),'wb').write(b.raw);return P(name)
def text(path):
    """First string shown on every page, in page order"""
    O,_=check_pdf.objects(path);d,X,_,_=check_pdf.load(path);r=[]
    for n,v,inh in check_pdf.pages(path):
        m=re.search(rb'/Contents\s*\[?\s*(\d+)',v)
        s=re.search(rb'\(((?:\\.|[^\\)])*)\)',check_pdf.stream(d,X[int(m[1])][1],X)) if m else None
        r.append(s[1].decode('latin1') if s else '')
    return r
def cell(a,i): return peek(a,'barh')+peek(a,'pan_pad')+i*peek(a,'pan_cell')-peek(a,'pscroll')
def close_box(a):
    for h,_ in a.dialog(): u.PostMessageW(W.HWND(h),0x10,0,0)
    time.sleep(.4)

def test_panel():
    print('--- panel');a=App(P('many.pdf'));w=peek(a,'viewx');p=lambda i:['Page %d'%(k+1) for k in i]
    ok(w>0 and peek(a,'vieww')==peek(a,'clientw')-w,'panel is shown')
    a.click(80,cell(a,2)+70);ok(peek(a,'curpage')==2,'click jumps to the page')
    a.wheel(-1200,0,80,400);ok(peek(a,'pscroll')>500 and peek(a,'curpage')==2,'wheel over the panel scrolls only the panel')
    a.cmd(53);ok(peek(a,'pvis1')==39,'panel follows the view');a.cmd(52)
    a.drag([(80,cell(a,2)+70),(80,cell(a,2)+40),(80,cell(a,1)),(80,cell(a,0)+5)]);order=[2,0,1]+list(range(3,40))
    ok(text(save(a,'p.pdf'))==p(order),'drag and drop moves a page')
    a.post(0x201,1,a.xy(80,cell(a,1)+70));a.post(0x202,0,a.xy(80,cell(a,1)+70),.3)
    a.post(0x201,5,a.xy(80,cell(a,2)+70));a.post(0x202,0,a.xy(80,cell(a,2)+70),.3)
    a.drag([(80,cell(a,1)+70),(80,cell(a,2)+70),(80,cell(a,4)-8)]);order=[2,3,0,1]+list(range(4,40))
    ok(text(save(a,'p.pdf'))==p(order),'shift selection moves as a block')
    n=peek(a,'hist_i');a.post(0x201,1,a.xy(80,cell(a,0)+70));a.post(0x200,1,a.xy(80,cell(a,2)));a.post(0x100,27,0,.3);a.post(0x202,0,a.xy(80,cell(a,2)))
    ok(peek(a,'hist_i')==n and peek(a,'drag')==0,'Esc cancels a drag')
    a.drag([(80,cell(a,0)+70),(80,cell(a,1)+60),(700,cell(a,1)+60)]);ok(peek(a,'hist_i')==n,'dropping outside the panel changes nothing')
    a.post(0x201,1,a.xy(80,cell(a,0)+70));a.post(0x200,1,a.xy(80,400));a.post(0x200,1,a.xy(80,peek(a,'clienth')-5),1.2);ok(peek(a,'pscroll')>300,'holding at the edge scrolls')
    a.post(0x100,27,0,.3);a.cmd(20);a.cmd(20);ok(text(save(a,'p.pdf'))==p(range(40)) and '*' not in a.title(),'undo restores the order')
    a.cmd(21);a.cmd(21);ok(text(save(a,'p.pdf'))==p(order),'redo')
    a.cmd(60);ok(peek(a,'viewx')==0,'panel can be hidden');a.cmd(60);ok(peek(a,'viewx')==w,'and shown');a.kill()

A=['Hello PDF World','Rotated page text',''];T=['Tree A','Tree A',r'Tree \(5 0 R\) B',r'Tree \(5 0 R\) B']
def test_tree():
    print('--- nested page tree');a=App(P('tree.pdf'));a.drag([(80,cell(a,3)+70),(80,cell(a,2)),(80,cell(a,0)+2)])
    r=check_pdf.pages(save(a,'t.pdf'));g=lambda i,k:r[i][2].get(k)
    ok([g(i,b'MediaBox') for i in range(4)]==[b'[0 0 300 300]']+[b'[0 0 500 700]']*3 and g(0,b'CropBox')==b'[0 0 300 200]' and [g(i,b'Rotate') for i in range(4)]==[None,b'90',b'0',None],'inherited attributes survive')
    a.kill()
def test_merge():
    print('--- merge');a=App(P('a.pdf'));b=save(a,'b.pdf');a.kill();shutil.copy(P('a.pdf'),P('b.pdf'));a=App(P('b.pdf'))
    drop(a,['tree.pdf','ax.pdf'],80,cell(a,1)-6);ok(peek(a,'npages')==10 and not a.dialog(),'files dropped on the panel are inserted')
    f=save(a,'m.pdf');ok(text(f)==A[:1]+T+A+A[1:],'at the drop position')
    r=check_pdf.pages(f);g=lambda i,k:r[i][2].get(k)
    ok([g(i,b'Rotate') for i in range(1,5)]==[b'90',b'0',b'0',b'0'] and g(4,b'CropBox')==b'[0 0 300 200]' and g(3,b'MediaBox')==b'[0 0 500 700]','attributes of merged pages')
    O,_=check_pdf.objects(f);l=[v for v in O.values() if b'/Link' in v]
    ok(len(l)==1 and b'/Dest[%d 0 R/Fit]'%r[4][0] in l[0] and b'/P %d 0 R'%r[3][0] in l[0] and b'/Missing null' in l[0],'links point to the merged pages')
    ok(sum(b'/Type/Catalog' in v for v in O.values())==1 and sum(b'/Kids' in v for v in O.values())==1,'catalog and tree nodes are not copied')
    a.cmd(60);a.cmd(11);a.cmd(52);edit(a,350,150,'After merge 병합','Hello PDF World');check_pdf.pages(save(a,'m.pdf'))
    a.cmd(20);a.cmd(20);ok(peek(a,'npages')==3,'undo');a.cmd(21);ok(peek(a,'npages')==10,'redo')
    a.cmd(2);ok(len(a.dialog())>0,'saving a merged document asks for a name');a.kill();ok(open(P('b.pdf'),'rb').read()==open(P('a.pdf'),'rb').read(),'the opened file is untouched')
    print('--- merge list');a=App();drop(a,['a.pdf','tree.pdf','many.pdf'],500,400);ok(peek(a,'mg_on')==1 and peek(a,'mg_n')==3,'several files open the list')
    y=lambda i:peek(a,'mg_y')+i*peek(a,'mg_rh')+15;x=peek(a,'mg_x')+100
    a.drag([(x,y(0)),(x,y(1)),(x,y(2))]);a.drag([(x,y(1)),(x,y(0))]);a.cmd(63,1.5)      # tree many a -> many tree a
    ok(text(save(a,'m.pdf'))==['Page %d'%(i+1) for i in range(40)]+T+A,'result follows the order of the list')
    a.cmd(20);ok(peek(a,'npages')==40,'undo leaves the first file');a.kill()
    a=App(P('a.pdf'));drop(a,['many.pdf','ax.pdf'],500,400);ok(peek(a,'mg_n')==3,'the open document is part of the list')
    a.click(peek(a,'mg_x')+peek(a,'mg_w')-15,y(1));ok(peek(a,'mg_n')==2,'remove mark');a.click(peek(a,'mg_x')+peek(a,'mg_w')-15,y(0));ok(peek(a,'mg_n')==2,'not for the open document')
    a.drag([(x,y(0)),(x,y(1))]);a.post(0x100,13,0,1.5);ok(text(save(a,'m.pdf'))==A+A,'Enter merges');a.kill()
    for bad in('locked.pdf','broken.pdf','missing.pdf'):
        a=App(P('a.pdf'));n=peek(a,'doclen','<Q');drop(a,[bad],80,cell(a,1));m=a.dialog()
        ok(len(m)==1 and (bad in m[0][1] or bad=='missing.pdf'),'%s is refused: %r'%(bad,m and m[0][1]));close_box(a)
        ok(peek(a,'doclen','<Q')==n and peek(a,'npages')==3,'document unchanged');drop(a,['ax.pdf'],80,cell(a,0)+2);ok(peek(a,'npages')==6,'and still usable');a.kill()
def resize(a,w,h=700):
    r=W.RECT(0,0,w,h);u.AdjustWindowRectExForDpi(C.byref(r),0x00CF0000,0,0x10,a.dpi)
    u.SetWindowPos(a.h,None,0,0,r.right-r.left,r.bottom-r.top,0x16);time.sleep(.5)

def test_bar():
    print('--- toolbar');a=App(P('a.pdf'));sc=a.dpi/96
    resize(a,int(1400*sc));ok(peek(a,'tb_compact')==0 and peek(a,'barh')==round(54*sc),'wide window: icons with names')
    resize(a,int(690*sc));H=peek(a,'barh')//2;over=peek(a,'tb_total')-peek(a,'clientw')
    ok(peek(a,'tb_compact')==1 and peek(a,'barh')==round(40*sc),'narrow window: icons only, lower bar')
    p0=peek(a,'pan_on');a.click(int((6+34*4+7+17)*sc),H);ok(peek(a,'pan_on')==1-p0,'a tap on an icon runs it');a.cmd(60)
    resize(a,int(480*sc));over=peek(a,'tb_total')-peek(a,'clientw');ok(over>0,'480: the bar is wider than the window')
    m0=peek(a,'mode');a.drag([(400,H),(370,H),(340,H),(310,H),(280,H)],hold=.3,dt=.03)
    ok(peek(a,'tb_scroll')==120 and peek(a,'mode')==m0,'slow swipe moves the bar by the distance, runs nothing')
    a.drag([(380,H),(350,H),(320,H)],hold=0,dt=.01);time.sleep(.8);ok(peek(a,'tb_scroll')==over,'flick slides on and stops at the end')
    a.wheel(120*20,x=200,y=H);ok(peek(a,'tb_scroll')==0,'wheel over the bar slides it back')
    y=peek(a,'scrolly');a.wheel(-120,x=300,y=400);ok(peek(a,'scrolly')>y,'wheel below the bar still scrolls the page')
    a.wheel(-120*20,x=200,y=H);z=peek(a,'zoom','<d');a.click(peek(a,'clientw')-int(64*sc),H,1)   # fit, left of the update button
    ok(peek(a,'zoom','<d')!=z,'a tap on the slid bar hits the button shown there')
    resize(a,int(1400*sc));ok(peek(a,'tb_compact')==0 and peek(a,'tb_scroll')==0,'wide again: full bar, no slide')
    a.kill()

def test_stamp():
    """Leaves the stamp kept in %APPDATA% and HKCU as it found them"""
    print('--- stamp');import winreg;from PIL import ImageDraw
    app=os.path.expandvars(r'%APPDATA%\INK PDF');kept=os.path.join(app,'stamp.png');names=('StampBg','StampGray','StampTol','StampSize')
    old=open(kept,'rb').read() if os.path.exists(kept) else None;key=winreg.CreateKey(winreg.HKEY_CURRENT_USER,r'Software\INK PDF');regs={}
    for n in names:
        try: regs[n]=winreg.QueryValueEx(key,n)[0]
        except OSError: pass
    try:
        if old is not None: os.remove(kept)
        for n in regs: winreg.DeleteValue(key,n)
        im=Image.new('RGB',(300,300),(247,244,238));d=ImageDraw.Draw(im);d.ellipse((20,20,280,280),outline=(200,30,40),width=18);d.rectangle((110,110,190,190),fill=(200,30,40))
        im.save(P('seal.jpg'),quality=92)
        a=App(P('a.pdf'));a.cmd(32);drop(a,['seal.jpg'],600,400)
        def dlg():
            for _ in range(40):
                r=[]
                def cb(h,l):
                    pid=W.DWORD();u.GetWindowThreadProcessId(W.HWND(h),C.byref(pid));t=C.create_unicode_buffer(64);u.GetWindowTextW(W.HWND(h),t,64)
                    if pid.value==a.p.pid and t.value=='도장' and u.IsWindowVisible(W.HWND(h)): r.append(h)
                    return 1
                u.EnumWindows(C.WINFUNCTYPE(C.c_int,C.c_void_p,C.c_void_p)(cb),0)
                if r: return W.HWND(r[0])
                time.sleep(.1)
        h=dlg();ok(h and peek(a,'st_ok')==1 and peek(a,'st_w')==300,'a dropped picture opens the stamp dialog')
        ok(peek(a,'st_bg')==1 and peek(a,'st_opaque')==0,'background removed: transparent')
        btn=lambda i:W.HWND(u.GetDlgItem(h,i))
        u.SendMessageW(btn(305),0xF5,0,0);ok(peek(a,'st_gray')==1,'greyscale')
        u.SendMessageW(btn(305),0xF5,0,0);u.PostMessageW(btn(1),0xF5,0,0);time.sleep(1);a.alive()
        ok(peek(a,'mode')==14 and dlg() is None,'stamp mode');ok(os.path.exists(kept),'the picture is kept')
        x=(peek(a,'viewx')+peek(a,'clientw'))//2;y=peek(a,'clienth')//2
        n0=peek(a,'doclen','<Q');a.click(x,y,1.5);n1=peek(a,'doclen','<Q');a.drag([(x+40,y+60),(x+90,y+110),(x+140,y+160)]);time.sleep(1.2);n2=peek(a,'doclen','<Q')
        ok(peek(a,'hist_i')==2 and n1>n0 and 0<n2-n1<2000,'click and drag stamp; the image is shared (%d, %d bytes)'%(n1-n0,n2-n1))
        f=save(a,'stamp.pdf');check_pdf.load(f);b=open(f,'rb').read()
        ok(b.count(b'/Subtype /Image')==2 and b'/SMask' in b and b.count(b' Do\nQ')==2,'one image with a soft mask, drawn twice')
        a.cmd(20,1);a.cmd(20,1);ok(peek(a,'doclen','<Q')==n0,'undo removes them');a.kill()
        a=App(P('a.pdf'));a.cmd(14,1);ok(peek(a,'mode')==14 and peek(a,'st_ok')==1,'next start: the kept stamp, straight to stamp mode');a.kill()
    finally:
        if os.path.exists(kept): os.remove(kept)
        if old is not None: open(kept,'wb').write(old)
        elif os.path.isdir(app) and not os.listdir(app): os.rmdir(app)
        for n in names:
            try: winreg.DeleteValue(key,n)
            except OSError: pass
        for n,v in regs.items(): winreg.SetValueEx(key,n,0,winreg.REG_DWORD,v)

test_pan();test_edit('a.pdf');test_edit('ax.pdf');test_panel();test_tree();test_merge();test_bar();test_stamp()
shutil.rmtree(tmp,ignore_errors=True)
print('FAILED: %d'%fails if fails else 'all passed');sys.exit(bool(fails))
