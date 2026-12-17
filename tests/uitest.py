"""End-to-end test: drives build/inkpdf.exe with window messages and reads its
state through the symbols in build/inkpdf.map. Needs Pillow.

usage: python tests/uitest.py
"""
import re,shutil,struct,tempfile,glob
import ctypes as C,subprocess,time,sys,os
from ctypes import wintypes as W
from PIL import Image
u=C.windll.user32;g=C.windll.gdi32;u.SetProcessDpiAwarenessContext(C.c_void_p(-4))
for f in('GetDC','FindWindowExW','GetWindow','GetDlgItem','SendMessageW'): getattr(u,f).restype=C.c_void_p
for f in('CreateCompatibleDC','CreateCompatibleBitmap','SelectObject'): getattr(g,f).restype=C.c_void_p
ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT=os.environ.get('INKPDF_OUT') or os.path.join(ROOT,'build')   # folder given to build.ps1 -OutDir
EXE=os.path.join(OUT,'inkpdf.exe')
os.environ['INKPDF_NO_HANDOFF']='1'   # each test start gets a window of its own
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
        r=W.RECT();u.GetClientRect(s.h,C.byref(r));s.dx=(r.right-1164)//2   # page positions below are for a 1164 wide client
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
    x+=a.dx;a.post(0x200,0,a.xy(x,y),.2);a.click(x,y)
    ok(a.edit() is not None,'editor opens at %d,%d'%(x-a.dx,y));got=a.gettext()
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
    X=a.dx;a.cmd(12);a.drag([(300+X,560),(340+X,520),(380+X,600)]);a.cmd(13);a.drag([(265+X,130),(400+X,150),(515+X,170)])
    im1=a.shot();n1=peek(a,'doclen','<Q');box=(174+X,60,990+X,800);same=lambda p,q:ImageChops.difference(p.crop(box),q.crop(box)).getbbox() is None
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
    a=App(f);a.cmd(60);a.cmd(11);a.click(350+a.dx,150);ok(a.gettext()=='다시 한글 편집','reopened file shows the edit');a.kill()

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

def wins(a,cls='#32770',title=None):
    r=[]
    def cb(h,l):
        p=W.DWORD();u.GetWindowThreadProcessId(W.HWND(h),C.byref(p))
        c=C.create_unicode_buffer(64);u.GetClassNameW(W.HWND(h),c,64);t=C.create_unicode_buffer(200);u.GetWindowTextW(W.HWND(h),t,200)
        if p.value==a.p.pid and c.value==cls and u.IsWindowVisible(W.HWND(h)) and title in(None,t.value): r.append(W.HWND(h))
        return 1
    u.EnumWindows(C.WINFUNCTYPE(C.c_int,C.c_void_p,C.c_void_p)(cb),0);return r
def wait_win(a,title,t=6):
    for _ in range(int(t*10)):
        w=wins(a,title=title)
        if w: return w[0]
        time.sleep(.1)

def test_overview():
    print('--- overview');a=App(P('many.pdf'));a.cmd(51);a.cmd(51);z=peek(a,'zoom','<d')
    a.cmd(35,1.5);ok(peek(a,'ov_on')==1 and peek(a,'zoom','<d')<z and peek(a,'vis1')-peek(a,'vis0')>8,'every page as a grid')
    a.click(peek(a,'viewx')+int(80*a.dpi/96),peek(a,'barh')+int(60*a.dpi/96),1.2)
    ok(peek(a,'ov_on')==0 and peek(a,'zoom','<d')==z and peek(a,'curpage')==0,'a tap opens that page at the zoom before')
    a.post(0x100,0x47,0,1);ok(peek(a,'ov_on')==1,'G shows it');a.post(0x100,27,0,1);ok(peek(a,'ov_on')==0,'Esc leaves it');a.kill()
    a=App(P('many.pdf'));u.ShowWindow(a.h,3);time.sleep(1);a.cmd(35,3)      # more pages on screen than the old 32 bitmaps
    def cpu():
        t=[W.FILETIME() for _ in range(4)];k32.GetProcessTimes(C.c_void_p(int(a.p._handle)),*map(C.byref,t))
        return sum((x.dwHighDateTime<<32|x.dwLowDateTime)/1e7 for x in t[2:])
    c=cpu();time.sleep(2);d=cpu()-c
    ok(peek(a,'vis1')-peek(a,'vis0')>=32 and d<.3,'%d pages at once: drawn once, no endless re-rendering (%.2fs CPU in 2s)'%(peek(a,'vis1')-peek(a,'vis0')+1,d));a.kill()

def test_palette():
    """Leaves the colours kept in HKCU as it found them"""
    print('--- palette and text styles');import winreg
    key=winreg.CreateKey(winreg.HKEY_CURRENT_USER,r'Software\INK PDF');names=('PenColors','HiColors','RecentColors','CustomColors');regs={}
    for n in names:
        try: regs[n]=winreg.QueryValueEx(key,n)[0]
        except OSError: pass
    def col(name,i):
        m=(C.c_void_p*4)();n=W.DWORD();h=C.c_void_p(int(a.p._handle));C.windll.psapi.EnumProcessModulesEx(h,m,32,C.byref(n),3)
        b=C.create_string_buffer(4);k32.ReadProcessMemory(h,C.c_void_p(m[0]+SYM[name]+i*4),b,4,None);return struct.unpack('<I',b.raw)[0]
    try:
        for n in regs: winreg.DeleteValue(key,n)
        a=App(P('a.pdf'));a.cmd(60);a.cmd(12);a.cmd(41);u.PostMessageW(a.h,0x111,41,0);d=wait_win(a,'색 고르기');ok(d,'the selected swatch again: the palette')
        sw=W.HWND(u.GetDlgItem(d,400));r=W.RECT();u.GetClientRect(sw,C.byref(r));s=a.dpi/96;c=(r.right-16*s)//10
        u.PostMessageW(sw,0x202,0,int(8*s+22*s+c/2)<<16|int(8*s+7*c+c/2));time.sleep(.6)
        ok(col('colors',1)==0x00D7FF and not wins(a),'a preset replaces the swatch')
        X=a.dx;a.drag([(400+X,500),(450+X,520),(500+X,560)]);ok(col('cl_recent',0)==0x00D7FF,'used colours come first in the list')
        u.PostMessageW(a.h,0x111,41,0);d=wait_win(a,'색 고르기');u.PostMessageW(W.HWND(u.GetDlgItem(d,401)),0xF5,0,0)
        ok(wait_win(a,'색'),'other colour: the Windows colour picker');u.PostMessageW(wait_win(a,'색'),0x111,2,0);time.sleep(.5);u.PostMessageW(d,0x111,2,0);time.sleep(.5)
        a.kill();a=App(P('a.pdf'));ok(col('colors',1)==0x00D7FF and col('cl_recent',0)==0x00D7FF,'kept for the next start')
        a.cmd(11);a.click(600+a.dx,600,.8);ok(a.edit() is not None,'editor for new text')
        bx=None;B=[(int(i),int(w),l) for i,w,l in re.findall(r'BTN (\d+),(\d+),\w+,"([^"]*)"',open(os.path.join(ROOT,'src','data.s'),encoding='utf-8').read())];x=6*s
        for i,w,l in B:
            if peek(a,'tb_compact'): w=7 if i==0 else 34 if l else w-4
            if i==47: bx=int(x+w*s/2)
            x+=w*s
        a.click(bx,peek(a,'tbh')//2);ok(a.edit() is not None and peek(a,'tx_bold')==1,'bold button: the editor stays open')
        a.cmd(48);a.cmd(49);ok(a.edit() is not None and peek(a,'tx_italic')==1 and peek(a,'tx_under')==1,'italic, underline')
        a.settext('Styled 스타일\r\n둘째');n=peek(a,'doclen','<Q');a.enter(1.2);f=save(a,'tx.pdf');b=open(f,'rb').read()
        ok(peek(a,'doclen','<Q')>n and b' 0.2126 1 ' in b and b.count(b' l S\n')==2,'slanted text with a rule under each line')
        check_pdf.load(f);check_pdf.fonts(f);a.cmd(47);a.cmd(48);a.cmd(49);a.kill()
    finally:
        for n in names:
            try: winreg.DeleteValue(key,n)
            except OSError: pass
        for n,v in regs.items(): winreg.SetValueEx(key,n,0,winreg.REG_BINARY,v)

class CDS(C.Structure): _fields_=[('d',C.c_size_t),('n',W.DWORD),('p',C.c_void_p)]
def hand(a,path):
    b=C.create_unicode_buffer(path);c=CDS(0x494E4B,(len(path)+1)*2,C.cast(b,C.c_void_p));u.SendMessageW(a.h,0x4A,0,C.byref(c));time.sleep(1.2)
def test_tabs():
    print('--- tabs');a=App(P('a.pdf'));bh=peek(a,'barh');L=lambda:peek(a,'doclen','<Q');sz=lambda n:os.path.getsize(P(n))
    hand(a,P('ax.pdf'));ok(peek(a,'tab_n')==2 and peek(a,'tab_cur')==1 and peek(a,'barh')>bh and L()==sz('ax.pdf'),'a second file opens in a new tab')
    a.cmd(12);a.drag([(400+a.dx,400),(450+a.dx,430),(500+a.dx,470)]);n=L()
    a.cmd(37,1);ok(peek(a,'tab_cur')==0 and L()==sz('a.pdf') and peek(a,'hist_i')==0,'Ctrl+Tab: the other document, untouched')
    a.cmd(38,1);ok(L()==n and peek(a,'hist_i')==1,'back: the edit is there');a.cmd(20,1);ok(L()==sz('ax.pdf'),'and undo works');a.cmd(21,1)
    e=dict(os.environ);e.pop('INKPDF_NO_HANDOFF');p=subprocess.Popen([EXE,P('many.pdf')],env=e);r=p.wait(10);time.sleep(1.5)
    ok(r==0 and peek(a,'tab_n')==3 and peek(a,'npages')==40,'starting the program again hands the file over')
    s=a.dpi/96;y=(peek(a,'tbh')+peek(a,'barh'))//2;a.click(int(40*s),y,1);ok(peek(a,'tab_cur')==0,'a click on a tab switches')
    w=min(int((peek(a,'clientw')-44*s)/3),int(220*s));a.click(int(6*s)+3*w-int(16*s),y,1)
    ok(peek(a,'tab_n')==2 and peek(a,'tab_cur')==0 and not wins(a),'its x closes it without asking, the open tab stays')
    u.PostMessageW(a.h,0x10,0,0);d=wait_win(a,'INK PDF');ok(d and peek(a,'tab_cur')==1,'closing the window asks for the edited tab')
    u.PostMessageW(d,0x111,2,0);time.sleep(.5);a.alive()
    a.cmd(36,.3);d=wait_win(a,'INK PDF');u.PostMessageW(d,0x111,7,0);time.sleep(1)
    ok(peek(a,'tab_n')==1 and peek(a,'barh')==bh and peek(a,'npages')==3,'Ctrl+W, No: closed, the strip goes')
    open(P('bad.pdf'),'wb').write(b'%PDF-1.4\ngarbage\n%%EOF\n');hand(a,P('bad.pdf'));d=wait_win(a,'INK PDF');u.PostMessageW(d,0x111,2,0);time.sleep(1)
    ok(peek(a,'tab_n')==1 and L()==sz('a.pdf') and peek(a,'npages')==3,'a damaged file: the open tab comes back')
    a.cmd(36,1);ok(peek(a,'npages')==0,'closing the last tab empties the window');a.kill()

class Ext:                        # a viewer the program started by itself
    def __init__(s,h):
        pid=W.DWORD();u.GetWindowThreadProcessId(h,C.byref(pid));s.h=h
        class Pr: pass
        s.p=Pr();s.p.pid=pid.value;s.p._handle=C.windll.kernel32.OpenProcess(0x1F0FFF,0,pid.value);s.p.poll=lambda:None
        r=W.RECT();u.GetClientRect(h,C.byref(r));s.dx=(r.right-1164)//2;s.dpi=u.GetDpiForWindow(h)
    alive=App.alive;post=App.post;xy=App.xy;cmd=App.cmd;drag=App.drag;click=App.click
    def kill(s): C.windll.kernel32.TerminateProcess(C.c_void_p(s.p._handle),1)
def viewers():                    # windows of this build, by process
    r=[]
    def cb(h,l):
        c=C.create_unicode_buffer(64);u.GetClassNameW(W.HWND(h),c,64)
        if c.value=='InkPdfViewer':
            pid=W.DWORD();u.GetWindowThreadProcessId(W.HWND(h),C.byref(pid));k=C.windll.kernel32.OpenProcess(0x1000,0,pid.value)
            b=C.create_unicode_buffer(1040);n=W.DWORD(1040)
            if k and C.windll.kernel32.QueryFullProcessImageNameW(k,0,b,C.byref(n)) and os.path.normcase(b.value)==os.path.normcase(EXE): r.append(W.HWND(h))
            if k: C.windll.kernel32.CloseHandle(k)
        return 1
    u.EnumWindows(C.WINFUNCTYPE(C.c_int,C.c_void_p,C.c_void_p)(cb),0);return r
def wait_new(old,t=8):
    for _ in range(t*10):
        n=[h for h in viewers() if h.value not in old]
        if n: time.sleep(1.5);return Ext(n[0])
        time.sleep(.1)
def test_tabmove():
    print('--- moving tabs');T=lambda:set(glob.glob(os.path.join(tempfile.gettempdir(),'inkpdf-*.pdf')))
    t0=T();a=App(P('a.pdf'));hand(a,P('ax.pdf'));hand(a,P('many.pdf'));others=[]
    try:
        s=a.dpi/96;y=(peek(a,'tbh')+peek(a,'barh'))//2;w=min(int((peek(a,'clientw')-44*s)/3),int(220*s));X=lambda i:int(6*s)+i*w+w//3
        a.drag([(X(2),y),(X(2)-20,y),(X(1),y+5),(X(0),y)]);ok(peek(a,'tab_cur')==0 and peek(a,'npages')==40 and not peek(a,'tab_out'),'a tab dragged along the strip: first now')
        a.cmd(37,1);ok(peek(a,'doclen','<Q')==os.path.getsize(P('a.pdf')),'the others moved up')
        a.drag([(X(1),y),(X(1)+2,y+1)]);ok(peek(a,'tab_cur')==1,'a small move is a click')
        a.cmd(12);a.drag([(400+a.dx,400),(450+a.dx,430),(500+a.dx,470)]);n=peek(a,'doclen','<Q')
        old={h.value for h in viewers()};ch=peek(a,'clienth')
        a.drag([(X(1),y),(X(1)+30,y+60),(X(1)+60,ch//2),(X(1)+80,ch-60)],hold=.3);b=wait_new(old)
        ok(b and peek(a,'tab_n')==2 and not wins(a),'pulled away from the strip: a window of its own, no question')
        if b:
            others.append(b);ok(peek(b,'tab_n')==1 and peek(b,'doclen','<Q')==n and peek(b,'hist_i')!=peek(b,'saved_i'),'the edit went along, still unsaved')
            tt=C.create_unicode_buffer(400);u.GetWindowTextW(b.h,tt,400);ok('a.pdf' in tt.value,'under its own name: '+tt.value)
            r=W.RECT();u.GetWindowRect(b.h,C.byref(r));p=W.POINT(X(1)+80,ch-60);u.ClientToScreen(a.h,C.byref(p));ok(r.left<p.x<r.right and r.top<p.y<r.bottom,'where it was let go')
            ok(T()==t0,'its temporary copy is gone')
        old={h.value for h in viewers()};a.cmd(58,1);c=wait_new(old)
        ok(c and peek(a,'tab_n')==1,'side by side: the open tab moves out')
        if c:
            others.append(c);ra=W.RECT();rc=W.RECT();u.GetWindowRect(a.h,C.byref(ra));u.GetWindowRect(c.h,C.byref(rc))
            ok(ra.right<=rc.left+20 and abs(ra.top-rc.top)<4 and abs((ra.right-ra.left)-(rc.right-rc.left))<4,'left and right halves (%d..%d | %d..%d)'%(ra.left,ra.right,rc.left,rc.right))
            for h in(a.h,c.h): u.SetWindowPos(h,W.HWND(-1),0,0,0,0,0x13)   # nothing else on top where it is let go
            hand(c,P('ax.pdf'));y2=(peek(c,'tbh')+peek(c,'barh'))//2;sc=c.dpi/96;w2=min(int((peek(c,'clientw')-44*sc)/2),int(220*sc))
            p=W.POINT(ra.left+(ra.right-ra.left)//2,ra.top+(ra.bottom-ra.top)//2);u.ScreenToClient(c.h,C.byref(p))
            c.drag([(int(6*sc)+w2+w2//3,y2),(int(6*sc)+w2,y2+80),(p.x,p.y)],hold=.3);time.sleep(1.5)
            for h in(a.h,c.h): u.SetWindowPos(h,W.HWND(-2),0,0,0,0,0x13)
            ok(peek(c,'tab_n')==1 and peek(a,'tab_n')==2 and peek(a,'tab_cur')==1 and peek(a,'doclen','<Q')==os.path.getsize(P('ax.pdf')),'dragged onto another window: it joins its tabs')
        u.PostMessageW(a.h,0x10,0,0);time.sleep(.5)
    finally:
        for o in others: o.kill()
        a.kill()
        for f in T()-t0: os.remove(f)
    for o in [h for h in viewers()]: Ext(o).kill()
    e=dict(os.environ);e.pop('INKPDF_NO_HANDOFF');old={h.value for h in viewers()}
    ps=[subprocess.Popen([EXE,P(n)],env=e) for n in ('a.pdf','ax.pdf','many.pdf')];time.sleep(4)
    v=[h for h in viewers() if h.value not in old];ok(len(v)==1,'three starts at once: one window (%d)'%len(v))
    if v: x=Ext(v[0]);ok(peek(x,'tab_n')==3,'with three tabs')
    for h in v: Ext(h).kill()
    for p_ in ps:
        if p_.poll() is None: p_.kill()

def test_stamp():
    """Leaves the stamps kept in %APPDATA% and HKCU as it found them"""
    print('--- stamp');import winreg,hashlib;from PIL import ImageDraw
    app=os.path.expandvars(r'%APPDATA%\INK PDF');kept=os.path.join(app,'stamp.png');lib=os.path.join(app,'stamps')
    names=('StampBg','StampGray','StampTol','StampSize','Stamps','StampId')
    old=open(kept,'rb').read() if os.path.exists(kept) else None;key=winreg.CreateKey(winreg.HKEY_CURRENT_USER,r'Software\INK PDF');regs={}
    oldlib=os.path.join(tmp,'stamps.bak')
    if os.path.isdir(lib): shutil.copytree(lib,oldlib)
    for n in names:
        try: regs[n]=winreg.QueryValueEx(key,n)
        except OSError: pass
    def files(): return sorted(os.listdir(lib)) if os.path.isdir(lib) else []
    def rec(i):
        v=winreg.QueryValueEx(key,'Stamps')[0];return struct.unpack_from('<4I',v,4+16*i)
    try:
        if old is not None: os.remove(kept)
        if os.path.isdir(lib): shutil.rmtree(lib)
        for n in regs: winreg.DeleteValue(key,n)
        im=Image.new('RGB',(300,300),(247,244,238));d=ImageDraw.Draw(im);d.ellipse((20,20,280,280),outline=(200,30,40),width=18);d.rectangle((110,110,190,190),fill=(200,30,40))
        im.save(P('seal.jpg'),quality=92)
        im=Image.new('RGB',(200,120),(255,255,255));d=ImageDraw.Draw(im);d.rectangle((20,20,180,100),fill=(20,20,20))
        im.save(P('sign.png'))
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
        def px():                 # the first opaque pixel of st_out, as r, g, b
            n=peek(a,'st_w')*peek(a,'st_h');b=C.create_string_buffer(n*4);hp=C.c_void_p(int(a.p._handle))
            C.windll.kernel32.ReadProcessMemory(hp,C.c_void_p(peek(a,'st_out','<Q')),b,n*4,None)
            for i in range(0,n*4,4):
                if b.raw[i+3]==255: return b.raw[i+2],b.raw[i+1],b.raw[i]
        h=dlg();ok(h and peek(a,'st_ok')==1 and peek(a,'st_w')==300,'a dropped picture opens the stamp dialog')
        ok(peek(a,'st_bg')==1 and peek(a,'st_opaque')==0,'background removed: transparent')
        f=files();ok(len(f)==1 and peek(a,'sl_n')==1 and peek(a,'sl_cur')==0,'the picture is saved in the list');orig=hashlib.sha1(open(os.path.join(lib,f[0]),'rb').read()).digest()
        btn=lambda i:W.HWND(u.GetDlgItem(h,i))
        u.SendMessageW(btn(313),0xF5,0,0);ok(peek(a,'st_gray')==1 and peek(a,'st_tone')==1 and rec(0)[3]==1,'greyscale, kept with the saved stamp')
        r,g_,b=px();ok(r==g_==b,'grey pixels')
        u.SendMessageW(btn(314),0xF5,0,0);r,g_,b=px();ok(peek(a,'st_gray')==0 and rec(0)[3]==2 and r>180 and g_<90 and b<100,'red: seal ink (%d,%d,%d)'%(r,g_,b))
        u.SendMessageW(btn(312),0xF5,0,0);r,g_,b=px();ok(rec(0)[3]==0 and r>150 and g_<90,'back to the colours of the picture (%d,%d,%d)'%(r,g_,b))
        ok(hashlib.sha1(open(os.path.join(lib,f[0]),'rb').read()).digest()==orig,'the saved original is unchanged')
        u.PostMessageW(btn(1),0xF5,0,0);time.sleep(1);a.alive()
        ok(peek(a,'mode')==14 and dlg() is None,'stamp mode')
        x=(peek(a,'viewx')+peek(a,'clientw'))//2;y=peek(a,'clienth')//2
        n0=peek(a,'doclen','<Q');a.click(x,y,1.5);n1=peek(a,'doclen','<Q');a.drag([(x+40,y+60),(x+90,y+110),(x+140,y+160)]);time.sleep(1.2);n2=peek(a,'doclen','<Q')
        ok(peek(a,'hist_i')==2 and n1>n0 and 0<n2-n1<2000,'click and drag stamp; the image is shared (%d, %d bytes)'%(n1-n0,n2-n1))
        f=save(a,'stamp.pdf');check_pdf.load(f);b=open(f,'rb').read()
        ok(b.count(b'/Subtype /Image')==2 and b'/SMask' in b and b.count(b' Do\nQ')==2,'one image with a soft mask, drawn twice')
        a.cmd(20,1);a.cmd(20,1);ok(peek(a,'doclen','<Q')==n0,'undo removes them')
        drop(a,['sign.png'],600,400);h=dlg();ok(h and peek(a,'sl_n')==2 and peek(a,'sl_cur')==0 and peek(a,'st_w')==200 and len(files())==2,'a second picture comes first in the list')
        lb=W.HWND(u.GetDlgItem(h,309));ok(u.SendMessageW(lb,0x18B,0,0)==2,'the list shows both')
        u.SendMessageW(lb,0x186,1,0);u.SendMessageW(h,0x111,(1<<16)|309,lb);ok(peek(a,'sl_cur')==1 and peek(a,'st_w')==300 and peek(a,'st_tone')==0,'picking the first one again')
        btn=lambda i:W.HWND(u.GetDlgItem(h,i));u.SendMessageW(btn(313),0xF5,0,0);ok(rec(1)[3]==1 and rec(0)[3]==0,'its colour changes alone')
        a.shot(P('dlg.png'));u.PostMessageW(btn(1),0xF5,0,0);time.sleep(1);a.kill()
        a=App(P('a.pdf'));a.cmd(14,1);ok(peek(a,'mode')==14 and peek(a,'st_ok')==1 and peek(a,'sl_cur')==1 and peek(a,'st_gray')==1 and peek(a,'st_w')==300,'next start: the stamp last used, grey, straight to stamp mode')
        a.cmd(14);h=dlg();u.PostMessageW(W.HWND(u.GetDlgItem(h,311)),0xF5,0,0);time.sleep(.8)
        m=[w for w,t in a.dialog() if '지울까요' in t];ok(m,'delete asks first')
        if m: u.PostMessageW(W.HWND(m[0]),0x111,6,0);time.sleep(.8)
        ok(peek(a,'sl_n')==1 and peek(a,'sl_cur')==0 and peek(a,'st_w')==200 and len(files())==1,'deleted: its file too, the other one is picked')
        u.PostMessageW(W.HWND(u.GetDlgItem(h,2)),0xF5,0,0);time.sleep(.5);a.kill()
        shutil.rmtree(lib);winreg.DeleteValue(key,'Stamps');Image.open(P('sign.png')).save(kept)
        a=App(P('a.pdf'));a.cmd(14,1);ok(peek(a,'sl_n')==1 and peek(a,'st_w')==200 and len(files())==1,'the stamp of an earlier version joins the list');a.kill()
    finally:
        if os.path.exists(kept): os.remove(kept)
        if os.path.isdir(lib): shutil.rmtree(lib)
        if old is not None: open(kept,'wb').write(old)
        if os.path.isdir(oldlib): shutil.copytree(oldlib,lib)
        if old is None and not os.path.isdir(lib) and os.path.isdir(app) and not os.listdir(app): os.rmdir(app)
        for n in names:
            try: winreg.DeleteValue(key,n)
            except OSError: pass
        for n,(v,t) in regs.items(): winreg.SetValueEx(key,n,0,t,v)

import winreg                     # drawing keeps the colours in HKCU: put them back afterwards
_ck=winreg.CreateKey(winreg.HKEY_CURRENT_USER,r'Software\INK PDF');_cn=('PenColors','HiColors','RecentColors','CustomColors');_cv={}
for n in _cn:
    try: _cv[n]=winreg.QueryValueEx(_ck,n)[0]
    except OSError: pass
try:
    test_pan();test_edit('a.pdf');test_edit('ax.pdf');test_panel();test_tree();test_merge();test_bar();test_stamp();test_overview();test_palette();test_tabs();test_tabmove()
finally:
    for n in _cn:
        try: winreg.DeleteValue(_ck,n)
        except OSError: pass
    for n,v in _cv.items(): winreg.SetValueEx(_ck,n,0,winreg.REG_BINARY,v)
shutil.rmtree(tmp,ignore_errors=True)
print('FAILED: %d'%fails if fails else 'all passed');sys.exit(bool(fails))
