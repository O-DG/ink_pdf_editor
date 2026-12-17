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
EXE=os.path.join(ROOT,'build','inkpdf.exe')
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
for l in open(os.path.join(ROOT,'build','inkpdf.map')):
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
    for _ in range(14): a.wheel(-120,1,500,400)
    ok(peek(a,'zoom','<d')<.35,'ctrl+wheel zooms out')
    ok(moved(a,[(500,400),(560,430),(620,460)],hold=.3)==(120,60),'zoomed out: drag moves the page')
    a.kill()

def edit(a,x,y,new,old=None):
    a.post(0x200,0,a.xy(x,y),.2);a.click(x,y)
    ok(a.edit() is not None,'editor opens at %d,%d'%(x,y));got=a.gettext()
    if old is not None: ok(got==old,'shows %r'%got)
    n=peek(a,'doclen','<Q');a.settext(new);a.enter()
    ok(peek(a,'doclen','<Q')>n and not a.dialog(),'commit %r'%new)

def test_edit(name):
    print('---',name);f=P('edit_'+name);shutil.copy(P(name),f);a=App(f);a.cmd(11);n0=peek(a,'doclen','<Q');im0=a.shot()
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
    a=App(f);a.cmd(11);a.click(350,150);ok(a.gettext()=='다시 한글 편집','reopened file shows the edit');a.kill()
test_pan();test_edit('a.pdf');test_edit('ax.pdf')
shutil.rmtree(tmp,ignore_errors=True)
print('FAILED: %d'%fails if fails else 'all passed');sys.exit(bool(fails))
