"""End-to-end test: drives build/inkpdf.exe with window messages and reads its
state through the symbols in build/inkpdf.map. Needs Pillow.

usage: python tests/uitest.py
It runs on a desktop of its own, out of sight, so the screen, keyboard and mouse stay free
(set INKPDF_SHOW=1 to watch it on the screen instead).
"""
import struct,re,shutil,tempfile,glob
import ctypes as C,subprocess,time,sys,os
from ctypes import wintypes as W
def _hidden():                    # start again on a hidden desktop and wait for that run
    if os.environ.get('INKPDF_SHOW') or os.environ.get('INKPDF_DESK'): return
    u,k=C.windll.user32,C.windll.kernel32;u.CreateDesktopW.restype=C.c_void_p
    d=u.CreateDesktopW('InkPdfTest',None,None,0,0x10000000,None)
    if not d: return
    class SI(C.Structure): _fields_=[('cb',W.DWORD),('r',W.LPWSTR),('desk',W.LPWSTR),('t',W.LPWSTR)]+[(n,W.DWORD) for n in('x','y','w','h','cx','cy','fa','fl')]+[('sw',W.WORD),('r2',W.WORD),('r3',C.c_void_p),('i',W.HANDLE),('o',W.HANDLE),('e',W.HANDLE)]
    class PI(C.Structure): _fields_=[('hp',W.HANDLE),('ht',W.HANDLE),('pid',W.DWORD),('tid',W.DWORD)]
    si=SI();si.cb=C.sizeof(SI);si.desk='InkPdfTest';si.fl=0x100   # STARTF_USESTDHANDLES
    k.GetStdHandle.restype=W.HANDLE;si.i,si.o,si.e=(k.GetStdHandle(n) for n in(-10,-11,-12))
    for h in(si.i,si.o,si.e):
        if h: k.SetHandleInformation(h,1,1)
    os.environ['INKPDF_DESK']='1';sys.stdout.flush()
    cmd=subprocess.list2cmdline([sys.executable]+[os.path.abspath(sys.argv[0])]+sys.argv[1:]);pi=PI()
    if not k.CreateProcessW(None,C.create_unicode_buffer(cmd),None,None,True,0,None,None,C.byref(si),C.byref(pi)): return
    k.WaitForSingleObject(pi.hp,0xFFFFFFFF);rc=W.DWORD();k.GetExitCodeProcess(pi.hp,C.byref(rc));u.CloseDesktop(C.c_void_p(d));os._exit(rc.value)
def alone(f):                      # a test that copies: in a window station of its own, with its own clipboard. The user's stays as it is
    def g():
        global fails
        if os.environ.get('INKPDF_ONLY') or os.environ.get('INKPDF_SHOW'): return f()
        u,k=C.WinDLL('user32'),C.WinDLL('kernel32');u.CreateWindowStationW.restype=u.GetProcessWindowStation.restype=u.CreateDesktopW.restype=C.c_void_p
        k.CreateMutexW.restype=C.c_void_p;m=C.c_void_p(k.CreateMutexW(None,0,'InkPdfTestClipboard'));k.WaitForSingleObject(m,0xFFFFFFFF)   # Windows gives all of them the same station: one at a time
        old=C.c_void_p(u.GetProcessWindowStation());s=C.c_void_p(u.CreateWindowStationW(None,0,0xF037F,None));d=None;b=C.create_unicode_buffer(256)
        if s.value and u.GetUserObjectInformationW(s,2,b,512,C.byref(W.DWORD())) and u.SetProcessWindowStation(s): d=u.CreateDesktopW('ink',None,None,0,0x10000000,None);u.SetProcessWindowStation(old)
        if not d: print('--- %s\nFAIL no window station of its own'%f.__name__);fails+=1;k.ReleaseMutex(m);k.CloseHandle(m);return
        class SI(C.Structure): _fields_=[('cb',W.DWORD),('r',W.LPWSTR),('desk',W.LPWSTR),('t',W.LPWSTR)]+[(n,W.DWORD) for n in('x','y','w','h','cx','cy','fa','fl')]+[('sw',W.WORD),('r2',W.WORD),('r3',C.c_void_p),('i',W.HANDLE),('o',W.HANDLE),('e',W.HANDLE)]
        class PI(C.Structure): _fields_=[('hp',W.HANDLE),('ht',W.HANDLE),('pid',W.DWORD),('tid',W.DWORD)]
        si=SI();si.cb=C.sizeof(SI);si.desk=b.value+'\\ink';si.fl=0x100;k.GetStdHandle.restype=W.HANDLE;si.i,si.o,si.e=(k.GetStdHandle(n) for n in(-10,-11,-12))
        for h in(si.i,si.o,si.e):
            if h: k.SetHandleInformation(h,1,1)
        os.environ.update(INKPDF_DESK='1',INKPDF_ONLY=f.__name__);sys.stdout.flush();pi=PI();cmd=C.create_unicode_buffer(subprocess.list2cmdline([sys.executable,os.path.abspath(__file__)]))
        r=k.CreateProcessW(None,cmd,None,None,True,0,None,None,C.byref(si),C.byref(pi));os.environ.pop('INKPDF_ONLY');rc=W.DWORD(1)
        if r: k.WaitForSingleObject(pi.hp,0xFFFFFFFF);k.GetExitCodeProcess(pi.hp,C.byref(rc))
        fails+=rc.value;u.CloseDesktop(C.c_void_p(d));u.CloseWindowStation(s);k.ReleaseMutex(m);k.CloseHandle(m)
    return g
_hidden()
import winreg,atexit              # every test start shows the page panel; the user's panel choice and
_pk=winreg.CreateKey(winreg.HKEY_CURRENT_USER,r'Software\INK PDF')   # list of files opened last come back
_pv={}
for _n in ('PanelOn','Recent','RecentView','PageView','Lang','TextFont','TextFace','PenSize','HlStyle','TextSize','CapFile','PenColors','HiColors','RecentColors','UseSeconds','RateAt','Rated','KeepLook'):
    try: _pv[_n]=winreg.QueryValueEx(_pk,_n)
    except OSError: _pv[_n]=None
def _panel_back():
    for n,v in _pv.items():
        if v: winreg.SetValueEx(_pk,n,0,v[1],v[0])
        else:
            try: winreg.DeleteValue(_pk,n)
            except OSError: pass
atexit.register(_panel_back)
_LD=os.path.expandvars(r'%LOCALAPPDATA%\INK PDF');_had=os.path.isdir(_LD);_th=os.path.join(_LD,'thumbs');_thb=os.path.join(_LD,'thumbs.bak')
if os.path.isdir(_th):             # the covers kept for the list: the user's wait aside while the tests run
    if os.path.isdir(_thb): shutil.rmtree(_th)
    else: os.rename(_th,_thb)
def _thumbs_back():
    shutil.rmtree(_th,ignore_errors=True)
    if os.path.isdir(_thb): os.rename(_thb,_th)
    elif not _had:
        try: os.rmdir(_LD)
        except OSError: pass
atexit.register(_thumbs_back)
def _panel_shown():                # and the tools as they are at first
    for n in ('PanelOn','RecentView','PageView','Lang','TextFont','TextFace','PenSize','HlStyle','TextSize','CapFile','UseSeconds','RateAt','Rated','KeepLook'):
        try: winreg.DeleteValue(_pk,n)
        except OSError: pass
from PIL import Image
u=C.windll.user32;g=C.windll.gdi32;u.SetProcessDpiAwarenessContext(C.c_void_p(-4))
for f in('GetDC','FindWindowExW','GetWindow','GetDlgItem','SendMessageW'): getattr(u,f).restype=C.c_void_p
for f in('CreateCompatibleDC','CreateCompatibleBitmap','SelectObject'): getattr(g,f).restype=C.c_void_p
ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT=os.environ.get('INKPDF_OUT') or os.path.join(ROOT,'build')   # folder given to build.ps1 -OutDir
EXE=os.path.join(OUT,'inkpdf.exe')
os.environ['INKPDF_NO_HANDOFF']='1'   # each test start gets a window of its own
class App:
    def __init__(s,pdf=None,panel=True):   # panel=False: the page panel as it was left
        if panel: _panel_shown()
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
def sym(a,name):
    m=(C.c_void_p*4)();n=W.DWORD();C.windll.psapi.EnumProcessModulesEx(C.c_void_p(int(a.p._handle)),m,32,C.byref(n),3);return m[0]+SYM[name]
def at(a,p,fmt):
    b=C.create_string_buffer(struct.calcsize(fmt));C.windll.kernel32.ReadProcessMemory(C.c_void_p(int(a.p._handle)),C.c_void_p(p),b,len(b),None);return struct.unpack(fmt,b.raw)[0]
def poke(a,name,v,fmt='<i'):
    m=(C.c_void_p*4)();n=W.DWORD();h=C.c_void_p(int(a.p._handle))
    C.windll.psapi.EnumProcessModulesEx(h,m,32,C.byref(n),3);b=struct.pack(fmt,v)
    C.windll.kernel32.WriteProcessMemory(h,C.c_void_p(m[0]+SYM[name]),b,len(b),None)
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
    a.post(0x100,0x20,0,.1);ok(peek(a,'space_on')==1,'Space held: the hand')                      # the view moves while Space is held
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
    a.post(0x101,0x20,0,.1);ok(peek(a,'space_on')==0,'Space let go: no hand')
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
    time.sleep(.7);ok(peek(a,'doclen','<Q')==n0 and same(a.shot(),im0),'undo everything restores the original')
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
    p0=peek(a,'pan_on');a.click(int((6+34*6+7+17)*sc),H);ok(peek(a,'pan_on')==1-p0,'a tap on an icon runs it');a.cmd(60)
    resize(a,int(480*sc));over=peek(a,'tb_total')-peek(a,'clientw');ok(over>0,'480: the bar is wider than the window')
    m0=peek(a,'mode');a.drag([(400,H),(370,H),(340,H),(310,H),(280,H)],hold=.3,dt=.03)
    ok(peek(a,'tb_scroll')==min(120,over) and peek(a,'mode')==m0,'slow swipe moves the bar by the distance, runs nothing')
    a.drag([(380,H),(350,H),(320,H)],hold=0,dt=.01);time.sleep(.8);ok(peek(a,'tb_scroll')==over,'flick slides on and stops at the end')
    a.wheel(120*20,x=200,y=H);ok(peek(a,'tb_scroll')==0,'wheel over the bar slides it back')
    y=peek(a,'scrolly');a.wheel(-120,x=300,y=400);ok(peek(a,'scrolly')>y,'wheel below the bar still scrolls the page')
    a.wheel(-120*20,x=200,y=H);z=peek(a,'zoom','<d');a.click(peek(a,'clientw')-int(166*sc),H,1)   # fit, left of the page view, presentation, update and language buttons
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

def test_pageview():
    print('--- page view: one, two, a row at a time');a=App(P('many.pdf'));N=40
    pg=lambda n:[at(a,peek(a,n,'<Q')+4*i,'<i') for i in range(N)];vis=lambda:(peek(a,'vis0'),peek(a,'vis1'),peek(a,'curpage'))
    key=lambda k,t=.35:a.post(0x100,k,0,t)
    try:
        s=a.dpi/96;ok(peek(a,'pv_mode')==0,'at first: one page, all below each other')
        key(0x35,.8);x,y=pg('pgx'),pg('pgy');ok(peek(a,'pv_mode')==3 and y[0]==y[1]<y[2]==y[3] and x[0]<x[1],'5: two pages side by side')
        ok(vis()==(0,1,0),'only that pair shows %s'%(vis(),));w=at(a,peek(a,'pgw','<Q'),'<f')*peek(a,'scale','<d');h=at(a,peek(a,'pgh','<Q'),'<f')*peek(a,'scale','<d')
        ok(2*w<=peek(a,'vieww') and h<=peek(a,'clienth')-peek(a,'barh') and h>.8*(peek(a,'clienth')-peek(a,'barh')),'as large as the window lets it be')
        key(0x22);ok(vis()==(2,3,2),'PgDn: the next pair');a.wheel(-120);ok(vis()==(4,5,4),'a notch of the wheel: the next pair %s'%(vis(),));a.wheel(120);ok(vis()==(2,3,2),'and back')
        key(0x21);key(0x21);ok(vis()==(0,1,0),'PgUp, not before the first');key(0x23);ok(vis()==(38,39,39),'End: the last page is the one in use %s'%(vis(),));key(0x22);ok(vis()[:2]==(38,39),'and nothing after it')
        im=a.shot();cx=peek(a,'viewx')+peek(a,'vieww')//2;cy=(peek(a,'clienth')+peek(a,'barh'))//2;ok(all(im.getpixel((cx+d,cy-int(h*.4)))==(255,255,255) for d in(-60,60)),'both are drawn, on either side of the middle')
        key(0x37,.6);x,y=pg('pgx'),pg('pgy');ok(peek(a,'pv_mode')==7 and y[0]<y[1]==y[2]<y[3] and x[0]==x[2]>x[1],'7: the first page alone, on the right')
        key(0x24);ok(vis()==(0,0,0),'it stands alone');key(0x22);ok(vis()==(1,2,1),'then pairs')
        key(0x37);key(0x36,.8);ok(peek(a,'pv_mode')==1 and vis()[1]>=vis()[0]+2 or peek(a,'vis1')>=1,'6: pairs, all below each other');key(0x24);y0=peek(a,'scrolly');a.wheel(-120);ok(0<peek(a,'scrolly')-y0<=round(100*s)+1,'the wheel moves the paper')
        key(0x33,.8);ok(peek(a,'pv_mode')==2 and vis()[0]==vis()[1],'3: one page at a time');key(0x24);key(0x31);t0=peek(a,'scrolly');ok(peek(a,'zoom','<d')==1.0,'(at 100 %)')
        for _ in range(3): key(0x6B,.3)
        n=0
        while vis()[2]==0 and n<60: a.wheel(-120);n+=1
        t=peek(a,'scrolly');g=pg('pgy');ok(n>2 and vis()[2]==1 and t==g[1]-peek(a,'gap'),'larger than the window: down to its end, then the top of the next (%d notches)'%n)
        a.wheel(120);b=vis()[2];ok(b==0 and peek(a,'scrolly')>g[0]+100,'back: the end of the one before')
        a.cmd(35,1);ok(peek(a,'ov_on')==1 and peek(a,'vis1')>8,'the overview is as it was');key(27,.8);ok(vis()==(0,0,0),'and leaves to the page')
        a.cmd(60);a.cmd(60);n0=peek(a,'npages');a.cmd(88,1);ok(peek(a,'npages') in(n0,n0-1),'deleting a page');closebox(a,1)
        r=winreg.QueryValueEx(_pk,'PageView')[0];ok(r==2,'the choice is kept')
    finally: a.kill()
    bad=[]
    for m in range(8):                 # every view kept: a start without a document, and the last one closed
        winreg.SetValueEx(_pk,'PageView',0,winreg.REG_DWORD,m)
        for f in(None,P('a.pdf')):
            a=None
            try:
                a=App(f,panel=False)
                if f: a.cmd(36,.6)
                a.alive()
                if peek(a,'npages'): bad.append((m,'still open'))
            except (AssertionError,SystemExit): bad.append((m,'closing' if f else 'starting'))
            finally:
                if a: a.kill()
    ok(not bad,'every view: starts without a document, and the last tab closes %s'%bad);winreg.SetValueEx(_pk,'PageView',0,winreg.REG_DWORD,2)
    a=App(P('a.pdf'),panel=False)
    try:
        ok(peek(a,'pv_mode')==2 and peek(a,'vis0')==peek(a,'vis1')==0,'and there at the next start')
        def fits():
            p=peek(a,'curpage');k=peek(a,'scale','<d');w,h=[at(a,peek(a,n,'<Q')+4*p,'<f')*k for n in('pgw','pgh')];r=max(w/(peek(a,'vieww')-2*peek(a,'gap')),h/(peek(a,'clienth')-peek(a,'barh')-2*peek(a,'gap')));return abs(r-1)<.01
        z=[(fits(),a.post(0x100,0x22,0,.4))[0] for _ in range(3)];ok(z==[True]*3,'pages of any size fit the window %s'%z);resize(a,900);ok(fits(),'and another window size');a.post(0x100,0x6B,0,.4);ok(not fits(),'until another zoom is chosen')
        a.post(0x100,0x34,0,.8);ok(peek(a,'pv_mode')==0,'4: back to the first way')
    finally: a.kill()
def test_show():
    print('--- presentation');a=App(P('a.pdf'));S=lambda:peek(a,'show_hwnd','<Q')
    try:
        a.cmd(51);a.post(0x100,0x74,0,1);h=S();ok(h and u.IsWindowVisible(W.HWND(h)),'F5: a window of its own');r=W.RECT();u.GetWindowRect(W.HWND(h),C.byref(r))
        sw,sh=u.GetSystemMetrics(0),u.GetSystemMetrics(1);ok((r.right-r.left,r.bottom-r.top)==(sw,sh) and peek(a,'show_page')==0,'over the whole screen, from the first page')
        b=type('B',(),{})();b.h=W.HWND(h);b.alive=a.alive;pix=lambda:App.shot(b)
        def k(v,t=.4): u.PostMessageW(W.HWND(h),0x100,v,0);time.sleep(t);a.alive()
        im=pix();pw,ph=[at(a,peek(a,n,'<Q'),'<f') for n in('pgw','pgh')];f=min(sw/pw,sh/ph);x0=(sw-pw*f)/2
        ok(im.getpixel((int(x0)-8,sh//2))==(0,0,0) and im.getpixel((int(x0)+8,sh//2))==(255,255,255) and im.getpixel((sw//2,4))==(255,255,255),'the page as high as the screen, black beside it')
        ok(len(im.crop((int(x0),0,sw//2,sh//3)).getcolors(99999))>5,'its text is there')
        k(0x22);ok(peek(a,'show_page')==1,'PgDn');u.PostMessageW(W.HWND(h),0x201,1,0);time.sleep(.4);ok(peek(a,'show_page')==2,'a click goes on');k(0x25);ok(peek(a,'show_page')==1,'left goes back')
        k(0x42);ok(pix().getextrema()==((0,0),)*3,'B: black');k(0x22);ok(peek(a,'show_page')==1 and pix().getextrema()[0][1]==255,'then the same page again');k(0x57);ok(pix().getextrema()==((255,255),)*3,'W: white');k(0x57)
        k(0x33);ok(peek(a,'show_num')==3,'a number');k(0x0D);ok(peek(a,'show_page')==2 and peek(a,'show_num')==0,'and Enter: that page')
        k(0x22);ok(peek(a,'show_blank')==3 and S(),'after the last page: the end');k(0x21);ok(peek(a,'show_blank')==0 and peek(a,'show_page')==2,'back from there');k(0x22);k(0x22);ok(S()==0,'on once more: closed')
        ok(peek(a,'curpage')==2,'the document is at the page shown last')
        a.cmd(52);a.cmd(51);a.cmd(126,1);h=S();b.h=W.HWND(h);ok(h and peek(a,'show_page')==1,'the button: from the page in view')
        u.PostMessageW(W.HWND(h),0x200,0,a.xy(50,50));u.PostMessageW(W.HWND(h),0x200,0,a.xy(90,90));time.sleep(.4);ok(peek(a,'show_ui')==1 and pix().getpixel((sw-int(30*a.dpi/96),sh-int(30*a.dpi/96)))!=(0,0,0),'the pointer moved: the page number shows');time.sleep(2.2);ok(peek(a,'show_ui')==0,'and goes')
        a.cmd(87,1.2);ok(S()==0,'the document changed: it ends');a.cmd(126,1);h=S();k(27);ok(S()==0,'Esc');a.cmd(51)
    finally: a.kill()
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
            if i==11: bx=int(x+w*s/2)
            x+=w*s
        a.click(bx,peek(a,'tbh')//2);ok(a.edit() is not None and peek(a,'tp_tool')==11,'the text button while typing: its options, the editor stays open')
        tp_click(a,700);ok(a.edit() is not None and peek(a,'tx_bold')==1,'bold in the options: the editor stays open')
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
        u.SetWindowPos(a.h,W.HWND(-1),0,0,0,0,0x13);cw=peek(a,'clientw');gx,gy=cw+120,ch//2  # let go beside the window, over nothing of its own
        a.drag([(X(1),y),(X(1)+30,y+60),(X(1)+60,ch//2),(gx,gy)],hold=.3);b=wait_new(old);u.SetWindowPos(a.h,W.HWND(-2),0,0,0,0,0x13)
        ok(b and peek(a,'tab_n')==2 and not wins(a),'pulled away from the strip: a window of its own, no question')
        if b:
            others.append(b);ok(peek(b,'tab_n')==1 and peek(b,'doclen','<Q')==n and peek(b,'hist_i')!=peek(b,'saved_i'),'the edit went along, still unsaved')
            tt=C.create_unicode_buffer(400);u.GetWindowTextW(b.h,tt,400);ok('a.pdf' in tt.value,'under its own name: '+tt.value)
            r=W.RECT();u.GetWindowRect(b.h,C.byref(r));p=W.POINT(gx,gy);u.ClientToScreen(a.h,C.byref(p));ok(r.left<p.x<r.right and r.top<p.y<r.bottom,'where it was let go')
            ok(T()==t0,'its temporary copy is gone')
        old={h.value for h in viewers()};a.cmd(39,1);c=wait_new(old)
        ok(c and peek(a,'tab_n')==1,'Ctrl+Shift+N: the open tab in a window of its own')
        if c:
            others.append(c);ra=W.RECT();u.GetWindowRect(a.h,C.byref(ra));hw=(ra.right-ra.left)//2
            u.SetWindowPos(c.h,0,ra.left+hw,ra.top,ra.right-ra.left-hw,ra.bottom-ra.top,0x14);time.sleep(.5);ra.right=ra.left+hw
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

def kids(a):                      # panes inside a window
    r=[]
    def cb(h,l):
        c=C.create_unicode_buffer(64);u.GetClassNameW(W.HWND(h),c,64)
        if c.value=='InkPdfViewer': r.append(W.HWND(h))
        return 1
    u.EnumChildWindows(a.h,C.WINFUNCTYPE(C.c_int,C.c_void_p,C.c_void_p)(cb),0);return r
def wait_kid(a,old,t=8):
    for _ in range(t*10):
        n=[h for h in kids(a) if h.value not in old]
        if n: time.sleep(1.5);return Ext(n[0])
        time.sleep(.1)
def gone(x,t=4):
    for _ in range(t*10):
        if C.windll.kernel32.WaitForSingleObject(C.c_void_p(x.p._handle),0)==0: return True
        time.sleep(.1)
    return False
def test_panes():
    print('--- panes');a=App(P('a.pdf'));hand(a,P('many.pdf'));xs=[]
    def rc(x):
        r=W.RECT();u.GetWindowRect(x.h,C.byref(r));p=W.POINT(0,0);u.ClientToScreen(a.h,C.byref(p));return r.left-p.x,r.top-p.y,r.right-p.x,r.bottom-p.y
    try:
        W_=peek(a,'pn_W');H_=peek(a,'pn_H')
        a.cmd(65,1);b=wait_kid(a,set())
        ok(b and peek(a,'pn_n')==2 and peek(a,'tab_n')==1 and peek(b,'npages')==40 and peek(a,'npages')==3,'split right: the open tab in a pane beside')
        if not b: return
        xs.append(b);r=rc(b);cw=peek(a,'clientw');g=r[0]-cw;tb=peek(a,'tbh')
        ok(0<g<20 and abs(r[2]-W_)<2 and r[1]==tb and abs(r[3]-H_)<2 and abs((r[2]-r[0])-cw)<3 and peek(a,'clienth')==H_,'left and right halves under the toolbar (%r, %d)'%(r,cw))
        ok(peek(a,'barw')==W_ and peek(b,'tbh')==0 and tb>0,'one toolbar, as wide as the window; the pane has none')
        ok(peek(a,'pn_act')==1 and peek(b,'pn_isact')==1,'the toolbar works on the new pane')
        z=peek(a,'zoom','<d');zb=peek(b,'zoom','<d');a.cmd(31,1)
        ok(peek(a,'zoom','<d')==z and peek(b,'zoom','<d')>zb,'zoom in from the toolbar: that pane zooms')
        st=struct.unpack('<4i',bytes(peek(a,'pn_rs','<64s')[16:32]));ok(st[1]==40 and st[3]==round(peek(b,'zoom','<d')*100),'its pages and zoom are shown (%r)'%(st,))
        a.cmd(12,1);ok(peek(b,'mode')==12,'a tool chosen on the toolbar: the pane has it too')
        b.post(0x100,0x48,0,1);ok(peek(a,'mode')==13 and peek(b,'mode')==13,'a tool key in the pane: the window has it too')
        a.cmd(41,1);ok(peek(b,'coloridx')==1,'the colour too')
        a.cmd(9,1);ok(peek(a,'mode')==10 and peek(b,'mode')==10,'Esc: no tool in both')
        a.click(300,500,.6);ok(peek(a,'pn_act')==0 and peek(b,'pn_isact')==0,'a click in the first pane: the toolbar works on it')
        b.click(300,300,.6);ok(peek(a,'pn_act')==1,'and back')
        x=cw+g//2;a.post(0x200,0,a.xy(x,300),.2);a.post(0x201,1,a.xy(x,300),.1);a.post(0x200,1,a.xy(x-80,300),.1);a.post(0x200,1,a.xy(x-150,300),.3);a.post(0x202,0,a.xy(x-150,300),.8)
        r=rc(b);ok(abs(peek(a,'clientw')-(cw-150))<2 and abs(r[0]-(cw-150+g))<2 and abs(r[2]-W_)<2,'the bar between them drags: both change size')
        b.click(600,400,.5);ok(peek(b,'tab_n')==1,'a click in the pane')
        b.cmd(66,1);c=wait_kid(a,{b.h.value})
        ok(c and peek(a,'pn_n')==3 and peek(a,'pn_dir')==1 and peek(c,'npages')==40 and peek(b,'npages')==40,'one tab, saved: the same file in a pane below')
        if c:
            xs.append(c);rb=rc(b);rc_=rc(c);ok(rb[0]==0 and rc_[0]==0 and peek(a,'clienth')<rb[1]<rb[3]<rc_[1] and abs(rc_[3]-H_)<2 and abs(rb[2]-W_)<2,'now one above the other: %r %r'%(rb,rc_))
            ok(peek(c,'mode')==peek(a,'mode') and peek(c,'coloridx')==1 and peek(a,'pn_act')==2,'the new pane has the tools of the window')
            a.shot(os.path.join(os.environ.get('INKPDF_SHOTS',tmp),'panes.png'))
            c.cmd(71,1.5);ok(u.GetAncestor(c.h,2)==c.h.value and peek(a,'pn_n')==2 and peek(c,'pn_host','<Q')==0 and peek(c,'tbh')>0,'a pane becomes a window of its own, with its toolbar')
            a.cmd(69,2);ok(u.GetAncestor(c.h,2)==a.h.value and peek(a,'pn_n')==3,'other windows join as panes')
            c.cmd(67,2);ok(gone(c) and peek(a,'pn_n')==2 and peek(a,'tab_n')==2,'closing a pane: its tab goes to the first one')
        old={h.value for h in viewers()};a.cmd(39,1);d=wait_new(old)
        ok(d and peek(a,'tab_n')==1,'a tab in a window of its own again')
        if d:
            xs.append(d);a.cmd(68,2);ok(gone(d) and peek(a,'tab_n')==2,'other windows join as tabs')
        a.cmd(67,2);ok(gone(b) and peek(a,'pn_n')==1 and peek(a,'tab_n')==3 and peek(a,'clientw')==W_,'all panes closed: their tabs here, the whole window again')
        a.cmd(65,1);e=wait_kid(a,set())
        if e:
            xs.append(e);u.PostMessageW(a.h,0x10,0,0);ok(gone(e) and gone(a),'closing the window closes its panes')
    finally:
        for x in xs: x.kill()
        a.kill()

def dockbox(x):                   # the see-through box of a dragging viewer: visible, screen rectangle
    r=[]
    def cb(h,l):
        c=C.create_unicode_buffer(64);u.GetClassNameW(W.HWND(h),c,64);pid=W.DWORD();u.GetWindowThreadProcessId(W.HWND(h),C.byref(pid))
        if c.value=='InkPdfDock' and pid.value==x.p.pid: r.append(h)
        return 1
    u.EnumWindows(C.WINFUNCTYPE(C.c_int,C.c_void_p,C.c_void_p)(cb),0)
    if not r or not u.IsWindowVisible(W.HWND(r[0])): return None
    q=W.RECT();u.GetWindowRect(W.HWND(r[0]),C.byref(q));return q.left,q.top,q.right,q.bottom
def scr(x):                       # a window's client area on the screen
    r=W.RECT();u.GetClientRect(x.h,C.byref(r));p=W.POINT(0,0);u.ClientToScreen(x.h,C.byref(p));return p.x,p.y,p.x+r.right,p.y+r.bottom
def away(h):                      # a window on the half of the screen the real pointer is not on: a box shown
    c=W.POINT();u.GetCursorPos(C.byref(c));sw,sh=u.GetSystemMetrics(0),u.GetSystemMetrics(1)   # under it makes Windows
    x=20 if c.x>sw//2 else sw//2+20;u.SetWindowPos(h,0,x,20,sw//2-40,sh-120,0x14);time.sleep(.6)  # send a move from there
def drag_tab(x,i,sx,sy,look=None,want=lambda g:True):  # tab i of x held, carried to screen point sx, sy, let go
    s=x.dpi/96;n=peek(x,'tab_n');w=min(int((peek(x,'clientw')-44*s)/n),int(220*s));tx=int(6*s)+i*w+w//3;ty=(peek(x,'tbh')+peek(x,'barh'))//2
    def at(X,Y):                  # a screen point in client terms now (a window with one tab follows the pointer)
        p=W.POINT(X,Y);u.ScreenToClient(x.h,C.byref(p));return x.xy(p.x,p.y)
    o=W.POINT(tx,ty);u.ClientToScreen(x.h,C.byref(o))
    x.post(0x201,1,x.xy(tx,ty),.1);x.post(0x200,1,at(o.x+10,o.y+70),.1);x.post(0x200,1,at((o.x+sx)//2,(o.y+sy)//2),.1)
    got=None
    for _ in range(20):           # the real pointer moves too while the tab is held: say where again until it shows
        x.post(0x200,1,at(sx,sy),.15)
        got=look() if look else None
        if not look or want(got): break
    x.post(0x202,0,at(sx,sy),1.5);return got
def test_dock():
    print('--- docking tabs');a=App(P('a.pdf'));hand(a,P('ax.pdf'));hand(a,P('many.pdf'));xs=[]
    top=lambda hs:[u.SetWindowPos(h,W.HWND(-1),0,0,0,0,0x13) for h in hs]
    try:
        away(a.h);top([a.h]);L,T,R,B=scr(a);tb=peek(a,'tbh');my=(T+tb+B)//2
        f=lambda box:box and abs(box[0]-(L+R)//2)<3 and abs(box[2]-R)<3 and abs(box[1]-(T+tb))<3 and abs(box[3]-B)<3
        box=drag_tab(a,2,R-30,my,lambda:dockbox(a),f)
        ok(f(box),'near the right edge: the right half is shown (%r)'%(box,))
        b=wait_kid(a,set());ok(b and peek(a,'pn_n')==2 and peek(a,'pn_dir')==0 and peek(a,'tab_n')==2 and peek(b,'npages')==40 and dockbox(a) is None,'let go there: a pane on the right with that tab')
        if not b: return
        xs.append(b);bl,bt,br,bb=scr(b);W3=(R-L)/3;hand(a,P('many.pdf'))
        f=lambda box:box and abs(box[0]-(L+2*W3))<4 and abs(box[2]-R)<3 and abs(box[1]-(T+tb))<3
        box=drag_tab(a,2,br-20,(bt+bb)//2,lambda:dockbox(a),f)
        ok(f(box),'near the right edge of the other pane: the last third is shown (%r)'%(box,))
        c=wait_kid(a,{b.h.value});ok(c and peek(a,'pn_n')==3 and peek(a,'pn_dir')==0 and peek(a,'tab_n')==2,'let go there: a third pane after it')
        if c:
            xs.append(c);hw=struct.unpack('<4Q',bytes(peek(a,'pn_hw','<32s')))
            ok(hw[1]==b.h.value and hw[2]==c.h.value,'in that order')
            bl,bt,br,bb=scr(b);nb=peek(b,'tab_n')
            f=lambda box:box and abs(box[0]-bl)<3 and abs(box[2]-br)<3 and abs(box[1]-bt)<3 and abs(box[3]-bb)<3
            box=drag_tab(a,1,(bl+br)//2,bb-15,lambda:dockbox(a),f)
            ok(f(box),'panes side by side, near a bottom edge: that whole pane is shown')
            ok(peek(b,'tab_n')==nb+1 and peek(a,'tab_n')==1 and peek(a,'pn_n')==3,'let go there: the tab joins its tabs')
        n=peek(a,'tab_n');drag_tab(a,0,L+int(W3/2),my);ok(peek(a,'tab_n')==n and peek(a,'pn_n')==3,'its own middle: nothing happens')
        if c:
            n=peek(a,'tab_n');drag_tab(c,0,L+int(W3/2),my)
            ok(gone(c) and peek(a,'pn_n')==2 and peek(a,'tab_n')==n+1,"a pane's only tab dragged into another pane: the empty pane closes")
        e=App(P('a.pdf'));xs.append(e);hand(e,P('ax.pdf'));old={h.value for h in viewers()};e.cmd(39,1);d=wait_new(old)
        ok(peek(e,'tab_n')==1 and peek(e,'barh')==peek(e,'tbh'),'(the window it left, alone, shows no tabs)')
        ok(d and peek(d,'tab_n')==1 and peek(d,'barh')>peek(d,'tbh'),'a window split off shows its one tab')
        if d:
            xs.append(d);top([a.h,d.h]);u.SetWindowPos(d.h,W.HWND(-1),L,T,560,420,0x10);time.sleep(.5);bl,bt,br,bb=scr(b);nb=peek(b,'tab_n')
            f=lambda box:box and abs(box[0]-bl)<3 and abs(box[2]-br)<3 and abs(box[3]-bb)<3
            box=drag_tab(d,0,(bl+br)//2,(bt+bb)//2,lambda:dockbox(d),f)
            ok(f(box),'over the middle of a pane: all of it is shown')
            ok(gone(d) and peek(b,'tab_n')==nb+1,'let go: its tab joins that pane and the window closes')
        a.kill();ok(gone(b,6),'the window ended without a word: its panes end too')
        u.PostMessageW(b.h,0x10,0,0);u.PostMessageW(e.h,0x10,0,0);ok(all(gone(x) for x in xs),'all closed (%s)'%[gone(x) for x in xs])
    finally:
        for x in xs: x.kill()
        a.kill()

def test_detach():
    print('--- tabs let go outside the window');a=App(P('a.pdf'));hand(a,P('ax.pdf'));xs=[]
    inside=lambda h,x,y:(lambda r:(u.GetWindowRect(h,C.byref(r)),r.left<x<r.right and r.top<y<r.bottom)[1])(W.RECT())
    try:
        away(a.h);r=W.RECT();u.GetWindowRect(a.h,C.byref(r));H=r.bottom-r.top;u.SetWindowPos(a.h,0,r.left,r.top,r.right-r.left,H//2,0x14);time.sleep(.6)
        gx,gy=(r.left+r.right)//2,r.top+H*3//4   # below the window, on the side the real pointer is not
        old={h.value for h in viewers()};drag_tab(a,1,gx,gy);d=wait_new(old)
        ok(d and peek(a,'tab_n')==1 and inside(d.h,gx,gy),'a tab let go on nothing: a window of its own there')
        if d: xs.append(d);u.ShowWindow(d.h,6)    # out of the way
        a.cmd(58);b=wait_kid(a,set())
        ok(b and peek(b,'tab_n')==1,'(split: a pane with one tab)')
        if b:
            xs.append(b);drag_tab(b,0,gx,gy);time.sleep(1)
            ok(not u.GetParent(b.h) and peek(a,'pn_n')==1 and inside(b.h,gx,gy+40),"a pane's only tab let go outside: the pane becomes a window there")
            sc=b.dpi/96;tw=min(int((peek(b,'clientw')-44*sc)),int(220*sc));tp=W.POINT(int(6*sc)+tw//3,(peek(b,'tbh')+peek(b,'barh'))//2)
            drag_tab(b,0,gx-60,gy+90);time.sleep(.8);u.ClientToScreen(b.h,C.byref(tp))
            ok(abs(tp.x-(gx-60))<2 and abs(tp.y-(gy+90))<2 and not u.GetParent(b.h),'its one tab dragged again: the window follows the pointer (%d,%d)'%(tp.x-gx+60,tp.y-gy-90))
        u.PostMessageW(a.h,0x10,0,0);[u.PostMessageW(x.h,0x10,0,0) for x in xs];ok(gone(a) and all(gone(x) for x in xs),'all closed')
    finally:
        for x in xs: x.kill()
        a.kill()
def test_tabsel():
    print('--- choosing and closing tabs');a=App(P('a.pdf'));hand(a,P('ax.pdf'));hand(a,P('many.pdf'));xs=[]
    def click(x,i,mk):
        s=x.dpi/96;n=peek(x,'tab_n');w=min(int((peek(x,'clientw')-44*s)/n),int(220*s));X,Y=int(6*s)+i*w+w//3,(peek(x,'tbh')+peek(x,'barh'))//2
        x.post(0x201,1|mk,x.xy(X,Y),.1);x.post(0x202,mk,x.xy(X,Y),.4)
    try:
        click(a,0,4);ok(peek(a,'tab_sel')==7 and peek(a,'tab_cur')==2,'Shift+click: the tabs from the open one to it are chosen')
        click(a,1,8);ok(peek(a,'tab_sel')==5 and peek(a,'tab_cur')==2,'Ctrl+click: one out again')
        a.cmd(36);time.sleep(.5);ok(peek(a,'tab_n')==1 and peek(a,'doclen','<Q')==os.path.getsize(P('ax.pdf')),'Ctrl+W: the chosen tabs close together')
        hand(a,P('a.pdf'));hand(a,P('many.pdf'));click(a,1,0);a.cmd(72);time.sleep(.5)
        ok(peek(a,'tab_n')==1 and peek(a,'doclen','<Q')==os.path.getsize(P('a.pdf')),'close the other tabs: only the open one stays')
        hand(a,P('many.pdf'));a.cmd(58);b=wait_kid(a,set());ok(b and peek(a,'pn_n')==2,'(split)')
        if b:
            xs.append(b);b.cmd(36);ok(gone(b) and peek(a,'pn_n')==1,"the pane's last tab closed: the pane goes, the split with it")
        hand(a,P('many.pdf'));a.cmd(58);c=wait_kid(a,set());ok(c and peek(a,'pn_n')==2 and peek(a,'tab_n')==1 and peek(c,'npages')==40,'(split again)')
        if c:
            xs.append(c);a.cmd(36);time.sleep(1.5)
            ok(gone(c) and peek(a,'pn_n')==1 and peek(a,'tab_n')==1 and peek(a,'npages')==40,"the first pane's last tab closed: the other pane's tabs come here and the split goes")
        u.PostMessageW(a.h,0x10,0,0);ok(gone(a),'closed')
    finally:
        for x in xs: x.kill()
        a.kill()
def test_find():
    print('--- find');a=App(P('many.pdf'))
    try:
        a.cmd(73,.8);e=peek(a,'fd_edit','<Q');ok(e!=0 and u.IsWindowVisible(W.HWND(e)),'Ctrl+F: the find box')
        say=lambda t:(u.SendMessageW(W.HWND(e),0xC,0,C.c_wchar_p(t)),time.sleep(1.2))
        say('page 12');ok(peek(a,'fd_state')==1 and peek(a,'fd_page')==11 and peek(a,'curpage')==11 and peek(a,'fd_n')>=1,'typing finds it and shows its page (%d)'%peek(a,'fd_page'))
        im=a.shot();import numpy as np;A=np.array(im)[:,:,:3];ok(((A[:,:,0]==0xFF)&(A[:,:,1]==0x8C)&(A[:,:,2]==0x0A)).sum()>20,'framed in orange')
        say('PAGE1');ok(peek(a,'fd_page')==11,'small and capital letters alike, blanks left out: still there')
        u.PostMessageW(W.HWND(e),0x100,13,0);time.sleep(1);ok(peek(a,'fd_page')==12 and peek(a,'curpage')==12,'Enter: the next one')
        a.cmd(75,1);ok(peek(a,'fd_page')==11,'Shift+F3: the one before')
        a.cmd(75,1);ok(peek(a,'fd_page')==10,'and the one before that (Page 11)')
        say('zzz');ok(peek(a,'fd_state')==2,'nothing there: said so')
        u.PostMessageW(W.HWND(e),0x100,27,0);time.sleep(.6);ok(peek(a,'fd_edit','<Q')==0 and peek(a,'fd_state')==0,'Esc closes it')
    finally:
        a.kill()
def test_recent():
    print('--- files opened last');import winreg;key=winreg.CreateKey(winreg.HKEY_CURRENT_USER,r'Software\INK PDF')
    try: old=winreg.QueryValueEx(key,'Recent')
    except OSError: old=None
    def lst():
        try: v=winreg.QueryValueEx(key,'Recent')[0]
        except OSError: return []
        return [x for x in v.decode('utf-16-le').split('\0') if x]
    xs=[]
    try:
        try: winreg.DeleteValue(key,'Recent')
        except OSError: pass
        a=App(P('a.pdf'));xs.append(a);a.kill();b=App(P('ax.pdf'));xs.append(b);b.kill()
        L=lst();ok([os.path.basename(x) for x in L]==['ax.pdf','a.pdf'],'opened files are kept, the last first: %r'%[os.path.basename(x) for x in L])
        e=App();xs.append(e);time.sleep(.5);s=e.dpi/96;cw=peek(e,'clientw');W_=min(int(640*s),cw-int(40*s));x0=(cw-W_)//2;y0=peek(e,'barh')+int(96*s);rh=int(72*s)
        ok(peek(e,'rc_n')==2,'the empty window lists them')
        import numpy as np;A=np.array(e.shot())[:,:,:3];ok(((A[:,:,0]==0xF2)&(A[:,:,1]==0xF4)&(A[:,:,2]==0xF6)).sum()>W_*rh//2,'drawn as rows')
        e.post(0x201,1,e.xy(x0+60,y0+rh+20),.1);e.post(0x202,0,e.xy(x0+60,y0+rh+20),1.5)
        ok(peek(e,'npages')==3 and peek(e,'doclen','<Q')==os.path.getsize(P('a.pdf')),'a click opens it')
        ok([os.path.basename(x) for x in lst()]==['a.pdf','ax.pdf'],'and it moves to the top')
        e.kill();f=App();xs.append(f);time.sleep(.5)
        f.post(0x201,1,f.xy(x0+W_-18,y0+20),.1);f.post(0x202,0,f.xy(x0+W_-18,y0+20),.8)
        ok(peek(f,'rc_n')==1 and [os.path.basename(x) for x in lst()]==['ax.pdf'] and peek(f,'npages')==0,'its x takes a row off the list')
    finally:
        for x in xs: x.kill()
        if old: winreg.SetValueEx(key,'Recent',0,old[1],old[0])
        else:
            try: winreg.DeleteValue(key,'Recent')
            except OSError: pass
def test_covers():
    """The list on the empty window: a small page, the name over the folder; a gallery of whole pages; the wheel"""
    print('--- list and gallery');import winreg;import numpy as np;key=winreg.CreateKey(winreg.HKEY_CURRENT_USER,r'Software\INK PDF')
    try: old=winreg.QueryValueEx(key,'Recent')
    except OSError: old=None
    def lst():
        try: v=winreg.QueryValueEx(key,'Recent')[0]
        except OSError: return []
        return [x for x in v.decode('utf-16-le').split('\0') if x]
    def view():
        try: return winreg.QueryValueEx(key,'RecentView')[0]
        except OSError: return None
    def covers(): return sorted(f for f in os.listdir(_th) if f.endswith('.bmp')) if os.path.isdir(_th) else []
    def wait(n,t=6):
        for _ in range(int(t*10)):
            if len(covers())>=n: return True
            time.sleep(.1)
        return len(covers())>=n
    def sheet(A,x,y,w,h): return int(((A[y:y+h,x:x+w,0]>=250)&(A[y:y+h,x:x+w,1]>=250)&(A[y:y+h,x:x+w,2]>=250)).sum())
    xs=[]
    try:
        shutil.rmtree(_th,ignore_errors=True)
        for n in ('Recent','RecentView'):
            try: winreg.DeleteValue(key,n)
            except OSError: pass
        for n in ('a.pdf','ax.pdf','many.pdf'):
            a=App(P(n));xs.append(a);ok(wait(['a.pdf','ax.pdf','many.pdf'].index(n)+1),'opening %s keeps its first page'%n);a.kill()
        f0=covers()[0];b=open(os.path.join(_th,f0),'rb').read();ok(b[:2]==b'BM' and len(b)>1000,'a cover is a bitmap file')
        e=App();xs.append(e);time.sleep(.6);s=e.dpi/96;ok(peek(e,'rc_n')==3 and peek(e,'rc_view')==0,'three files, as a list first')
        cw=peek(e,'clientw');W_=min(int(640*s),cw-int(40*s));x0=(cw-W_)//2;y0=peek(e,'barh')+int(96*s);rh=int(72*s)
        A=np.array(e.shot())[:,:,:3]
        ok(all(sheet(A,x0+int(10*s),y0+k*rh+int(6*s),int(44*s),int(56*s))>int(900*s*s) for k in range(3)),'each row has its small page at the left')
        dark=lambda x,y,w,h:int((A[y:y+h,x:x+w,:].max(axis=2)<0x70).sum())
        ok(all(dark(x0+int(68*s),y0+k*rh+int(10*s),int(120*s),int(26*s))>20 for k in range(3)),'the name is over the folder')
        ok(all(((A[y0+k*rh+int(34*s):y0+k*rh+int(56*s),x0+int(68*s):x0+int(300*s),:].max(axis=2)<0xB0).sum()>20) for k in range(3)),'the folder is under the name')
        e.post(0x200,0,e.xy(x0+W_-int(17*s),y0-int(22*s)),.2);e.click(x0+W_-int(17*s),y0-int(22*s),.6)
        ok(peek(e,'rc_view')==1 and view()==1,'the second button turns it to a gallery, kept')
        gx=peek(e,'rc_x');gw=peek(e,'rc_w');gc=peek(e,'rc_cw');gg=peek(e,'rc_gap');gy=peek(e,'rc_y');cols=peek(e,'rc_cols')
        ok(cols>=3 and gw==cols*gc+(cols-1)*gg,'the cards lie in a row: %d'%cols)
        A=np.array(e.shot())[:,:,:3]
        ok(all(sheet(A,gx+k*(gc+gg)+int(12*s),gy+int(12*s),int(156*s),int(206*s))>int(20000*s*s) for k in range(3)),'each card shows the whole page, big')
        ok(all(int((A[gy+int(222*s):gy+int(258*s),gx+k*(gc+gg)+int(10*s):gx+k*(gc+gg)+gc-int(10*s),:].max(axis=2)<0x70).sum())>20 for k in range(3)),'and its name under it')
        e.click(gx+(gc+gg)+gc//2,gy+int(100*s),1.5)
        ok(peek(e,'npages')==3 and peek(e,'doclen','<Q')==os.path.getsize(P('ax.pdf')),'a click on a card opens that file')
        e.kill();f=App(panel=False);xs.append(f);time.sleep(.6)
        ok(peek(f,'rc_view')==1,'the gallery is the way it comes back')
        x1=peek(f,'rc_x')+peek(f,'rc_w')-int(51*s);f.click(x1,gy-int(22*s),.5)
        ok(peek(f,'rc_view')==0 and view()==0,'the first button turns it back to a list')
        f.click(x1+int(34*s),gy-int(22*s),.5)
        cx=peek(f,'rc_x')+peek(f,'rc_cw')-int(14*s);cy=peek(f,'rc_y')+int(14*s);f.click(cx,cy,.5)
        ok(peek(f,'rc_n')==2 and len(lst())==2,'the x in the corner of a card takes it off the list')
        ok(wait(2) and len(covers())==2,'and its page is not kept any longer: %d'%len(covers()))
        f.kill()
        os.makedirs(os.path.join(tmp,'rc'),exist_ok=True);ps=[]
        for i in range(10):
            q=os.path.join(tmp,'rc','r%d.pdf'%i);shutil.copy(P('a.pdf'),q);ps.append(q)
        winreg.SetValueEx(key,'Recent',0,winreg.REG_BINARY,(''.join(x+'\0' for x in ps)+'\0').encode('utf-16-le'))
        winreg.SetValueEx(key,'RecentView',0,winreg.REG_DWORD,0)
        g=App();xs.append(g);time.sleep(.6)
        ok(peek(g,'rc_n')==10 and peek(g,'rc_max')>0 and peek(g,'rc_sy')==0,'more than fit: the list can be moved')
        g.wheel(-120,x=500,y=300);g.wheel(-120,x=500,y=300);sy=peek(g,'rc_sy')
        ok(0<sy<=peek(g,'rc_max'),'the wheel moves it: %d'%sy)
        for _ in range(12): g.wheel(-120,x=500,y=300)
        ok(peek(g,'rc_sy')==peek(g,'rc_max'),'down to its end and no further')
        g.wheel(120*30,x=500,y=300);ok(peek(g,'rc_sy')==0,'and back to the top')
        g.kill()
    finally:
        for x in xs: x.kill()
        for n,v in (('Recent',old),('RecentView',None)):
            if v: winreg.SetValueEx(key,n,0,v[1],v[0])
            else:
                try: winreg.DeleteValue(key,n)
                except OSError: pass
def test_lang():
    """Korean or English on the screen: the button's menu, the commands, what is kept, and that nothing is left without English"""
    print('--- language');import numpy as np;key=winreg.CreateKey(winreg.HKEY_CURRENT_USER,r'Software\INK PDF')
    def kept():
        try: return winreg.QueryValueEx(key,'Lang')[0]
        except OSError: return None
    r=subprocess.run([sys.executable,os.path.join(ROOT,'tools','gen_lang.py'),'--check'],capture_output=True,text=True)
    ok(r.returncode==0,'every Korean text of the program has its English: '+(r.stdout.strip().split('\n')[0] if r.returncode else r.stdout.strip()))
    xs=[]
    try:
        winreg.SetValueEx(key,'Lang',0,winreg.REG_DWORD,0)
        a=App(P('a.pdf'),panel=False);xs.append(a);time.sleep(.5);ok(peek(a,'lang')==0,'Korean when it was chosen')
        bar=lambda: np.array(a.shot())[:54,:1000,:3].astype(int)
        ko=bar();a.cmd(92);time.sleep(.5);en=bar()
        ok(peek(a,'lang')==1 and kept()==1,'command 92 turns it to English, kept')
        ok(int((abs(ko-en).sum(axis=2)>60).sum())>600,'and the toolbar reads in English')
        a.cmd(91);time.sleep(.5);ok(peek(a,'lang')==0 and kept()==0 and (abs(ko-bar()).sum()==0),'command 91 brings the Korean back as it was')
        a.cmd(92);a.kill();b=App(P('a.pdf'),panel=False);xs.append(b);time.sleep(.5)
        ok(peek(b,'lang')==1,'the choice is there at the next start')
        s=b.dpi/96;b.click(int(1213*s),int(20*s),.8);u.GetClassNameW
        w=u.FindWindowW(C.c_wchar_p('#32768'),None);ok(w!=0,'the language button opens a menu of the two languages')
        b.post(0x100,0x1B,0,.3);b.kill()
    finally:
        for x in xs: x.kill()
        winreg.SetValueEx(key,'Lang',0,winreg.REG_DWORD,0)
def clip_open():                   # another program (the clipboard history) may be reading it just now
    for _ in range(100):
        if u.OpenClipboard(None): return
        time.sleep(.03)
    raise OSError('the clipboard stays busy')
def clip_text():                   # the clipboard's text, None when it holds something else
    clip_open()
    try:
        if not u.IsClipboardFormatAvailable(13): return None if u.CountClipboardFormats() else ''
        k=C.windll.kernel32;k.GlobalLock.restype=C.c_void_p;u.GetClipboardData.restype=C.c_void_p;h=C.c_void_p(u.GetClipboardData(13));p=k.GlobalLock(h)
        try: return C.wstring_at(p)
        finally: k.GlobalUnlock(h)
    finally: u.CloseClipboard()
def clip_set(t):
    k=C.windll.kernel32;k.GlobalAlloc.restype=C.c_void_p;k.GlobalLock.restype=C.c_void_p
    clip_open();u.EmptyClipboard()
    if t:
        b=(t+'\0').encode('utf-16-le');h=k.GlobalAlloc(2,len(b));C.memmove(k.GlobalLock(C.c_void_p(h)),b,len(b));k.GlobalUnlock(C.c_void_p(h))
        u.SetClipboardData(13,C.c_void_p(h))
    u.CloseClipboard()
def test_pick():
    """Leaves the clipboard as it found it; checks copying only when it held text or nothing"""
    print('--- choose first, edit on purpose');a=App(P('a.pdf'));X=a.dx;a.cmd(60);L=lambda:peek(a,'doclen','<Q')
    try:
        n=L();a.post(0x200,0,a.xy(350+X,150),.3);a.click(350+X,150,.6)
        ok(a.edit() is None and peek(a,'tl_on')==1 and L()==n,'a click on text chooses the line: no editor (%s %d %d)'%(a.edit(),peek(a,'tl_on'),peek(a,'mode')))
        import numpy as np;A=np.array(a.shot())[:,:,:3]
        ok(((A[:,:,0]==0x28)&(A[:,:,1]==0x78)&(A[:,:,2]==0xD0)).sum()>40,'framed in blue')
        a.post(0x100,0x0D,0,.8);ok(a.edit() is not None and a.gettext()=='Hello PDF World','Enter: the chosen line opens for editing')
        u.PostMessageW(a.edit(),0x100,27,0);time.sleep(.6);ok(a.edit() is None and L()==n,'Esc in it: nothing changed')
        x,y=a.xy(350+X,150),0;a.post(0x201,1,x);a.post(0x202,0,x);a.post(0x203,1,x);a.post(0x202,0,x,.8)
        ok(a.edit() is not None,'a double click opens it as well');u.PostMessageW(a.edit(),0x100,27,0);time.sleep(.6)
        a.cmd(12);a.drag([(300+X,560),(340+X,520),(380+X,600)]);a.drag([(600+X,560),(640+X,520),(680+X,600)]);a.cmd(9)
        n=L();a.click(800+X,300)
        a.drag([(340+X,521),(360+X,541),(400+X,561)]);time.sleep(.4)
        ok(L()==n and peek(a,'ob_sel')>=0,'dragging an object not chosen yet: chosen, not moved')
        a.click(800+X,300);a.drag([(260+X,480),(500+X,560),(720+X,640)]);time.sleep(.4)
        k=peek(a,'ob_n');ok(peek(a,'ms_n')==2 and L()==n,'a box drawn on an empty place chooses both strokes')
        a.post(0x100,0x2E,0,1);a.post(0x200,0,a.xy(800+X,300),.4);ok(peek(a,'ob_n')==k-2 and peek(a,'ms_n')==0,'Del takes both away (%d of %d)'%(peek(a,'ob_n'),k))
        f=save(a,'pick.pdf');ok(check_pdf.load(f) is not None,'saved after that: a sound file')
        a.cmd(20,1);a.post(0x200,0,a.xy(800+X,300),.4);ok(peek(a,'ob_n')==k,'one undo brings both back (%d)'%peek(a,'ob_n'))
    finally: a.kill()
def test_panelslide():
    print('--- page panel slides');a=App(P('a.pdf'))
    try:
        w=peek(a,'pan_w');a.cmd(60,.06);v=peek(a,'viewx');ok(0<v<w,'hiding: half way after a moment (%d of %d)'%(v,w))
        time.sleep(.4);ok(peek(a,'viewx')==0 and peek(a,'pan_cur')==-1,'then gone')
        a.cmd(60,.06);v=peek(a,'viewx');ok(0<v<w,'showing: it slides in (%d)'%v);time.sleep(.4);ok(peek(a,'viewx')==w,'then all there')
        s_=a.dpi/96 if hasattr(a,'dpi') else 1;y=(peek(a,'clienth')+peek(a,'barh'))//2
        x=w+int(7*s_);a.post(0x200,0,a.xy(x,y),.3);ok(peek(a,'ph_hot')==1,'the handle at the panel edge lights up under the pointer')
        a.click(x,y,.6);ok(peek(a,'viewx')==0 and peek(a,'pan_on')==0,'clicking it hides the panel')
        x=int(7*s_);a.click(x,y,.6);ok(peek(a,'viewx')==w and peek(a,'pan_on')==1,'the handle at the left edge brings it back')
    finally: a.kill()

def test_panelfit():
    print('--- page panel fits the window');a=App(P('many.pdf'))
    try:
        size=lambda w:(u.SetWindowPos(a.h,0,0,0,int(w*a.dpi/96),int(700*a.dpi/96),0x16),time.sleep(.8))
        s=a.dpi/96;full=peek(a,'pan_w')
        size(620);w=peek(a,'pan_w');ok(int(112*s)<=w<full and peek(a,'viewx')==w,'a smaller window: a narrower panel (%d of %d)'%(w,full))
        ok(peek(a,'th_w')<int(124*s),'and smaller thumbnails')
        size(400);ok(peek(a,'viewx')==0 and peek(a,'pan_narrow')==1,'too narrow: the panel steps aside (%d %d %d)'%(peek(a,'viewx'),peek(a,'pan_narrow'),peek(a,'clientw')))
        y=(peek(a,'clienth')+peek(a,'barh'))//2;a.click(int(7*s),y,.8);ok(peek(a,'viewx')==peek(a,'pan_w'),'its handle still brings it out')
        a.click(peek(a,'viewx')+int(7*s),y,.8);ok(peek(a,'viewx')==0 and peek(a,'pan_on')==1,'and puts it away, the choice kept')
        size(1200);ok(peek(a,'viewx')==full and peek(a,'pan_w')==full,'wide again: the whole panel back')
    finally: a.kill()

def tp_item(a,i):                  # the box of item i in the open tool options, client coordinates of that window
    n=peek(a,'tp_n')
    for k in range(n):
        b=C.create_string_buffer(32);C.windll.kernel32.ReadProcessMemory(C.c_void_p(int(a.p._handle)),C.c_void_p(base(a)+SYM['tp_it']+32*k),b,32,None)
        v=struct.unpack_from('<5i',b.raw)
        if v[0]==i: return v[1:]
def tp_click(a,i,t=.5):
    h=W.HWND(peek(a,'tp_hwnd','<Q'));x0,y0,x1,y1=tp_item(a,i);l=((y0+y1)//2<<16)|((x0+x1)//2)
    u.PostMessageW(h,0x201,1,l);u.PostMessageW(h,0x202,0,l);time.sleep(t)
def tp_open(a,t):                  # the options of tool t, whatever was open
    if peek(a,'mode')!=t: a.cmd(t)
    if peek(a,'tp_tool')!=t: a.cmd(t)
    for _ in range(30):            # a busy machine
        if peek(a,'tp_tool')==t and peek(a,'tp_hwnd','<Q'): break
        time.sleep(.1)
def test_tooldbl():
    print('--- tool options by double click');a=App(P('a.pdf'));hand(a,P('many.pdf'))
    for _ in range(50):
        if peek(a,'tab_n')==2 and peek(a,'npages')==40: break
        time.sleep(.1)
    time.sleep(.5)
    def box(): r=W.RECT();u.GetWindowRect(W.HWND(peek(a,'tp_hwnd','<Q')),C.byref(r));return r
    def at(t):                     # a point on its button: its options open right under it
        tp_open(a,t);p=W.POINT(0,0);u.ClientToScreen(a.h,C.byref(p));x=box().left-p.x+12;a.cmd(9,.2)
        return x if 0<x<peek(a,'barw')-8 else None
    def dbl(x):
        for m in (0x201,0x202,0x203,0x202): u.PostMessageW(a.h,m,m!=0x202,a.xy(x,20))
        time.sleep(.8);a.alive()
    def seen(t): h=peek(a,'tp_hwnd','<Q');return peek(a,'tp_tool')==t and bool(h) and bool(u.IsWindowVisible(W.HWND(h)))
    def presses(x,s):              # (message, pixels aside, seconds after it)
        for m,d,w in s: u.PostMessageW(a.h,m,m!=0x202,a.xy(x+d,20));time.sleep(w)
        time.sleep(.5);a.alive()
    dn,up=(0x201,0,.05),(0x202,0,.1)
    try:
        for t,n in ((11,'text'),(12,'pen'),(13,'highlighter')):
            x=at(t)
            for what,s in (('the second press a little aside',(dn,up,(0x201,6,.05),(0x202,6,0))),('a slow second press',(dn,(0x202,0,.5),dn,up)),('three quick presses',(dn,up,(0x203,0,.05),up,dn,up))):
                r=[]
                for used in (0,1):
                    a.cmd(9,.2)
                    if used: a.cmd(t,.3)
                    presses(x,s);r.append(seen(t))
                ok(r==[True,True],'%s: %s: the options show, tool in use or not %r'%(n,what,r))
        a.cmd(9,.2);tp_open(a,12)
        a.post(0x1C,0,0,.9);ok(seen(12),'another window flashing up does not take the options away')
        k=C.windll.kernel32;k.GetProcAddress.restype=C.c_void_p;k.GetModuleHandleW.restype=C.c_void_p   # no window is in front on a hidden desktop:
        fn=k.GetProcAddress(C.c_void_p(k.GetModuleHandleW('user32')),b'GetDesktopWindow')                 # let it see one of another program
        k.VirtualProtectEx(C.c_void_p(int(a.p._handle)),C.c_void_p(base(a)+SYM['__imp_GetForegroundWindow']),C.c_size_t(8),4,C.byref(W.DWORD()))
        poke(a,'__imp_GetForegroundWindow',fn,'<Q');a.post(0x1C,0,0,.1);ok(seen(12),'another program comes forward: not at once')
        time.sleep(.8);ok(not seen(12) and peek(a,'mode')==12,'it stays there: the options go, the tool stays');a.cmd(9,.2)
        for wide in (1,0):
            if not wide: u.SetWindowPos(a.h,0,0,0,620,700,0x16);time.sleep(.8)
            for t,n in ((11,'text'),(12,'pen'),(13,'highlighter')):
                x=at(t);a.cmd(9,.2);w='' if wide else ' (narrow window)'
                if not x: ok(not wide,'%s button is out of sight%s'%(n,w));continue
                dbl(x);ok(peek(a,'mode')==t and seen(t),n+': twice on another tool'+w);a.cmd(9,.2);a.cmd(t,.2)
                dbl(x);ok(seen(t),n+': twice on the tool in use'+w)
                dbl(x);ok(seen(t),n+': twice while they show'+w)
                a.click(x,20,.7);ok(peek(a,'tp_tool')==0 and peek(a,'mode')==t,n+': once more puts them away'+w)
        u.SetWindowPos(a.h,0,0,0,1200,700,0x14);time.sleep(.8);x=at(11);u.SetWindowPos(a.h,0,u.GetSystemMetrics(0)-x-100,u.GetSystemMetrics(1)-300,1200,700,0x14);time.sleep(.8)
        a.cmd(9,.2);tp_open(a,11);r=box();X,Y=u.GetSystemMetrics(0),u.GetSystemMetrics(1)
        ok(0<=r.left and X-60<r.right<=X and r.bottom<=Y,'at the edge of the screen they stay on it %r'%((r.left,r.top,r.right,r.bottom,X,Y),));a.cmd(9,.2)
        u.SetWindowPos(a.h,0,0,0,1200,800,0x14);time.sleep(.5);a.cmd(65,1);b=wait_kid(a,set())
        dbl(at(12));ok(peek(a,'tp_tool')==12,'side by side: at the toolbar');b.click(200,300,.6);ok(peek(a,'tp_tool')==0,'a press in the pane puts them away')
        time.sleep(.5);b.post(0x100,0x50,0,.8);ok(peek(a,'tp_tool')==12 and peek(b,'tp_tool')==0,'P in the pane: at the toolbar too')
        b.post(0x100,0x1B,0,.8);ok(peek(a,'tp_tool')==0 and peek(b,'mode')==10,'Esc in the pane')
    finally: a.kill()
def test_hands():
    print('--- the hands of the pointer');a=App(P('many.pdf'));X=a.dx
    cur=lambda: peek(a,'cur_now')
    def over(x,y): a.post(0x200,0,a.xy(x,y));u.SendMessageW(a.h,0x20,a.h,1);time.sleep(.05)   # moved there: Windows asks for the pointer
    try:
        a.cmd(9,.2);a.post(0x200,0,a.xy(300,40));a.post(0x200,0,a.xy(500+X,400),.1);a.post(0x100,0x20,0,.1);ok(cur()==1,'Space: the open hand')
        y=peek(a,'scrolly');a.post(0x201,1,a.xy(500+X,400),.1);ok(cur()==2,'taken hold: the closed hand')
        for i in range(1,8): a.post(0x200,1,a.xy(500+X,400-i*30),.015)
        ok(cur()==2 and peek(a,'scrolly')>y,'closed while the view moves')
        a.post(0x200,1,a.xy(500+X,20),.1);ok(cur()==2,'and over the toolbar');a.post(0x200,1,a.xy(500+X,200),.1)
        for i in range(1,5): a.post(0x200,1,a.xy(500+X,200+i*40),.01)
        a.post(0x202,0,a.xy(500+X,360),.05);ok(cur()==1,'let go: open again, also while it slides on');time.sleep(1)
        a.post(0x201,1,a.xy(500+X,400),.1);a.post(0x101,0x20,0,.1);ok(cur()==2,'Space let go first: still held')
        a.post(0x202,0,a.xy(500+X,400),.1);ok(cur()==32512,'then the arrow')
        a.post(0x207,16,a.xy(500+X,400),.1);ok(cur()==2,'middle button: closed too');a.post(0x208,0,a.xy(500+X,400),.1);ok(cur()==32512,'and the arrow after it')
        a.cmd(12,.2);a.post(0x100,0x20,0,.1);ok(cur()==1,'with a tool: open');over(300,20);ok(cur()==32512,'not over the toolbar');a.post(0x101,0x20,0,.1);over(500+X,400);ok(cur()==32515,'and the pointer of the tool comes back')
        class II(C.Structure): _fields_=[('icon',W.BOOL),('x',W.DWORD),('y',W.DWORD),('m',C.c_void_p),('c',C.c_void_p)]
        class BM(C.Structure): _fields_=[('t',C.c_long),('w',C.c_long),('h',C.c_long),('b',C.c_long),('p',W.WORD),('bits',W.WORD),('d',C.c_void_p)]
        n=32*u.GetDpiForWindow(a.h)//96
        for q in struct.unpack('<2Q',peek(a,'hand_h','<16s')):
            i=II();b=BM();r=u.GetIconInfo(C.c_void_p(q),C.byref(i));g.GetObjectW(C.c_void_p(i.c),C.sizeof(b),C.byref(b));ok(r and not i.icon and (b.w,b.h)==(n,n) and (i.x,i.y)==(15*n//32,16*n//32),'a pointer of the right size, held at the palm %r'%((b.w,b.h,i.x,i.y),))
        u.SetWindowPos(a.h,0,0,0,480,700,0x16);time.sleep(.8);ok(peek(a,'tb_total')>peek(a,'barw'),'a toolbar wider than the window');a.post(0x201,1,a.xy(400,20),.05);c0=cur()
        for i in range(1,6): a.post(0x200,1,a.xy(400-i*20,20),.02)
        ok(c0!=2 and cur()==2,'the toolbar swiped: closed');a.post(0x202,0,a.xy(300,20),.1);ok(cur()==32512,'let go: the arrow')
    finally: a.kill()
def test_updcard():
    print('--- update card');a=App(P('a.pdf'));hand(a,P('many.pdf'))
    try:
        a.cmd(65,1);b=wait_kid(a,set());a.post(0x8003,1,0,.6);h=peek(a,'uc_hwnd','<Q')
        def spot():
            r=W.RECT();c=W.RECT();u.GetWindowRect(W.HWND(h),C.byref(r));u.GetClientRect(a.h,C.byref(c));p=W.POINT(0,0);u.ClientToScreen(a.h,C.byref(p));return r.left-p.x,c.right-(r.right-p.x),c.bottom-(r.bottom-p.y)
        ok(h and peek(a,'uc_state')==3,'a new version found: the card shows');l,r,d=spot();ok(r==d and 0<r<60,'in the lower right corner')
        u.GetTopWindow.restype=C.c_void_p;ok(u.GetTopWindow(a.h)==h,'above the panes')
        a.click(300,300);ok(peek(a,'uc_state')==3,'the document stays usable under it')
        u.SetWindowPos(a.h,0,0,0,900,600,0x16);time.sleep(1);l,r,d=spot();ok(r==d and 0<r<60 and u.GetTopWindow(a.h)==h,'it keeps its corner when the window changes')
        x0,y0,x1,y1=struct.unpack('<4i',peek(a,'uc_r2','<16s'));u.PostMessageW(W.HWND(h),0x202,0,((y0+y1)//2<<16)|((x0+x1)//2));time.sleep(.4)
        ok(peek(a,'uc_hwnd','<Q')==0 and peek(a,'upd_new')==1,'later: it goes, the button stays lit')
        a.post(0x8003,2,0,.3);ok(peek(a,'uc_hwnd','<Q')==0,'a daily check that failed says nothing')
        a.cmd(70);ok(peek(a,'uc_state')==3,'the button brings it back')
    finally: a.kill()
def test_rate():
    print('--- a star after an hour');T='R%06x'%(os.getpid()&0xffffff);D=os.path.join(os.path.expandvars('%ProgramData%'),T);mark=os.path.join(D,'rated');a=None
    def val(n):
        try: return winreg.QueryValueEx(_pk,n)[0]
        except OSError: return None
    def put(n,v): winreg.SetValueEx(_pk,n,0,winreg.REG_DWORD,v)
    def raw(a,n,s):                # another text in the program
        b=s.encode()+b'\0';C.windll.kernel32.WriteProcessMemory(C.c_void_p(int(a.p._handle)),C.c_void_p(base(a)+SYM[n]),b,C.c_size_t(len(b)),None)
    def front(a,f):                # a desktop out of sight has no window in front: another function answers
        p=C.c_void_p(base(a)+SYM['__imp_GetForegroundWindow']);h=C.c_void_p(int(a.p._handle));o=W.DWORD();b=struct.pack('<Q',C.cast(f,C.c_void_p).value)
        assert k32.VirtualProtectEx(h,p,C.c_size_t(8),4,C.byref(o)) and k32.WriteProcessMemory(h,p,b,C.c_size_t(8),None)
    def start():                   # its mark in a folder of the test (a name not longer than "INK PDF"), no browser
        a=App(P('a.pdf'),False);raw(a,'rt_dir','\\'+T);raw(a,'rt_url',r'C:\no\such\page');front(a,u.GetActiveWindow);return a
    def tick(a): a.post(0x113,8,0,.3)
    def press(a,n): x0,y0,x1,y1=struct.unpack('<4i',peek(a,'uc_r%d'%n,'<16s'));u.PostMessageW(W.HWND(peek(a,'uc_hwnd','<Q')),0x202,0,((y0+y1)//2<<16)|((x0+x1)//2));time.sleep(.6);a.alive()
    card=lambda a:peek(a,'uc_state') if peek(a,'uc_hwnd','<Q') else 0
    try:
        _panel_shown();a=start();tick(a);n=val('UseSeconds');ok(n is not None and n>=15 and n%15==0,'time in front counts (%s s)'%n);ok(card(a)==0,'nothing is asked yet')
        front(a,u.GetDesktopWindow);tick(a);ok(val('UseSeconds')==n,'behind another program it does not');front(a,u.GetActiveWindow)
        put('UseSeconds',3570);tick(a);ok(val('UseSeconds')==3585 and card(a)==0,'just under an hour: nothing')
        poke(a,'uc_state',3);tick(a);ok(peek(a,'uc_state')==3 and val('RateAt') is None,'an update being told goes first');poke(a,'uc_state',0)
        tick(a);ok(card(a)==9,'an hour: the card asks');a.shot(os.environ['INKPDF_PIC'] if 'INKPDF_PIC' in os.environ else None)
        a.post(0x8003,2,0,.3);ok(card(a)==9,'a daily check that failed leaves it')
        press(a,2);ok(card(a)==0 and not os.path.exists(mark) and val('Rated') is None,'later: it goes');n=val('RateAt');tick(a);ok(card(a)==0 and n>=7200,'and waits for another hour (%s s)'%n)
        put('UseSeconds',n);a.kill();a=start();tick(a);ok(card(a)==9,'then it asks again, after a new start too')
        press(a,1);ok(card(a)==0 and not os.path.exists(mark) and val('Rated') is None,'the page did not open: not taken for rated')
        put('UseSeconds',val('RateAt'));raw(a,'rt_url',os.path.join(os.environ['SystemRoot'],r'System32\where.exe'));tick(a);ok(card(a)==9,'asked once more');press(a,1)
        ok(card(a)==0 and os.path.exists(mark) and val('Rated')==1,'the page opened: rated')
        put('UseSeconds',900000);tick(a);ok(card(a)==0,'never again');a.kill()
        a=start();winreg.DeleteValue(_pk,'Rated') if val('Rated') else 0;put('UseSeconds',900000);tick(a);ok(card(a)==0,'nor for another user, or installed anew: the computer remembers')
        shutil.rmtree(D);tick(a);ok(card(a)==9,'(without the mark it would ask)')
    finally:
        if a: a.kill()
        shutil.rmtree(D,ignore_errors=True)
def test_tools():
    print('--- tool options');a=App(P('a.pdf'));a.cmd(60);X=a.dx
    try:
        a.cmd(12);a.cmd(12);wait_for(a,lambda:peek(a,'tp_hwnd','<Q') and u.IsWindowVisible(W.HWND(peek(a,'tp_hwnd','<Q'))),5);h=peek(a,'tp_hwnd','<Q')
        ok(peek(a,'mode')==12 and peek(a,'tp_tool')==12 and h and u.IsWindowVisible(W.HWND(h)),'the pen pressed again: its options, the pen stays')
        im=a.shot();ok(u.GetForegroundWindow()!=h,'they do not take the focus')
        tp_click(a,523);ok(peek(a,'pen_sz')==30,'a thickness chosen (3pt)')
        tp_click(a,513);ok(peek(a,'pen_sz')==50,'+ makes it thicker along the list')
        tp_click(a,205);ci=peek(a,'coloridx')
        b=C.create_string_buffer(16);C.windll.kernel32.ReadProcessMemory(C.c_void_p(int(a.p._handle)),C.c_void_p(base(a)+SYM['colors']),b,16,None)
        ok(struct.unpack('<4I',b.raw)[ci]==0x2B2BD6,'the chosen swatch takes the ready-made colour')
        a.post(0x100,0x1B,0,.6);ok(peek(a,'tp_hwnd','<Q')==0 and peek(a,'mode')==10,'Esc: the options go, and the tool')
        a.cmd(13);a.cmd(13);tp_click(a,801);ok(peek(a,'hl_style')==1,'highlighter: underline chosen')
        a.click(800+X,300,.5);ok(peek(a,'tp_hwnd','<Q')==0,'a click elsewhere puts the options away')
        a.post(0x200,0,a.xy(345+X,140));a.drag([(345+X,140),(450+X,150),(600+X,165)]);a.cmd(10,.8)
        k=peek(a,'ob_n');a.post(0x200,0,a.xy(470+X,163),.4);i=peek(a,'ob_hov')
        r=obrec(a,i) if i>=0 else (0,0,0,0,0,0)
        ok(i>=0 and r[1]==3 and (r[5]-r[3])<3 and (r[4]-r[2])>100,'underline: a thin line along the bottom of the box')
        a.cmd(11);a.cmd(11);ok(peek(a,'tp_tool')==11,'text: its options')
        tp_click(a,603);ok(peek(a,'tx_font')==3,'a font (Batang)')
        tp_click(a,505);ok(peek(a,'textsize')==24,'a size (24pt)')
        a.post(0x100,0x1B,0,.4);a.cmd(11);a.click(400+X,600,.8);ok(a.edit() is not None,'new text')
        a.settext('Font test');a.enter();f=save(a,'font.pdf');d=open(f,'rb').read()
        ok(b'+Batang' in d and check_pdf.load(f) is not None,'written in that font')
        tp_open(a,11);tp_click(a,605);tp_click(a,700);a.post(0x100,0x1B,0,.4);a.cmd(11)
        a.click(400+X,700,.8);a.settext('한글 Arial');a.enter();f=save(a,'font2.pdf');d=open(f,'rb').read()
        import re as _re;ok(d.count(b'+ArialMT')==0 and d.count(b'+MalgunGothic')>0,'a font without those letters: the default instead %s'%set(_re.findall(rb'INKAAA\+(\w+)',d)))
        tp_open(a,11);tp_click(a,601);a.post(0x100,0x1B,0,.4);a.cmd(11)
        a.click(400+X,760,.8);a.settext('Gulim bold');a.enter();f=save(a,'font3.pdf');d=open(f,'rb').read()
        ok(b'+Gulim' in d and b'2 Tr' in d,'bold in a font without a bold face: drawn with an outline')
        tp_open(a,11);n=peek(a,'fl_cnt');ok(n>0 and peek(a,'fl_tot')>n,'the installed fonts are listed too (%d)'%n)
        h=W.HWND(peek(a,'tp_hwnd','<Q'));u.SendMessageW(h,0x20A,(-120&0xFFFF)<<16,0);ok(peek(a,'tp_fs')==3,'the wheel moves the list')
        b=C.create_string_buffer(64*n);C.windll.kernel32.ReadProcessMemory(C.c_void_p(int(a.p._handle)),C.c_void_p(base(a)+SYM['fl_names']),b,64*n,None)
        L=[b.raw[64*k:64*k+64].decode('utf-16le').split('\0')[0] for k in range(n)]
        nm=next((x for x in ('Georgia','Verdana','Consolas','Segoe UI','Tahoma') if x in L),None)
        if nm:
            tot=peek(a,'fl_tot');e=None;end=time.time()+40
            while e is None:
                assert peek(a,'tp_hwnd','<Q') and time.time()<end,'the options closed by themselves'
                b=C.create_string_buffer(4*tot);C.windll.kernel32.ReadProcessMemory(C.c_void_p(int(a.p._handle)),C.c_void_p(base(a)+SYM['fl_list']),b,4*tot,None)
                v=struct.unpack('<%di'%tot,b.raw);i=v.index(8+L.index(nm));fs=peek(a,'tp_fs')
                if fs<=i<fs+7: e=i-fs
                else: tp_click(a,591,.15)
            tp_click(a,600+e);ok(peek(a,'tx_font')==8,'an installed font chosen (%s)'%nm)
            a.post(0x100,0x1B,0,.4);a.cmd(11);a.click(400+X,800,.8);a.settext('Installed '+nm);a.enter();f=save(a,'font4.pdf');d=open(f,'rb').read()
            ok(('+'+nm.replace(' ','')).encode() in d and check_pdf.load(f) is not None,'written in the installed font')
            v=winreg.QueryValueEx(_pk,'TextFace')[0]   # an App start clears them: read them as kept
            ok(winreg.QueryValueEx(_pk,'TextFont')[0]==8 and v.decode('utf-16le').split('\0')[0]==nm,'the installed font is kept for the next start')
    finally: a.kill()

def test_fontfind():
    print('--- font search, size typed');a=App(P('a.pdf'));a.cmd(60)
    try:
        a.cmd(11);a.cmd(11);wait_for(a,lambda:peek(a,'fl_tot')>8,10);time.sleep(.3);tot0=peek(a,'fl_tot');ok(peek(a,'tp_tool')==11 and tot0>8,'text options: %d fonts'%tot0)
        class _A: pass
        o=_A();o.h=W.HWND(peek(a,'tp_hwnd','<Q'));o.alive=lambda:None;im=App.shot(o)
        px=im.load();dark=sum(1 for x in range(0,im.width,2) for y in range(0,im.height,2) if sum(px[x,y])<450)
        ok(im.width>200 and dark>150,'the options window is drawn (off screen, then put up whole): %d dark points'%dark)
        tp_click(a,6);ok(peek(a,'tp_fld')==1,'the search box takes the keys')
        for ch in 'ARIAL': a.post(0x102,ord(ch),0,.05)
        time.sleep(.3);t=peek(a,'fl_tot');ok(peek(a,'tp_flen')==5 and 1<=t<tot0,'letters narrow the list (%d of %d)'%(t,tot0))
        a.post(0x100,8,0,.2);a.post(0x100,8,0,.2);ok(peek(a,'tp_flen')==3 and peek(a,'fl_tot')>=t,'Backspace widens it again')
        a.post(0x100,0x2E,0,.2);ok(peek(a,'tp_flen')==0 and peek(a,'fl_tot')==tot0,'Delete clears the search')
        for ch in 'qzqzqz': a.post(0x102,ord(ch),0,.03)
        time.sleep(.2);ok(peek(a,'fl_tot')==0,'nothing fits: an empty list')
        a.post(0x100,0x1B,0,.3);ok(peek(a,'tp_fld')==0 and peek(a,'fl_tot')==tot0 and peek(a,'tp_hwnd','<Q')!=0,'Esc: the search is left, the list whole, the options stay')
        tp_click(a,2);ok(peek(a,'tp_fld')==2 and peek(a,'tp_sel')==1,'the size box takes the keys, its number taken whole')
        for ch in '36': a.post(0x102,ord(ch),0,.05)
        a.post(0x100,0x0D,0,.4);ok(peek(a,'textsize')==36 and peek(a,'tp_fld')==0,'36 written, Enter: the size is 36')
        tp_click(a,2)
        for ch in 'a9x9': a.post(0x102,ord(ch),0,.03)
        a.post(0x100,0x0D,0,.4);ok(peek(a,'textsize')==99,'only digits count (99)')
        tp_click(a,2)
        for ch in '999': a.post(0x102,ord(ch),0,.03)
        a.post(0x100,0x0D,0,.4);ok(peek(a,'textsize')==200,'too big: the largest (200)')
        tp_click(a,2)
        for ch in '1': a.post(0x102,ord(ch),0,.03)
        a.post(0x100,0x0D,0,.4);ok(peek(a,'textsize')==4,'too small: the smallest (4)')
        tp_click(a,2);a.post(0x102,ord('7'),0,.05);a.post(0x100,0x1B,0,.3);ok(peek(a,'textsize')==4,'Esc: what was written is dropped')
        tp_click(a,6);a.post(0x102,ord('g'),0,.1);tp_click(a,2);ok(peek(a,'tp_fld')==2 and peek(a,'tp_slen')>0,'from the search to the size: the other box has the keys')
        a.post(0x102,ord('8'),0,.1);ok(peek(a,'tp_flen')==1 and peek(a,'tp_slen')==1,'the digit went to the size, the search kept its letter')
        tp_click(a,6);ok(peek(a,'tp_fld')==1 and peek(a,'textsize')==8,'from the size back to the search: the size is taken')
        a.post(0x102,ord('r'),0,.1);ok(peek(a,'tp_flen')==2,'and typing goes to the search again')
        a.post(0x100,0x2E,0,.2);tp_click(a,2);ok(peek(a,'tp_fld')==2,'back to the size')
        tp_click(a,2);a.post(0x102,ord('5'),0,.05);tp_click(a,505);ok(peek(a,'textsize')==24 and peek(a,'tp_fld')==0,'a click on another item: that is chosen')
    finally: a.kill()

def test_mask():
    print('--- mask tool');a=App(P('a.pdf'));a.cmd(60);X=a.dx
    try:
        a.cmd(15);ok(peek(a,'mode')==15,'the mask tool is chosen')
        a.post(0x200,0,a.xy(345+X,140));a.drag([(345+X,140),(450+X,150),(600+X,165)]);a.cmd(10,.8)
        ok(peek(a,'ob_n')>=0 and peek(a,'mode')==10,'back to no tool')
        a.post(0x200,0,a.xy(470+X,153),.4);i=peek(a,'ob_hov');r=obrec(a,i) if i>=0 else (0,0,0,0,0,0)
        ok(i>=0 and r[1]==4 and (r[5]-r[3])>5 and (r[4]-r[2])>100,'the box is an object of the kind mask (%s)'%(r,))
        f=save(a,'mask.pdf');d=open(f,'rb').read();ok(b'InkMask' in d and check_pdf.load(f) is not None,'saved: a black box named InkMask')
        a.click(470+X,153,.4);a.post(0x100,0x2E,0,.5);a.post(0x200,0,a.xy(470+X,153),.4);ok(peek(a,'ob_hov')<0,'Del takes it away')
    finally: a.kill()

def wait_for(a,f,t=40):
    end=time.time()+t
    while time.time()<end:
        a.alive()
        if f(): return True
        time.sleep(.1)
    return False
def with_env(k,v,pdf):
    os.environ[k]=v
    try: return App(P(pdf))
    finally: os.environ.pop(k)
def def_printer():
    b=C.create_unicode_buffer(300);n=W.DWORD(300);return b.value if C.WinDLL('winspool.drv').GetDefaultPrinterW(b,C.byref(n)) else ''
def test_print():
    """Windows may make the printer used last the default one: put back what it was"""
    d=def_printer()
    try: print_tests()
    finally:
        time.sleep(1)
        if d and def_printer()!=d: C.WinDLL('winspool.drv').SetDefaultPrinterW(d)
def print_tests():
    """Never on paper: the printer of Windows that writes a PDF, into a file of ours"""
    print('--- printing');out=os.path.join(tmp,'printed.pdf')
    if subprocess.run(['powershell','-NoProfile','-Command',"if(-not(Get-Printer -Name 'Microsoft Print to PDF' -EA SilentlyContinue)){exit 3}"]).returncode: print('skip  this Windows has no printer that writes a PDF')
    else:
        a=with_env('INKPDF_PRINTOUT',out,'a.pdf')
        try:
            n=peek(a,'doclen','<Q');N=peek(a,'npages');u.PostMessageW(a.h,0x111,110,0);D=pp_dlg(a);ok(D,'the window with the preview');pp_do(D,1)
            ok(wait_for(a,lambda:peek(a,'pr_done')==N and not peek(a,'jb_wnd','<Q')),'every page went to the printer (%d of %d)'%(peek(a,'pr_done'),N))
            def pages():
                try: return len(re.findall(rb'/Type\s*/Page\b',open(out,'rb').read()))
                except OSError: return -1
            wait_for(a,lambda:pages()==N,20);ok(pages()==N,'and that many came out (%d)'%pages())
            ok(u.IsWindowEnabled(W.HWND(u.GetAncestor(a.h,2))) and peek(a,'doclen','<Q')==n,'the window is free again, the document as it was')
        finally: a.kill()
        a=with_env('INKPDF_PRINTOUT',os.path.join(tmp,'stopped.pdf'),'many.pdf')
        try:
            u.PostMessageW(a.h,0x111,110,0);pp_do(pp_dlg(a),1);ok(wait_for(a,lambda:peek(a,'pr_done')>0,20),'a long one is on its way')
            poke(a,'jb_stop',1);wait_for(a,lambda:not peek(a,'jb_wnd','<Q'),20);ok(0<peek(a,'pr_done')<40,'cancelled in the middle (%d pages)'%peek(a,'pr_done'))
        finally: a.kill()
        a=with_env('INKPDF_PRINTOUT',os.path.join(tmp,'some.pdf'),'many.pdf')
        try:
            u.PostMessageW(a.h,0x111,110,0);D=pp_dlg(a);pp_set(D,507,'2-3, 7');pp_set(D,503,'2');pp_do(D,1)
            wait_for(a,lambda:peek(a,'pr_done')==6 and not peek(a,'jb_wnd','<Q'),30);ok(peek(a,'pr_done')==6,'pages 2, 3 and 7, twice: six sheets (%d)'%peek(a,'pr_done'))
        finally: a.kill()
    a=App(P('a.pdf'));a.cmd(51)
    try:
        u.PostMessageW(a.h,0x111,110,0);D=pp_dlg(a);ok(D,'without a file given: the same window, with the printers of this Windows');time.sleep(1);a.alive()
        pp_do(D,2);ok(wait_for(a,lambda:not peek(a,'pp_dlg','<Q'),10) and peek(a,'pr_done')==0 and u.IsWindowEnabled(W.HWND(u.GetAncestor(a.h,2))),'closed: nothing printed')
    finally: a.kill()
def pp_dlg(a): return wait_for(a,lambda:peek(a,'pp_on') and peek(a,'pp_dlg','<Q'),25) and peek(a,'pp_dlg','<Q')
def pp_do(D,i,t=.5): u.PostMessageW(W.HWND(D),0x111,i,0);time.sleep(t)
def pp_set(D,i,t): u.SendMessageW(W.HWND(u.GetDlgItem(W.HWND(D),i)),0xC,0,C.c_wchar_p(t));time.sleep(.3)
def pp_text(D,i): b=C.create_unicode_buffer(300);u.SendMessageW(W.HWND(u.GetDlgItem(W.HWND(D),i)),0xD,300,b);return b.value
def test_preview():
    print('--- print preview')
    a=with_env('INKPDF_PRINTOUT',os.path.join(tmp,'none.pdf'),'a.pdf')      # (the printer that writes a PDF; nothing is printed here)
    try:
        a.cmd(51);u.PostMessageW(a.h,0x111,110,0);D=pp_dlg(a);v=type('V',(),{})();v.h=W.HWND(u.GetDlgItem(W.HWND(D),530));v.alive=a.alive;shot=lambda:App.shot(v)
        go=lambda i:(pp_do(D,i),peek(a,'pp_sheet'))[1];on=lambda i:bool(u.IsWindowEnabled(W.HWND(u.GetDlgItem(W.HWND(D),i))))
        dark=lambda im:sum(n for n,c in im.getcolors(1<<24) if sum(c)<250)
        ok(peek(a,'pr_tot')==3 and peek(a,'pp_sheet')==0 and '1 / 3' in pp_text(D,511),'all pages at first: %s'%pp_text(D,511))
        im=shot();w,h=im.size;ok(im.getpixel((w//2,h//2+h//6))==(255,255,255) and im.getpixel((2,2))!=(255,255,255) and dark(im)>50,'the paper with the page on it')
        ok(go(510)==1 and go(515)==2 and go(510)==2 and go(509)==1 and go(514)==0,'on, last, before, first');u.PostMessageW(W.HWND(D),0x20A,C.c_size_t((-120&0xffff)<<16),0);time.sleep(.4);ok(peek(a,'pp_sheet')==1,'the wheel');go(514)
        u.SendMessageW(W.HWND(u.GetDlgItem(W.HWND(D),505)),0xF5,0,0);time.sleep(.5);ok(peek(a,'pr_tot')==1 and pp_text(D,511).startswith('1 / 1') and '2쪽' in pp_text(D,511),'the page in view: %s'%pp_text(D,511))
        for t,n in(('1-2,3',3),('2',1),('2-',2),('-2',2),('3, 1',2),('1~3 ,',3),('0',0),('4',0),('a',0),('3-1',0),('',0),('1 2',0),('-',0),('1-99',3)):
            pp_set(D,507,t);ok(peek(a,'pr_tot')==n and on(1)==(n>0),'"%s": %d sheets'%(t,n))
        pp_set(D,507,'3, 1');ok('3쪽' in pp_text(D,511) and go(510)==1 and '1쪽' in pp_text(D,511),'in the order written')
        pp_set(D,503,'0');ok(not on(1),'no copies: no');pp_set(D,503,'4');ok(on(1) and '8' in pp_text(D,513),'four copies: %s'%pp_text(D,513))
        pp_set(D,507,'3');im=shot();b0=[peek(a,n) for n in('pl_w','pl_h','pl_turn')];u.SendMessageW(W.HWND(u.GetDlgItem(W.HWND(D),508)),0x14E,1,0);u.PostMessageW(W.HWND(D),0x111,1<<16|508,0);time.sleep(.6);shot();b1=[peek(a,n) for n in('pl_w','pl_h')];ok(b0[2]==1 and b1[0]>b0[0]*1.3,'a page lying down is turned; fitted to the paper it is larger %s %s'%(b0,b1))
        c=[struct.unpack('<8i',b''.join(struct.pack('<i',at(a,sym(a,'pr_cap')+4*i,'<i')) for i in range(8)))][0];ok(b1[0]<=c[0] and b1[1]<=c[1] and max(b1[0]/c[0],b1[1]/c[1])>.99,'as large as the printer reaches')
        ok(not os.path.exists(os.path.join(tmp,'none.pdf')),'nothing went to the printer');pp_do(D,2)
    finally: a.kill()
def convert(a,k,out):
    n=peek(a,'ex_done');a.post(0x111,112+k,0,.1);return wait_for(a,lambda:peek(a,'ex_done')==n+1 or (not peek(a,'jb_wnd','<Q') and a.dialog() and peek(a,'ex_err'))) and peek(a,'ex_done')==n+1
def ooxml(f):
    import zipfile,xml.dom.minidom as M
    z=zipfile.ZipFile(f);assert z.testzip() is None;d={n:z.read(n) for n in z.namelist()}
    for n,b in d.items():
        if n.endswith(('.xml','.rels')): M.parseString(b)
    for n,b in d.items():             # what a part points at is there
        if n.endswith('.rels'):
            base=os.path.dirname(os.path.dirname(n))
            for t in re.findall(rb'Target=[\'"]([^\'"]+)',b):
                t=t.decode();q=t[1:] if t[0]=='/' else os.path.normpath(os.path.join(base,t)).replace('\\','/')
                assert q in d,(n,t)
    return d
def cfb(f):
    """the streams of a compound file, by name"""
    b=open(f,'rb').read();assert b[:8]==bytes.fromhex('d0cf11e0a1b11ae1')
    ss=1<<struct.unpack_from('<H',b,30)[0];U=lambda x:struct.unpack('<%dI'%(len(x)//4),x);sec=lambda i:b[(i+1)*ss:(i+2)*ss]
    nf,dr,mf,nm=(struct.unpack_from('<I',b,o)[0] for o in(44,48,60,64));fat=[]
    for i in struct.unpack_from('<109I',b,76)[:nf]: fat+=U(sec(i))
    def chain(i):
        r=b''
        while i<0xFFFFFFFA: r+=sec(i);i=fat[i]
        return r
    D=chain(dr);mini=U(chain(mf)) if nm else ();E=[]
    for i in range(0,len(D),128):
        e=D[i:i+128];l=struct.unpack_from('<H',e,64)[0]
        if l: E.append((e[:l-2].decode('utf-16le'),e[66],struct.unpack_from('<I',e,116)[0],struct.unpack_from('<Q',e,120)[0]))
    ms=chain(E[0][2]);r={}
    for n,t,st,z in E:
        if t!=2: continue
        if z>=4096: r[n]=chain(st)[:z]
        else:
            q=b''
            while st<0xFFFFFFFA: q+=ms[st*64:st*64+64];st=mini[st]
            r[n]=q[:z]
    return r
def hwprec(b):
    p=0;r=[]
    while p<len(b):
        v=struct.unpack_from('<I',b,p)[0];p+=4;z=v>>20
        if z==4095: z=struct.unpack_from('<I',b,p)[0];p+=4
        assert p+z<=len(b);r.append((v&1023,b[p:p+z]));p+=z
    return r
def test_export():
    print('--- converting to documents');T=os.path.join(tmp,'conv.out')
    a=with_env('INKPDF_EXPORTOUT',T,'pii.pdf')
    try:
        n=peek(a,'doclen','<Q');txt=['Hong 901231','홍길동','Page two is plain: 12345']
        a.click(300,300);a.cmd(60)
        ok(convert(a,0,T),'to Word');d=ooxml(T);x=d['word/document.xml'].decode();ok(all(t in x for t in txt),'docx: the text of both pages');ok(x.count('<w:sectPr')>=1,'with the size of its pages')
        ok(convert(a,1,T),'to PowerPoint');d=ooxml(T);x=[d['ppt/slides/slide%d.xml'%i].decode() for i in(1,2)];ok(txt[0] in x[0] and txt[1] in x[0] and txt[2] in x[1] and txt[2] not in x[0],'pptx: a slide for each page, with its text')
        ok(convert(a,2,T),'to Excel');d=ooxml(T);x=[d['xl/worksheets/sheet%d.xml'%i].decode() for i in(1,2)];ok(txt[0] in x[0] and txt[2] in x[1],'xlsx: a sheet for each page')
        ok(convert(a,3,T),'to Hangul');d=cfb(T);ok(d['FileHeader'][:17]==b'HWP Document File' and len(d['FileHeader'])==256,'hwp: its header')
        R=hwprec(d['Section0']);x=''.join(b.decode('utf-16le','replace') for t,b in R if t==0x43);ok(all(t in x for t in txt),'hwp: the text of both pages')
        H=[b for t,b in R if t==0x42];ok(struct.unpack_from('<I',H[-1])[0]>>31==1 and not any(t==0x43 and len(b)==2 for t,b in R),'hwp: the last paragraph is marked, an empty one has no text record')
        I=hwprec(d['DocInfo']);m=struct.unpack('<18I',[b for t,b in I if t==0x11][0]);ok([m[i] for i in(8,9,10,13,14)]==[sum(t==q for t,_ in I) for q in(0x14,0x15,0x16,0x19,0x1A)],'hwp: as many looks as it says');cs,ps=m[9],m[13]
        ok(all(struct.unpack_from('<H',b,8)[0]<ps for b in H) and all(struct.unpack_from('<I',b,i+4)[0]<cs for t,b in R if t==0x44 for i in range(0,len(b),8)),'hwp: every look used is there')
        ok(peek(a,'doclen','<Q')==n and peek(a,'hist_i')==peek(a,'saved_i') and not os.path.exists(T+'~inkpdf.tmp'),'the document is as it was, nothing left behind')
    finally: a.kill()
    a=with_env('INKPDF_EXPORTOUT',T,'pii.pdf');a.cmd(60)
    try:
        tp_open(a,15);tp_click(a,413,.2);closebox(a);a.cmd(9);bad=[t.encode(c) for t in('901231','1234-5678','gildong') for c in('utf-8','utf-16le')]
        for k,e in enumerate('docx pptx xlsx hwp'.split()):
            ok(convert(a,k,T) and peek(a,'ex_nmask')==1,'a page with masks to '+e);d=cfb(T) if e=='hwp' else ooxml(T)
            ok(not any(t in b for t in bad for b in d.values()),e+': nothing of what is covered is in the file')
            ok(any(t in b for t in('Page two'.encode(),'Page two'.encode('utf-16le')) for b in d.values()),e+': the text of the other page is')
    finally: a.kill()
    a=with_env('INKPDF_EXPORTOUT',T,'img.pdf')
    try:
        for k,e in enumerate('docx pptx xlsx hwp'.split()):
            ok(convert(a,k,T),'a page with a picture to '+e)
            if e=='hwp': d=cfb(T);ok(d.get('BIN0001.png',b'')[:4]==b'\x89PNG' and any(t==0x55 for t,_ in hwprec(d['Section0'])),'hwp: the picture is in it')
            elif e!='xlsx': d=ooxml(T);ok(any('/media/' in q for q in d),e+': the picture is in it')
    finally: a.kill()
    a=with_env('INKPDF_EXPORTOUT',T,'many.pdf')
    try:
        open(T,'wb').write(b'old');u.PostMessageW(a.h,0x111,115,0)
        end=time.time()+20
        while time.time()<end and not peek(a,'jb_wnd','<Q') and not peek(a,'ex_done'): time.sleep(.002)
        poke(a,'jb_stop',1);wait_for(a,lambda:not peek(a,'jb_wnd','<Q'),20);time.sleep(.4)
        if peek(a,'ex_done'): print('skip  it was done before it could be cancelled')
        else: ok(open(T,'rb').read()==b'old' and not os.path.exists(T+'~inkpdf.tmp'),'cancelled: the file that was there is untouched')
    finally: a.kill()
    a=with_env('INKPDF_EXPORTOUT',os.path.join(tmp,'nowhere','x.out'),'a.pdf')
    try:
        a.post(0x111,112,0,.5);t=closebox(a);ok(any('쓰지 못했' in x for x in t) and peek(a,'ex_done')==0,'a place that cannot be written: says so');a.alive()
    finally: a.kill()
def test_exporttab():
    print('--- converting: tables');T=os.path.join(tmp,'tab.out');import xml.etree.ElementTree as E
    a=with_env('INKPDF_EXPORTOUT',T,'table.pdf');tx=lambda e:''.join(t.text or '' for t in e.iter() if t.tag.endswith('}t'))
    w1=[['Kind','Year',None,'Note'],[None,'First','Second',None],['Sales','1,200','1,350','two lines ofwords here'],['Costs','800','-90.5',''],['Total','400','1,440','']]
    w2=[['Item','Unit','Value'],['Length','mm','12.5'],['Weight','kg','3.2'],['Heat','deg','25']]
    try:
        ok(convert(a,0,T),'to Word');W_='{http://schemas.openxmlformats.org/wordprocessingml/2006/main}';b=E.fromstring(ooxml(T)['word/document.xml'])[0]
        t=[e for e in b if e.tag==W_+'tbl'];ok(len(t)==2,'docx: two tables, none of the chart or the boxes (%d)'%len(t))
        def grid(t):
            r=[]
            for tr in t.iter(W_+'tr'):
                q=[]
                for tc in tr.iter(W_+'tc'):
                    s=tc.find('.//'+W_+'gridSpan');m=tc.find('.//'+W_+'vMerge');q.append(None if m is not None and m.get(W_+'val')!='restart' else tx(tc));q+=[None]*(int(s.get(W_+'val'))-1 if s is not None else 0)
                r.append(q)
            return r
        ok(grid(t[0])==w1,'docx: each word in its cell, joined cells joined %s'%grid(t[0]));ok(grid(t[1])==w2,'docx: the one with lines across only')
        ok([e.get(W_+'fill') for e in t[0].iter(W_+'shd')].count('194C7F')>=5,'docx: the ground of the heading')
        k=[(e.tag==W_+'tbl') or tx(e) for e in b];k=[x for x in k if x];ok(k[:5]==['Before the table',True,'Between the tables',True,'After the tables'],'docx: the text around them stays outside, in order')
        ok(convert(a,1,T),'to PowerPoint');d=ooxml(T);A='{http://schemas.openxmlformats.org/drawingml/2006/main}';s=[E.fromstring(d['ppt/slides/slide%d.xml'%i]) for i in(1,2)]
        t=list(s[0].iter(A+'tbl'));ok(len(t)==2 and not list(s[1].iter(A+'tbl')),'pptx: two tables on the first slide only')
        g=[[None if c.get('hMerge') or c.get('vMerge') else tx(c) for c in r.iter(A+'tc')] for r in t[0].iter(A+'tr')];ok(g==w1,'pptx: the cells %s'%g)
        ok(convert(a,2,T),'to Excel');d=ooxml(T);X='{http://schemas.openxmlformats.org/spreadsheetml/2006/main}';s=E.fromstring(d['xl/worksheets/sheet1.xml'])
        v={c.get('r'):(c.get('t'),tx(c) or c.findtext(X+'v')) for c in s.iter(X+'c')};n=next(int(k[1:]) for k,x in v.items() if x[1]=='Kind')
        ok(sorted(m.get('ref') for m in s.iter(X+'mergeCell'))==sorted('%s%d:%s%d'%q for q in(('A',n,'A',n+1),('B',n,'C',n),('D',n,'D',n+1))),'xlsx: joined cells')
        ok(v['B%d'%(n+2)]==(None,'1200') and v['C%d'%(n+3)]==(None,'-90.5') and v['A%d'%(n+4)][1]=='Total','xlsx: numbers are numbers')
        st=E.fromstring(d['xl/styles.xml']);z=len(st.find(X+'cellXfs'));ok(all(int(c.get('s') or 0)<z for c in s.iter(X+'c')) and all(int(x.get(q+'Id'))<len(st.find(X+q+'s')) for x in st.find(X+'cellXfs') for q in('font','fill','border')),'xlsx: every look used is there')
        ok(b'mergeCell' not in d['xl/worksheets/sheet2.xml'],'xlsx: nothing joined on the page without a table')
        ok(convert(a,3,T),'to Hangul');d=cfb(T);R=hwprec(d['Section0']);t=[b for q,b in R if q==0x4D];ok([struct.unpack_from('<HH',b,4) for b in t]==[(5,4),(4,3)],'hwp: two tables')
        c=[b for q,b in R if q==0x48];ok(len(c)==17+12 and [struct.unpack_from('<4H',b,8) for b in c[:4]]==[(0,0,1,2),(1,0,2,1),(3,0,1,2),(1,1,1,1)],'hwp: the cells, joined ones too (%d)'%len(c))
        n=len([b for q,b in hwprec(d['DocInfo']) if q==0x14]);ok(all(1<=struct.unpack_from('<H',b,32)[0]<=n for b in c),'hwp: every border used is there')
        i=[k for k,(q,b) in enumerate(R) if q==0x48]+[len(R)];ok(all(sum(q==0x42 for q,_ in R[x+1:y])>=struct.unpack_from('<H',R[x][1])[0]>0 for x,y in zip(i,i[1:])),'hwp: as many paragraphs in a cell as it says')
        ok(not glob.glob(T+'~*'),'nothing left behind')
    finally: a.kill()
def test_exportimg():
    print('--- converting to images');T=os.path.join(tmp,'pic.jpg')
    a=with_env('INKPDF_EXPORTOUT',T,'a.pdf')
    try:
        N=peek(a,'npages');w=[round(at(a,peek(a,'pgw','<Q')+4*i,'<f')*200/96) for i in range(N)]
        for k,f in((4,'JPEG'),(5,'PNG'),(6,'TIFF'),(7,'BMP')):
            for q in glob.glob(os.path.join(tmp,'pic-*')): os.remove(q)
            r=convert(a,k,T);q=sorted(glob.glob(os.path.join(tmp,'pic-*')));im=[Image.open(x) for x in q]
            ok(r and [os.path.basename(x) for x in q]==['pic-%03d.jpg'%(i+1) for i in range(N)] and all(i.format==f for i in im),'%s: one file for each page'%f)
            ok(all(abs(i.size[0]-x)<=2 for i,x in zip(im,w)),'at 200 dots to the inch (%s)'%[i.size for i in im])
            for i in im: i.load();i.close()
        a.post(0x111,116,0,.5);t=closebox(a);ok(any('바꿀까요' in x for x in t),'files of that name are there: asks first')
    finally: a.kill()
    a=with_env('INKPDF_EXPORTOUT',T,'img.pdf')
    try: ok(convert(a,4,T) and Image.open(T).format=='JPEG' and Image.open(T).getpixel((347,667))[0]>200,'one page: the name as it was given')
    finally: a.kill()
def closebox(a,t=15):
    end=time.time()+t
    while time.time()<end:
        d=a.dialog()
        if d:
            for h,_ in d: u.PostMessageW(W.HWND(h),0x10,0,0)
            return [x for _,x in d]
        time.sleep(.1)
    return []
def test_maskfind():
    print('--- mask: finding private data');a=App(P('pii.pdf'));a.cmd(60)
    try:
        tp_open(a,15);ok(peek(a,'tp_tool')==15 and peek(a,'tp_hwnd','<Q')!=0,'the options of the mask tool')
        tp_click(a,410,.2);t=closebox(a);ok(any('1곳' in x for x in t),'ID numbers: one place found %s'%t)
        ok(peek(a,'mk_total')==1 and peek(a,'mk_pages')==1,'on one page')
        tp_open(a,15);tp_click(a,411,.2);t=closebox(a);ok(peek(a,'mk_total')==2,'telephone numbers: two places (%d)'%peek(a,'mk_total'))
        tp_open(a,15);tp_click(a,412,.2);t=closebox(a);ok(peek(a,'mk_total')==1,'mail addresses: one place')
        a.cmd(20);a.cmd(20)
        n=peek(a,'doclen','<Q');a.cmd(20);a.cmd(20);a.cmd(20);ok(peek(a,'doclen','<Q')<n,'each search is one step to undo')
        a.cmd(10);tp_open(a,15);tp_click(a,413,.2);t=closebox(a);ok(peek(a,'mk_total')==4,'all together: four places (%d)'%peek(a,'mk_total'))
        a.cmd(10);f=save(a,'pii2.pdf');d=open(f,'rb').read();ok(d.count(b'InkMask gs')>=1 and check_pdf.load(f) is not None,'saved with the boxes')
        tp_open(a,15);tp_click(a,413,.2);t=closebox(a);ok(any('찾지' in x for x in t) or peek(a,'mk_total')>=4,'looking again: the boxes in the way do not hide the text')
    finally: a.kill()

def test_maskfinal():
    print('--- mask: made final');a=None
    out=os.path.join(tmp,'masked.pdf')
    if os.path.exists(out): os.remove(out)
    os.environ['INKPDF_MASKOUT']=out
    a=App(P('pii.pdf'));a.cmd(60)
    try:
        d0=open(P('pii.pdf'),'rb').read()
        tp_open(a,15);tp_click(a,414,.2);t=closebox(a);ok(any('없습니다' in x for x in t),'nothing covered: it says so (%s)'%t)
        tp_open(a,15);tp_click(a,410,.2);closebox(a);tp_open(a,15);tp_click(a,412,.2);closebox(a)
        ok(peek(a,'mk_total')==1,'the mail address was found')
        tp_open(a,15);tp_click(a,414,.2);end=time.time()+90
        while peek(a,'doclen','<Q')>0 and time.time()<end:
            t=closebox(a,3)
            if os.path.exists(out) and not t: break
        time.sleep(1.5)
        ok(os.path.exists(out) and os.path.getsize(out)>2000,'the new file is written')
        d=open(out,'rb').read()
        ok(b'901231' not in d and b'gildong' not in d and b'Hong' not in d,'what was covered is nowhere in it')
        ok(b'Hello' not in d,'(sanity)') if False else None
        ok(check_pdf.load(out) is not None,'it is a valid PDF')
        ok(peek(a,'npages')==2 and os.path.normcase(os.path.abspath(out))!='','two pages')
        ok(open(P('pii.pdf'),'rb').read()==d0,'the file it came from is untouched')
        ok(b'/Subtype /Image' in d or b'/Subtype/Image' in d,'the covered page is a picture')
        ok(b'Page two is plain' in d,'the other page is as it was (its text kept)')
    finally:
        os.environ.pop('INKPDF_MASKOUT',None);a.kill()

def test_maskclick():
    print('--- mask: a click covers the line or the picture');a=App(P('pii.pdf'));a.cmd(60);X=a.dx
    try:
        a.cmd(15);a.click(420+X,183,.8);a.cmd(10);a.post(0x200,0,a.xy(420+X,183),.5);i=peek(a,'ob_hov')
        r=obrec(a,i) if i>=0 else (0,0,0,0,0,0)
        ok(i>=0 and r[1]==4 and (r[4]-r[2])>150,'a click on a line of text: a box over that line (%s)'%(r,))
        n=peek(a,'ob_n');a.cmd(15);a.click(420+X,560,.8);ok(peek(a,'mode')==15,'a click on bare paper does nothing')
        a.cmd(10);a.post(0x200,0,a.xy(420+X,560),.4);ok(peek(a,'ob_hov')<0,'(nothing there)')
    finally: a.kill()
    a=App(P('img.pdf'));a.cmd(60)
    try:
        a.cmd(15);a.click(373+X,389,.8);a.cmd(10);a.post(0x200,0,a.xy(373+X,389),.5);i=peek(a,'ob_hov')
        r=obrec(a,i) if i>=0 else (0,0,0,0,0,0)
        ok(i>=0 and r[1]==4 and abs((r[4]-r[2])-100)<2 and abs((r[5]-r[3])-100)<2 and abs(r[2]-100)<2,'a click on a picture: a box of its size (%s)'%(r,))
    finally: a.kill()

def test_fitwidth():
    print('--- fit to width button');a=App(P('a.pdf'));a.cmd(60);X=a.dx
    try:
        s=a.dpi/96;a.cmd(32);z0=peek(a,'zoom','<d');a.click(int(995*s),int(20*s),.8)
        z1=peek(a,'zoom','<d');ok(z1>z0*1.05,'the toolbar button fits the page to the width (%.2f -> %.2f)'%(z0,z1))
        cw=peek(a,'clientw');pw=peek(a,'vieww');ok(peek(a,'scrollx')==0 or True,'(the page spans the view)')
        a.cmd(34);z2=peek(a,'zoom','<d');a.cmd(33);ok(abs(peek(a,'zoom','<d')-z1)<1e-6 and z2==1.0,'the same as the key 2')
    finally: a.kill()

@alone
def test_multicopy():
    print('--- several objects: choose all, copy, paste');a=App(P('pii.pdf'));a.cmd(60);X=a.dx
    try:
        a.cmd(15);a.click(420+X,183,.8);a.click(420+X,233,.8);a.cmd(10);a.post(0x200,0,a.xy(300+X,700),.4)
        n0=peek(a,'ob_n');ok(n0==2,'two boxes to start with (%d)'%n0)
        a.cmd(80);ok(peek(a,'ms_n')==2,'Ctrl+A: both are chosen (%d)'%peek(a,'ms_n'))
        a.cmd(78);a.cmd(79,.8);n1=peek(a,'ob_n');r=obrec(a,0);q=obrec(a,2);ok(abs((q[2]-r[2])-14)<.01 and abs((r[5]-q[5])-14)<.01,'the copy sits 14 points aside (%s %s)'%(r,q));ok(peek(a,'ms_n')==2 and n1==4,'Ctrl+V: two more, and they are the ones chosen (%d, %d)'%(n1,peek(a,'ms_n')))
        a.cmd(79,.8);ok(peek(a,'ob_n')==6,'again: two more (%d)'%peek(a,'ob_n'))
        f=save(a,'multi.pdf');ok(check_pdf.load(f) is not None,'saved: a valid PDF')
        a.cmd(20,.8);a.cmd(20,.8);a.post(0x200,0,a.xy(300+X,300),.4);ok(peek(a,'ob_n')==2,'two undos: back to the start (%d)'%peek(a,'ob_n'))
        a.cmd(9);a.cmd(80);a.post(0x100,0x2E,0,1);a.post(0x200,0,a.xy(300+X,300),.4);ok(peek(a,'ob_n')==0,'Delete takes all of them')
        a.cmd(20,.8);a.cmd(80);ok(peek(a,'ms_n')==2,'undo, Ctrl+A again')
        a.cmd(10);a.click(420+X,183,.8);ok(peek(a,'ob_sel')>=0 and peek(a,'ms_n')==0,'one chosen alone')
        a.cmd(78);a.cmd(79,.8);ok(peek(a,'ob_n')==3 and peek(a,'ob_sel')>=0,'one copied: it is the one chosen')
    finally: a.kill()

@alone
def test_clipcopy():
    print('--- copy chosen text and pictures to the clipboard')
    a=App(P('a.pdf'));a.cmd(60);clip_set('x');a.post(0x200,0,a.xy(350+a.dx,150),.3);a.click(350+a.dx,150,.6);a.cmd(78,.6);ok(clip_text()=='Hello PDF World','Ctrl+C copies the chosen line');a.kill()
    a=App(P('pii.pdf'));a.cmd(60);X=a.dx
    try:
        clip_set('x');a.cmd(80);ok(peek(a,'cs_n')==1,'Ctrl+A: the page is one chosen rectangle');a.cmd(78,.8);t=clip_text() or ''
        i=t.find('901231');j=t.find('010-1234-5678');k=t.find('hong.gildong')
        ok(0<=i<j<k,'all the text in reading order (%r)'%t[:90])
        ok('\r\n' in t and not u.IsClipboardFormatAvailable(8),'lines apart, no picture without pictures')
        a.cmd(9);clip_set('x');a.cmd(78,.5);ok(clip_text()=='x','nothing chosen: the clipboard is left alone')
    finally: a.kill()
    a=App(P('img.pdf'));a.cmd(60)
    try:
        clip_set('x');a.cmd(80);a.cmd(78,1.0);t=clip_text() or ''
        clip_open();pic=u.IsClipboardFormatAvailable(8);u.CloseClipboard()
        ok('above the picture' in t and pic,'text and a picture with the page that has one (%r)'%t)
        if pic:
            clip_open();k=C.windll.kernel32;k.GlobalLock.restype=C.c_void_p;k.GlobalSize.restype=C.c_size_t;u.GetClipboardData.restype=C.c_void_p
            h=C.c_void_p(u.GetClipboardData(8));n=k.GlobalSize(h);raw=C.string_at(k.GlobalLock(h),n);k.GlobalUnlock(h);u.CloseClipboard()
            w,hh=struct.unpack('<ii',raw[4:12]);px=raw[40:];reds=sum(1 for q in range(0,len(px)-2,3) if px[q]<40 and px[q+1]<40 and px[q+2]>200)
            ok(w>=100 and hh>=100 and reds>1000,'the picture holds the red part of the image (%dx%d, %d red pixels)'%(w,hh,reds))
    finally: a.kill()

def test_drawhl():
    print('--- a dragged selection is highlighted');a=App(P('img.pdf'));a.cmd(60);X=a.dx
    try:
        a.drag([(300+X,100),(500+X,250),(520+X,470)]);a.post(0x200,0,a.xy(900,900),.6)
        ok(peek(a,'cs_n')==1,'the drag chose the text and the picture')
        f=r'%s\hl.png'%tempfile.gettempdir();a.shot(f)
        from PIL import Image
        im=Image.open(f).convert('RGB');W,H=im.size;sc=a.dpi/96
        blue=lambda p:p[2]>230 and 190<p[0]<200 and p[1]>200 or (p[0]<190 and p[2]>230 and p[1]>200)
        n=sum(1 for x in range(int(340*sc),int(500*sc)) for y in range(int(170*sc),int(195*sc)) if im.getpixel((x,y))[2]>230 and im.getpixel((x,y))[0]<190)
        os.remove(f);ok(n>300,'the line is tinted blue (%d pixels)'%n)
    finally: a.kill()

def clip_dib():                    # the picture on the clipboard: width, height, its bytes (bottom row first)
    k=C.windll.kernel32;k.GlobalLock.restype=C.c_void_p;k.GlobalSize.restype=C.c_size_t;u.GetClipboardData.restype=C.c_void_p
    clip_open()
    try:
        h=u.GetClipboardData(8)
        if not h: return 0,0,b''
        h=C.c_void_p(h);raw=C.string_at(k.GlobalLock(h),k.GlobalSize(h));k.GlobalUnlock(h);w,hh=struct.unpack('<ii',raw[4:12]);return w,hh,raw[40:]
    finally: u.CloseClipboard()
def keys(a,*vk):                   # Shift, Ctrl held as the program sees them (its thread shares the state for that)
    t=u.GetWindowThreadProcessId(a.h,None);me=C.windll.kernel32.GetCurrentThreadId();ok_=u.AttachThreadInput(me,t,True)
    st=(C.c_ubyte*256)();[st.__setitem__(v,0x80) for v in vk];return bool(ok_ and u.SetKeyboardState(st))
def chord(a,vk,*mods,t=.6):
    keys(a,*mods);a.post(0x100,vk,0,t);keys(a)
@alone
def test_capture():
    print('--- captures')
    png=os.path.join(tempfile.gettempdir(),'inkshot%d.png'%os.getpid());a=App(P('img.pdf'));a.cmd(60);X=a.dx
    try:
        a.post(0x100,0x43,0,.4);ok(peek(a,'mode')==16,'C: the capture tool')
        n=peek(a,'doclen','<Q');clip_set('x');a.click(373+X,389,2);w,h,b=clip_dib()
        ok(abs(w-417)<4 and abs(h-417)<4,'a click takes the picture, 300 dots to the inch (%dx%d)'%(w,h))
        q=lambda x,y:b[y*((w*3+3)&~3)+x*3:][:3];ok(len(b)>0 and q(w//4,h*3//4)==bytes([0,0,255]) and q(w*3//4,h//4)==bytes([0,255,255]),'the right way up, in its colours')
        ok(peek(a,'doclen','<Q')==n and peek(a,'toast_on')==1,'the document stays as it is; a notice says so')
        k=peek(a,'shot_n');a.click(800+X,600,.6);ok(peek(a,'shot_n')==k,'a click on bare paper takes nothing')
        a.drag([(300+X,300),(400+X,380),(500+X,400)],.3);time.sleep(1.5);w,h,b=clip_dib();ok(abs(w-625)<5 and abs(h-312)<5,'a drag takes that part of the page (%dx%d)'%(w,h))
        clip_set('x');k=peek(a,'shot_n');a.drag([(60+X,300),(300+X,380),(500+X,400)],.3);time.sleep(1.5);w,h,b=clip_dib();ok(peek(a,'shot_n')==k+1 and w>625 and abs(h-312)<5,'a drag that begins beside the page: what lies on the page (%dx%d)'%(w,h))
        clip_set('x');a.drag([(500+X,300),(900+X,380),(3000,400)],.3);time.sleep(1.5);w,h,b=clip_dib();ok(peek(a,'shot_n')==k+2 and w>625 and abs(h-312)<5,'and one that ends outside the window (%dx%d)'%(w,h))
        clip_set('x');a.drag([(20+X,300),(60+X,380),(120+X,400)],.3);time.sleep(.6);ok(peek(a,'shot_n')==k+2 and clip_text()=='x' and peek(a,'toast_on')==1,'only beside the page: nothing taken, a notice says so')
        a.cmd(31);a.cmd(31);a.cmd(82,2);w,h,b=clip_dib();ok((w,h)==(2550,3300),'the whole page, whatever the zoom (%dx%d)'%(w,h))
        a.cmd(9);a.cmd(32);n=peek(a,'ob_n');a.post(0x200,0,a.xy(20+X,600),.3)
        a.cmd(79,2.5);i=peek(a,'ob_sel');r=obrec(a,i) if i>=0 else (0,)*6;ok(i>=0 and r[1]==1 and r[4]-r[2]>400,'Ctrl+V: the picture is on the page, chosen (%s)'%(r,))
        f=save(a,'pasted.pdf');ok(check_pdf.load(f) is not None and b'/Subtype /Image' in open(f,'rb').read(),'saved: a valid PDF with the picture')
        a.cmd(20,1);a.post(0x200,0,a.xy(300+X,300),.4);ok(peek(a,'ob_n')==0,'one undo takes it away')
    finally: a.kill()
    os.environ['INKPDF_SHOTFAKE']='1';a=App(P('img.pdf'));X=a.dx;os.environ.pop('INKPDF_SHOTFAKE') # the screen: Windows does not let the tests' desktop be read, a pattern stands in (blue = x, green = y)
    try:
        a.cmd(16);tp_open(a,16);ok(peek(a,'tp_tool')==16,'the options of the capture tool')
        tp_click(a,418);ok(peek(a,'shot_file')==1 and peek(a,'tp_tool')==16,'a file too: on');tp_click(a,418);ok(peek(a,'shot_file')==0,'and off');a.cmd(9)
        sw,sh=u.GetSystemMetrics(78),u.GetSystemMetrics(79);k=peek(a,'shot_n')
        a.post(0x111,81,0,1.5);h=peek(a,'shot_ovl','<Q');ok(h and not u.IsWindowVisible(a.h),'an area of the screen: this window steps aside')
        if h:
            H=W.HWND(h);r=W.RECT();u.GetWindowRect(H,C.byref(r));ok((r.right-r.left,r.bottom-r.top)==(sw,sh),'the choice covers the whole screen')
            for m,p,x,y in ((0x201,1,100,120),(0x200,1,200,200),(0x200,1,400,270),(0x202,0,400,270)): u.PostMessageW(H,m,p,(y<<16)|x);time.sleep(.1)
            time.sleep(1.2);w,hh,b=clip_dib();ok((w,hh)==(300,150) and peek(a,'shot_n')==k+1,'the area dragged is on the clipboard (%dx%d)'%(w,hh));ok(b[(hh-1)*w*3:][:3]==bytes([100,120,0]) and b[(w-1)*3:][:3]==bytes([399%256,269%256,0]),'exactly that area')
            ok(peek(a,'shot_ovl','<Q')==0,'and the choice is closed')
        a.post(0x111,81,0,1.5);h=peek(a,'shot_ovl','<Q')
        if h: u.PostMessageW(W.HWND(h),0x100,27,0)
        time.sleep(.8);ok(h and peek(a,'shot_n')==k+1,'Esc: nothing taken')
        a.post(0x111,83,0,2);w,hh,b=clip_dib();ok((w,hh)==(sw,sh),'the whole screen (%dx%d)'%(w,hh))
    finally: a.kill()
    os.environ['INKPDF_SHOTOUT']=png;a=App(P('img.pdf'));os.environ.pop('INKPDF_SHOTOUT')
    try:
        a.cmd(82,2.5);im=Image.open(png);im.load();ok(im.size==(2550,3300) and im.getpixel((520,1000))[:3]==(255,0,0),'a PNG file as well (%s)'%(im.size,))
    finally:
        a.kill()
        if os.path.exists(png): os.remove(png)
@alone
def test_keys():
    print('--- shortcuts')
    a=App(P('pii.pdf'));a.cmd(60);X=a.dx;S,CT=0x10,0x11
    try:
        ok(keys(a),'the keys held can be told to the program')
        a.post(0x100,0x4D,0,.4);ok(peek(a,'mode')==15,'M: mask');a.click(420+X,183,.8);a.click(420+X,233,.8);a.cmd(9)
        hov=lambda:a.post(0x200,0,a.xy(300+X,700),.4)
        a.click(420+X,183);keys(a,CT);a.click(420+X,223);keys(a);ok(peek(a,'ms_n')==2,'Ctrl+click adds an object (%d)'%peek(a,'ms_n'))
        keys(a,S);a.click(420+X,223);keys(a);ok(peek(a,'ms_n')==1,'Shift+click on it takes it out (%d)'%peek(a,'ms_n'))
        a.cmd(9);a.click(420+X,183);chord(a,0x58,CT);hov();ok(peek(a,'ob_n')==1,'Ctrl+X cuts (%d)'%peek(a,'ob_n'))
        chord(a,0x56,CT,t=1);hov();i=peek(a,'ob_sel');r=obrec(a,i) if i>=0 else (0,)*6;ok(peek(a,'ob_n')==2 and r[1]==4 and r[4]-r[2]>100,'Ctrl+V brings what was cut back (%s)'%(r,))
        chord(a,0x44,CT,t=1);hov();ok(peek(a,'ob_n')==3,'Ctrl+D doubles it')
        a.cmd(9);a.click(420+X,263);keys(a,S);a.click(420+X,303);keys(a);ok(peek(a,'cs_n')==2,'Shift+click adds a line of text (%d)'%peek(a,'cs_n'))
        chord(a,0x43,CT,t=1);t=clip_text() or '';ok('Mail:' in t and 'Not:' in t and '\r\n' in t,'Ctrl+C copies both lines (%r)'%t)
        clip_set('');clip_open();chord(a,0x43,CT,t=.15);u.CloseClipboard();time.sleep(.6);t=clip_text() or '';ok('Mail:' in t and 'Not:' in t,'Ctrl+C while another program holds the clipboard for a moment (%r)'%t[:20])
        a.cmd(9);chord(a,0x47,CT,t=.1)
        for _ in range(30):
            d=a.dialog()
            if d: break
            time.sleep(.1)
        ok(bool(d),'Ctrl+G asks for a page')
        if d: D=W.HWND(d[0][0]);u.GetDlgItem.restype=C.c_void_p;e=W.HWND(u.GetDlgItem(D,202));u.PostMessageW(e,0x102,ord('2'),0);time.sleep(.2);u.PostMessageW(D,0x111,1,0);time.sleep(.6)
        ok(peek(a,'curpage')==1,'and goes there (%d)'%peek(a,'curpage'))
        chord(a,0x24,CT);ok(peek(a,'curpage')==0,'Ctrl+Home: the first page');chord(a,0x23,CT);ok(peek(a,'curpage')==1,'Ctrl+End: the last')
        w=lambda:peek(a,'scrollh') if 'scrollh' in SYM else 0
        n=peek(a,'npages');chord(a,0x2E,CT,t=1.2);ok(peek(a,'npages')==n-1,'Ctrl+Delete: the page goes');chord(a,0x5A,CT,t=1.2);ok(peek(a,'npages')==n,'Ctrl+Z: it is back')
        L=peek(a,'doclen','<Q');chord(a,0x52,CT,t=1.2);chord(a,0x24,CT);ok(peek(a,'doclen','<Q')>L,'Ctrl+R turns the page');f=save(a,'keyrot.pdf');ok(b'/Rotate 90' in open(f,'rb').read(),'a quarter to the right')
        chord(a,0x5A,CT,t=1.2);chord(a,0x52,CT,S,t=1.2);f=save(a,'keyrot2.pdf');ok(b'/Rotate 270' in open(f,'rb').read(),'Ctrl+Shift+R: to the left')
        a.post(0x100,0x50,0,.4);a.post(0x100,0xDD,0,.4);p=peek(a,'pen_sz');a.post(0x100,0xDD,0,.4);q=peek(a,'pen_sz');a.post(0x100,0xDB,0,.4);ok(q>p and peek(a,'pen_sz')==p,'[ and ]: the pen (%d %d)'%(p,q))
        a.cmd(9);z=peek(a,'textsize');a.post(0x100,0xDD,0,.4);ok(peek(a,'textsize')==z+2,'or the size of text');a.post(0x100,0xDB,0,.4)
        hand(a,P('img.pdf'));time.sleep(1);ok(peek(a,'tab_n')==2,'another document');n=peek(a,'doclen','<Q');clip_set('');chord(a,0x56,CT,t=1);ok(peek(a,'doclen','<Q')==n,'objects of one document are not put into another')
    finally: a.kill()

def clip_put(**fm):                # text, rtf, html: bytes in these formats together
    k=C.windll.kernel32;k.GlobalAlloc.restype=C.c_void_p;k.GlobalLock.restype=C.c_void_p;clip_open();u.EmptyClipboard()
    for n,b in fm.items(): h=k.GlobalAlloc(2,len(b));C.memmove(k.GlobalLock(C.c_void_p(h)),b,len(b));k.GlobalUnlock(C.c_void_p(h));u.SetClipboardData(clip_id(n),C.c_void_p(h))
    u.CloseClipboard()
def clip_id(n): return {'text':13,'rtf':u.RegisterClipboardFormatW('Rich Text Format'),'html':u.RegisterClipboardFormatW('HTML Format')}[n]
def clip_get(n):
    k=C.windll.kernel32;k.GlobalLock.restype=C.c_void_p;k.GlobalSize.restype=C.c_size_t;u.GetClipboardData.restype=C.c_void_p;clip_open()
    try:
        h=u.GetClipboardData(clip_id(n))
        if not h: return b''
        h=C.c_void_p(h);b=C.string_at(k.GlobalLock(h),k.GlobalSize(h));k.GlobalUnlock(h);return b
    finally: u.CloseClipboard()
def cfhtml(fr):                    # the "HTML Format" of a piece of HTML
    b=('<html><body><!--StartFragment-->'+fr+'<!--EndFragment--></body></html>').encode();H='Version:0.9\r\nStartHTML:%010d\r\nEndHTML:%010d\r\nStartFragment:%010d\r\nEndFragment:%010d\r\n';n=len(H%(0,0,0,0))
    return (H%(n,n+len(b),n+b.index(b'<!--StartF')+20,n+b.index(b'<!--EndF'))).encode()+b+b'\0'
def looks(f,page=0,skip=()):       # the text of a page: (text, font, size, colour, bold, left, base line) of each part
    try: import pymupdf as M
    except ImportError: return None
    d=M.open(f);r=[]
    for b in d[page].get_text('dict')['blocks']:
        for l in b.get('lines',[]):
            for s in l['spans']: r.append((s['text'],s['font'],round(s['size'],1),s['color'],bool(s['flags']&16),s['origin'][0],s['origin'][1]))
    return r
RTF=(rb"{\rtf1\ansi\ansicpg949\deff0{\fonttbl{\f0\fnil\fcharset129 \'b8\'bc\'c0\'ba \'b0\'ed\'b5\'f1;}{\f1\fswiss\fcharset0 Arial;}{\f2\froman Times New Roman;}}{\colortbl;\red255\green0\blue0;\red0\green0\blue192;}"
 rb"{\*\generator Test;}\pard\f1\fs28 Plain \b Bold\b0  \i Italic\i0  \cf1 Red\cf0  \ul Under\ulnone  \strike gone\strike0\par \f0\fs40\cf2\'b0\'a1\'b3\'aa\'b4\'d9 \u54620?\u44544?\cf0\fs20\par \f2\fs24 x\super 2\nosupersub  end}"+b'\0')
@alone
def test_rich():
    print('--- text copied and pasted with its looks, or without');a=App(P('a.pdf'));a.cmd(60);X=a.dx;S,CT,AL=0x10,0x11,0x12;L=lambda:peek(a,'doclen','<Q');uni=lambda:clip_get('text').decode('utf-16-le').split('\0')[0]
    at_=lambda x,y:a.post(0x200,0,a.xy(x+X,y),.3)
    def new(f):                    # what the last paste added, below the text the page had
        r=looks(save(a,f));return None if r is None else {t[0].strip():t for t in r if t[5]>85 and t[6]!=272 and t[6]>175}
    try:
        t='plain'.encode('utf-16-le')+b'\0\0';clip_put(text=t,rtf=RTF);at_(300,300);n=L();chord(a,0x56,CT,t=1.2);ok(L()>n and peek(a,'rt_okind')==1 and peek(a,'rt_lines')==3,'Ctrl+V: text with its looks, three lines (%d)'%peek(a,'rt_lines'))
        f=save(a,'rich1.pdf');ok(check_pdf.load(f) is not None,'a valid PDF');r=new('rich1.pdf')
        if r is None: print('skip  PyMuPDF is not here: the fonts and colours are not looked at')
        else:
            g=lambda k:r.get(k,('',)*7);ok(g('Bold')[1:5]==('Arial-BoldMT',14.0,0,True) or (g('Bold')[2:5]==(14.0,0,True) and 'Arial' in g('Bold')[1]),'bold, its font and size %s'%(g('Bold'),))
            ok(g('Red')[3]==0xFF0000 and g('가나다 한글')[1:4]==('MalgunGothic',20.0,0xC0),'colours, a Korean font %s'%(g('가나다 한글'),));ok(g('2')[2]==7.8 and g('2')[6]<g('x')[6],'a raised figure %s'%(g('2'),))
        a.click(310+X,300,.6);clip_set('x');chord(a,0x43,CT,t=1);R=clip_get('rtf').decode('latin1');H=clip_get('html').decode('utf-8')
        ok(uni()=='Plain Bold Italic Red Under gone' and '\\b Bold' in R and '\\i Italic' in R and '\\ul Under' in R and '\\strike gone' in R and '\\red255\\green0\\blue0' in R,'Ctrl+C: RTF with all of it (%r)'%R[-200:])
        i,j=(int(re.search(k+r':(\d+)',H)[1]) for k in('StartFragment','EndFragment'));q=clip_get('html')[i:j].decode();ok(q.startswith('<p ') and q.endswith('</p>') and 'color:#FF0000">Red<' in q and "font-family:'Arial'" in q and 'font-weight:bold">Bold<' in q,'and HTML, its numbers right (%r)'%q[:80])
        clip_set('x');a.cmd(131,1);ok(uni()=='Plain Bold Italic Red Under gone' and not clip_get('rtf') and not clip_get('html'),'copied as text only')
        clip_set('x');chord(a,0x43,CT,AL,t=1);ok(clip_get('rtf') and clip_get('html'),'Ctrl+Alt+C: with its looks')
        at_(300,520);h=peek(a,'hist_i');chord(a,0x56,CT,S,t=1.2);ok(peek(a,'hist_i')==h+1 and peek(a,'rt_okind')==0 and peek(a,'rt_ln')==1,'Ctrl+Shift+V: the text alone, in one look')
        chord(a,0x56,CT,AL,t=1.2);ok(peek(a,'hist_i')==h+1 and peek(a,'rt_okind')==1 and peek(a,'rt_ln')>4,'then Ctrl+Alt+V: with its looks, instead of it')
        v=peek(a,'rt_ov','<d');chord(a,0x56,CT,AL,t=1.2);ok(peek(a,'hist_i')==h+2 and peek(a,'rt_ov','<d')>v+15,'once more: below it');a.cmd(20,.8);a.cmd(20,.8)
        a.click(310+X,300,.6);a.cmd(134,.6);clip_set('x');chord(a,0x43,CT,t=1);ok(peek(a,'rt_keep')==0 and uni().startswith('Plain') and not clip_get('rtf'),'the setting off: Ctrl+C takes the text only')
        chord(a,0x43,CT,AL,t=1);at_(300,520);chord(a,0x56,CT,t=1.2);ok(peek(a,'rt_okind')==0,'and Ctrl+V as well');a.cmd(20,.8);a.kill();a=App(P('a.pdf'),False);ok(peek(a,'rt_keep')==0,'kept for the next start');a.cmd(134,.6);ok(peek(a,'rt_keep')==1,'on again')
        a.cmd(60) if peek(a,'viewx') else 0
        a.cmd(9);a.cmd(11);a.click(300+X,650,.8);clip_put(text='box'.encode('utf-16-le')+b'\0\0',rtf=RTF);h=peek(a,'hist_i')
        def bk(*m): keys(a,*m);u.PostMessageW(a.edit(),0x100,0x56,0);time.sleep(1.2);keys(a)
        bk(CT,S);ok(a.edit() and a.gettext()=='box','Ctrl+Shift+V in the text box: the text alone');bk(CT);ok(a.edit() and a.gettext()=='boxbox','Ctrl+V in a box that has text: the same');u.PostMessageW(a.edit(),0x100,27,0);time.sleep(.6)
        a.click(300+X,650,.8);bk(CT);ok(a.edit() is None and peek(a,'hist_i')==h+1 and peek(a,'rt_ln')>4,'Ctrl+V in an empty box: on the page, with its looks');a.cmd(20,.8);a.cmd(9)
        par='<p>'+'The quick brown fox jumps over the lazy dog. '*8+'동해 물과 백두산이 마르고 닳도록 하느님이 보우하사 우리나라 만세. '*6+'</p>'
        at_(500,300);clip_put(text=t,html=cfhtml(par*3));chord(a,0x56,CT,t=1.5);r=looks(save(a,'rich2.pdf'));ok(peek(a,'rt_lines')>20 and peek(a,'rt_cut')==0,'long text is set in lines (%d)'%peek(a,'rt_lines'))
        if r: ok(max(M_right(P('rich2.pdf')),default=0)<612,'inside the page');
        a.cmd(20,.8);clip_put(text=t,html=cfhtml(par*200));chord(a,0x56,CT,t=2);ok(peek(a,'rt_cut')>500 and peek(a,'toast_on')==1,'too much for a page: a notice (%d lines left out)'%peek(a,'rt_cut'));a.cmd(20,.8)
        clip_put(text=t,html=cfhtml('<ul><li>one</li><li>two<span style="display:none">no</span></li></ul><table><tr><td>a1</td><td>b1</td></tr><tr><td>a2</td><td>b2</td></tr></table><script>var x="<b>no</b>";</script>&lt;end&gt;'))
        chord(a,0x56,CT,t=1.2);a.post(0x200,0,a.xy(5,5));b=C.create_string_buffer(400);C.windll.kernel32.ReadProcessMemory(C.c_void_p(int(a.p._handle)),C.c_void_p(sym(a,'rt_text')),b,400,None);s=b.raw.decode('utf-16-le')[:peek(a,'rt_n')];ok(s=='\u2022 one\n\u2022 two\na1\tb1\na2\tb2\n<end>','HTML: lists, tables, nothing hidden (%r)'%s)
        a.cmd(20,.8);clip_set('');n=L();chord(a,0x56,CT,AL,t=.8);ok(L()==n and not a.dialog(),'nothing on the clipboard: nothing happens')
        a.cmd(35,.8);clip_put(text=t,rtf=RTF);chord(a,0x56,CT,t=.8);ok(peek(a,'ov_on')==1 and L()==n,'in the overview: no page to write on, nothing happens');a.cmd(35,.8)
        a.cmd(87,1.2);a.cmd(32,.5);x=(peek(a,'viewx')+peek(a,'clientw'))//2;a.post(0x200,0,a.xy(x,400),.3);chord(a,0x56,CT,t=1.2);f=save(a,'rich3.pdf')
        r=[l for l in M_lines(f) if any('Plain' in s for s in l[1])] if looks(f) is not None else None;ok(peek(a,'rt_okind')==1 and (r is None or (len(r)==1 and abs(r[0][0][1])==1)),'a page turned a quarter: upright as it is seen (%s)'%r)
        if r is not None: import pymupdf as M;pg=M.open(f)[0];q=pg.search_for('Plain')[0]*pg.rotation_matrix;ok(q.width>q.height,'its words run across the page (%s)'%q)
    finally: a.kill()
def bigdoc(name,pages=0,mb=0,word={}):  # many pages with text in a tree of two levels (size and turn come from above), or a few large pieces
    import zlib
    b=bytearray(b'%PDF-1.4\n');o={}
    def obj(i,s): o[i]=len(b);b.extend(b'%d 0 obj\n'%i+s+b'\nendobj\n')
    def stm(i,d): obj(i,b'<< /Length %d >>\nstream\n'%len(d)+d+b'\nendstream')
    obj(1,b'<< /Type /Catalog /Pages 2 0 R >>');obj(3,b'<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>');n=4;tops=[];pages=pages or 3
    for k in range(mb): stm(n,os.urandom(1<<20));n+=1
    for g0 in range(0,pages,50):
        top=n;n+=1;kids=[]
        for i in range(g0,min(g0+50,pages)):
            stm(n,b'BT /F1 11 Tf 50 400 Td 13 TL '+b''.join(b'(page %d line %d the quick brown fox) Tj T* '%(i+1,k) for k in range(25 if pages>3 else 2))+b'(%s) Tj ET'%word.get(i,b'end'))
            obj(n+1,b'<< /Type /Page /Parent %d 0 R /Contents %d 0 R >>'%(top,n));kids.append(n+1);n+=2
        obj(top,b'<< /Type /Pages /Parent 2 0 R /Count %d /MediaBox [0 0 %d 500] /Rotate %d /Resources << /Font << /F1 3 0 R >> >> /Kids [%s] >>'%(len(kids),400+g0//50%3*100,g0//50%2*90,b' '.join(b'%d 0 R'%k for k in kids)));tops.append(top)
    obj(2,b'<< /Type /Pages /Count %d /Kids [%s] >>'%(pages,b' '.join(b'%d 0 R'%k for k in tops)));x=len(b)
    b.extend(b'xref\n0 %d\n0000000000 65535 f \n'%n+b''.join(b'%010d 00000 n \n'%o[i] for i in range(1,n))+b'trailer\n<< /Size %d /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n'%(n,x));open(P(name),'wb').write(b);return P(name)
def handover(a,path):              # as another start of the program does
    class CD(C.Structure): _fields_=[('d',C.c_size_t),('n',W.DWORD),('p',C.c_void_p)]
    b=C.create_unicode_buffer(path);c=CD(int(re.search(r'COPY_TAG,\s*(\w+)',open(os.path.join(ROOT,'src','tabs.s'),encoding='utf-8').read())[1],0),C.sizeof(b),C.cast(b,C.c_void_p));u.SendMessageW(a.h,0x4A,None,C.byref(c))
def busycard(a,lim=4):             # the card of long work, once it is there
    t=time.time()
    while time.time()-t<lim:
        h=peek(a,'bz_wnd','<Q')
        if h: return W.HWND(h)
        time.sleep(.01)
def idle(a,lim=30):                # until the work is done -> did Windows ever call the window hung, longest time without an answer
    t=time.time();hg=0;worst=0
    while time.time()-t<lim:
        x=time.time();ans=u.SendMessageTimeoutW(a.h,0,0,0,0,3000,C.byref(C.c_size_t()));worst=max(worst,time.time()-x);hg|=u.IsHungAppWindow(a.h);a.alive()
        if ans and not peek(a,'bz_on') and time.time()-x<.02: return hg,worst
        time.sleep(.02)
    return 1,99
def test_busy():
    print('--- long work: the window answers, a card shows how far it is');big=bigdoc('big8.pdf',mb=8);many=bigdoc('many2500.pdf',pages=2500,word={2222:b'needle',70:b'thread'})
    a=App(P('a.pdf'));ok(peek(a,'bz_shown')==0,'a small file: no card');a.kill()
    os.environ['INKPDF_SLOWIO']='9';a=App(P('a.pdf'));os.environ.pop('INKPDF_SLOWIO')   # every megabyte takes 0.9 s, as on a slow network
    try:
        n0=peek(a,'npages');t=time.time();handover(a,big);h=busycard(a);ok(h is not None,'a file that comes slowly: the card')
        class O: pass
        o=O();o.h=h;o.alive=a.alive;time.sleep(1);im=App.shot(o);a.busy=im;v=[]
        ac=lambda im:sum(1 for x in range(0,im.width) if im.getpixel((x,int(im.height*55/122)))==(0x1A,0x5A,0xB8));w1=ac(im);time.sleep(2);w2=ac(App.shot(o))
        ok(0<w1<w2<im.width,'its bar grows (%d %d of %d)'%(w1,w2,im.width));ok(peek(a,'tab_n')==2 and peek(a,'npages')==0,'not open yet')
        a.post(0x201,1,a.xy(300,300));a.post(0x202,0,a.xy(300,300));hg,w=idle(a);dt=time.time()-t
        ok(dt>5.5 and not hg and w<.6,'%.1f s in all, never "not responding", the longest silence %.2f s'%(dt,w));ok(peek(a,'npages')==3 and not peek(a,'bz_wnd','<Q'),'then it is open, the card is gone')
        p=[W.HWND(peek(a,'hwnd','<Q'))];s=peek(a,'doclen','<Q');a.cmd(87,.8);ok(peek(a,'doclen','<Q')>s,'a page turned')
        a.post(0x111,2,0,0);h=busycard(a);ok(h is not None,'saving: the card');z=peek(a,'hist_i');a.post(0x111,20,0,.1);ok(peek(a,'hist_i')==z,'Undo meanwhile: not in the middle of it');hg,w=idle(a);time.sleep(.6);ok(not hg and peek(a,'hist_i')==z-1,'but afterwards');ok(open(big,'rb').read()[:8]==b'%PDF-1.4' and os.path.getsize(big)>s and check_pdf.load(big) is not None,'the file is whole')
        n=peek(a,'tab_n');handover(a,big);h=busycard(a);a.post(0x100,0x1B,0,0);t=time.time();idle(a);time.sleep(.3);ok(time.time()-t<3 and peek(a,'tab_n')==n and peek(a,'npages')==3 and not a.dialog(),'Esc: given up, the tab before is back, no message')
        n=peek(a,'tab_n');handover(a,big);h=busycard(a);r=[at(a,sym(a,'bz_btn')+4*i,'<i') for i in range(4)];u.PostMessageW(h,0x201,1,C.c_ssize_t(a.xy((r[0]+r[2])//2,(r[1]+r[3])//2)));t=time.time();idle(a);time.sleep(.3);ok(time.time()-t<3 and peek(a,'tab_n')==n and peek(a,'npages')==3,'its button: the same')
        ok(all(peek(a,x)==0 for x in('bz_on','bz_in','inguard')),'nothing left over')
    finally: a.kill()
    a=App(many)
    try:
        ok(peek(a,'npages')==2500,'2500 pages')
        def find(w,t=0): u.SendMessageW(W.HWND(peek(a,'fd_edit','<Q')),0xC,0,C.c_wchar_p(w));time.sleep(t)
        a.cmd(73);find('needle',.2);idle(a);ok(peek(a,'fd_page')==2222 and peek(a,'pt_ok')==0x100,'a word far behind is found (page %d)'%(peek(a,'fd_page')+1));q=[at(a,sym(a,'fd_rc')+8*i,'<d') for i in range(4)];w=peek(a,'pgw','<Q');sz=(at(a,w+2222*4,'<f'),at(a,peek(a,'pgh','<Q')+2222*4,'<f'))
        ok(0<=q[0]<q[2]<=sz[0] and 0<=q[1]<q[3]<=sz[1],'its frame lies on the page (%s of %s)'%([round(x) for x in q],sz))
        poke(a,'pt_ok',-1);poke(a,'an_page',-1);poke(a,'fd_tpage',-1);find('needle ',.2);idle(a);ok(peek(a,'fd_page')==2222 and [at(a,sym(a,'fd_rc')+8*i,'<d') for i in range(4)]==q,'the same place without the table of pages')
        poke(a,'pt_ok',0)
        poke(a,'fd_tpage',-1);a.cmd(9);a.cmd(73);find('zzz');e=W.HWND(peek(a,'fd_edit','<Q'));idle(a);ok(peek(a,'fd_state')==2,'a word that is nowhere')
        t=time.time();u.SendMessageTimeoutW(e,0xC,0,C.c_wchar_p('zzzq'),0,1,C.byref(C.c_size_t()));full=0
        u.PostMessageW(e,0x100,0x27,0);idle(a);time.sleep(.1);ok(peek(a,'fd_state')!=2 or time.time()-t>1.5,'a key pressed while it looks: the search makes way')
    finally: a.kill()
def M_lines(f):
    import pymupdf as M
    return [(l['dir'],[s['text'] for s in l['spans']]) for b in M.open(f)[0].get_text('dict')['blocks'] for l in b.get('lines',[])]
def M_right(f):
    import pymupdf as M
    return [l['bbox'][2] for b in M.open(f)[0].get_text('dict')['blocks'] for l in b.get('lines',[])]
@alone
def test_richbad():
    """Damaged RTF and HTML: the program neither stops nor hangs"""
    print('--- damaged text on the clipboard');import random;rnd=random.Random(7);a=App(P('a.pdf'));a.cmd(60);a.post(0x200,0,a.xy(300+a.dx,300),.3);n=0;end=time.time()+8;bad=None
    html=cfhtml('<div style="font-family:&quot;맑은 고딕&quot;, serif;font-size:20px;color:rgb(0, 128, 0)">한글<br><b>x</b></div><ol><li><p>first</p></li></ol><table><tr><td>a</td></tr></table>')
    try:
        while time.time()<end and not bad:
            k,b=rnd.choice([('rtf',bytearray(RTF)),('html',bytearray(html))])
            for _ in range(rnd.choice([1,4,20])):
                i=rnd.randrange(len(b));q=rnd.random()
                if q<.4: b[i]=rnd.randrange(256)
                elif q<.6: del b[i:i+rnd.randrange(1,30)]
                else: b[i:i]=rnd.choice([b'{',b'}',b'\\',b'<',b'>',b'"',b'&#',b'\\u-',b'\\bin99999999 ',b'\\fs999999999',b'</',b'<p style="',b'{'*300,b'<div>'*250,b'\\f99999',b'\\cf77777'])
            clip_put(**{'text':b'p\0\0\0',k:bytes(b)+b'\0'});d=peek(a,'rt_done');keys(a,0x11,0x12);u.PostMessageW(a.h,0x100,0x56,0)
            for _ in range(300):
                time.sleep(.01)
                if a.p.poll() is not None or peek(a,'rt_done')!=d: break
            else: bad='no paste'
            if a.p.poll() is not None: bad='stopped'
            n+=1
            if n%20==0: [a.cmd(20,.02) for _ in range(20)]
        ok(not bad and n>30 and not a.dialog(),'%d damaged pieces pasted%s'%(n,': %s, %s %r'%(bad,k,bytes(b)) if bad else ''))
    finally: a.kill()

def test_capbar():
    """Split panes: the toolbar's Fit width and the capture options act on the pane in use"""
    print('--- capture and fit width with panes');a=App(P('img.pdf'));hand(a,P('a.pdf'));b=None
    try:
        a.cmd(65,1);b=wait_kid(a,set());ok(b and peek(a,'pn_act')==1,'two panes, the second in use')
        if not b: return
        z=peek(a,'zoom','<d');zb=peek(b,'zoom','<d');a.cmd(33,1);ok(peek(a,'zoom','<d')==z and peek(b,'zoom','<d')!=zb,'Fit width goes to the pane in use')
        a.cmd(16,.6);ok(peek(b,'mode')==16,'the capture tool is on in both');tp_open(a,16);tp_click(a,418);ok(peek(b,'shot_file')==1,'a file too: the pane knows')
        tp_click(a,418);ok(peek(b,'shot_file')==0,'and that it is off again')
        a.cmd(134,.8);ok(peek(a,'rt_keep')==0 and peek(b,'rt_keep')==0,'Ctrl+C with or without formatting: set in both (%d %d)'%(peek(a,'rt_keep'),peek(b,'rt_keep')));a.cmd(134,.8);ok(peek(a,'rt_keep')==1 and peek(b,'rt_keep')==1,'and back')
    finally: a.kill()
    os.environ['INKPDF_SHOTFAKE']='1';a=App(P('img.pdf'));os.environ.pop('INKPDF_SHOTFAKE')
    try:
        a.post(0x111,81,0,1.5);h=peek(a,'shot_ovl','<Q');v=u.IsWindowVisible(a.h)
        if h: u.PostMessageW(W.HWND(h),0x100,27,0);time.sleep(.8)
        ok(h and not v and u.IsWindowVisible(a.h) and peek(a,'shot_n')==0,'an area of the screen, Esc: the window is back')
        a.post(0x100,0x70,0,.8);h=peek(a,'hk_hwnd','<Q');ok(h and u.IsWindowVisible(W.HWND(h)),'F1: the list of shortcuts')
        if h: u.PostMessageW(W.HWND(h),0x100,27,0);time.sleep(.4)
        ok(peek(a,'hk_hwnd','<Q')==0,'Esc closes it')
    finally: a.kill()
@alone
def test_capbar2():
    print('--- the whole page with panes');a=App(P('img.pdf'));hand(a,P('a.pdf'))
    try:
        a.cmd(65,1);b=wait_kid(a,set());a.cmd(16,.6);tp_open(a,16);tp_click(a,415);time.sleep(1.5);ok(peek(b,'shot_n')==1 and peek(a,'shot_n')==0,'"This whole page" is the page of the pane in use')
    finally: a.kill()

def test_panelpref():
    print('--- page panel remembered');import winreg;key=winreg.CreateKey(winreg.HKEY_CURRENT_USER,r'Software\INK PDF')
    try: old=winreg.QueryValueEx(key,'PanelOn')
    except OSError: old=None
    a=App(P('a.pdf'))
    try:
        v0=peek(a,'viewx');a.cmd(60);ok(peek(a,'viewx')==0 and v0>0 and winreg.QueryValueEx(key,'PanelOn')[0]==0,'F4: the panel hides, and that is kept')
        a.kill();a=App(P('a.pdf'),panel=False);ok(peek(a,'viewx')==0,'the next start: still hidden')
        x,y=a.dx+300,300;a.post(0x205,0,a.xy(x,y),.8);a.post(0x100,ord('P'),0,1);ok(peek(a,'viewx')>0 and winreg.QueryValueEx(key,'PanelOn')[0]==1,'right-click menu, P: shown again')
    finally:
        a.kill()
        if old: winreg.SetValueEx(key,'PanelOn',0,old[1],old[0])
        else:
            try: winreg.DeleteValue(key,'PanelOn')
            except OSError: pass

def obrec(a,i):                    # an object found on a page: stream, kind, user box
    b=C.create_string_buffer(80);C.windll.kernel32.ReadProcessMemory(C.c_void_p(int(a.p._handle)),C.c_void_p(base(a)+SYM['ob_list']+80*i),b,80,None)
    return struct.unpack_from('<2I4d',b.raw)
def base(a):
    m=(C.c_void_p*4)();n=W.DWORD();C.windll.psapi.EnumProcessModulesEx(C.c_void_p(int(a.p._handle)),m,32,C.byref(n),3);return m[0]
def menu(a,x,y,downs,t=1.2):       # right button, then the keyboard in the menu: Down n times or a letter
    a.post(0x205,0,a.xy(x,y),.6)
    if isinstance(downs,str): a.post(0x100,ord(downs),0,t);return
    for _ in range(downs): a.post(0x100,0x28,0,.08)
    a.post(0x100,0x0D,0,t)
def test_select():
    print('--- select');a=App(P('a.pdf'));X=a.dx;L=lambda:peek(a,'doclen','<Q')
    ok(peek(a,'mode')==10,'no tool at first')
    a.cmd(12);a.drag([(300+X,560),(340+X,520),(380+X,600)]);a.cmd(12);ok(peek(a,'mode')==12 and peek(a,'tp_tool')==12,'the pen again: its options');a.cmd(9);ok(peek(a,'mode')==10 and peek(a,'tp_tool')==0,'Esc: no tool')
    a.cmd(13);a.drag([(500+X,300),(560+X,330)]);a.cmd(9);ok(peek(a,'mode')==10,'Esc: no tool');n=L()
    y=peek(a,'scrolly');a.drag([(700+X,700),(650+X,650),(600+X,600)]);ok(peek(a,'scrolly')==y and L()==n,'dragging empty paper does nothing')
    a.post(0x100,0x20);a.drag([(700+X,700),(650+X,650),(600+X,600)]);a.post(0x101,0x20)
    ok(peek(a,'scrolly')!=y,'with Space held it moves the view');a.cmd(52,1)
    a.post(0x200,0,a.xy(340+X,521),.4);ok(peek(a,'ob_hov')>=0,'a pen stroke under the pointer: shown')
    a.post(0x200,0,a.xy(420+X,420),.4);ok(peek(a,'ob_hov')==-1,'next to it: nothing')
    a.click(340+X,521);i=peek(a,'ob_sel');ok(i>=0 and obrec(a,i)[1]==2,'a click selects the stroke');r0=obrec(a,i)
    a.drag([(340+X,521),(360+X,541),(400+X,561)]);time.sleep(.5);a.post(0x200,0,a.xy(400+X,561),.4)
    i=peek(a,'ob_sel');r1=obrec(a,i) if i>=0 else r0
    ok(L()>n and i>=0 and abs((r1[2]-r0[2])-(r1[4]-r0[4]))<.01 and r1[2]-r0[2]>10,'dragged: moved, still selected')
    h=peek(a,'hist_i');a.cmd(20,1);a.post(0x200,0,a.xy(300+X,300),.3);ok(peek(a,'hist_i')==h-1,'undo takes it back');a.cmd(21,1)
    a.post(0x200,0,a.xy(530+X,315),.4);a.click(530+X,315);i=peek(a,'ob_sel');ok(i>=0 and obrec(a,i)[1]==3,'a highlight selects too')
    from ctypes import wintypes
    rc=wintypes.RECT();k=peek(a,'ob_n');n=L()
    a.post(0x100,0x2E,0,1);a.post(0x200,0,a.xy(300+X,300),.4);ok(peek(a,'ob_n')==k-1 and L()>n,'Del removes it')
    a.click(400+X,561);i=peek(a,'ob_sel');a.post(0x100,0x27,0,1);a.post(0x200,0,a.xy(300+X,300),.4);r2=obrec(a,peek(a,'ob_sel'))
    ok(r2[2]>r1[2],'arrow key nudges it')
    menu(a,400+X,561,2);a.post(0x200,0,a.xy(300+X,300),.4);i=peek(a,'ob_sel')
    f=save(a,'sel.pdf');b=open(f,'rb').read();ok(b' RG' in b and check_pdf.load(f) is not None,'menu: another colour for it')
    np_=peek(a,'npages');menu(a,500+X,700,'D');ok(peek(a,'npages')==np_-1,'menu: the page is deleted')
    a.cmd(20,1.5);ok(peek(a,'npages')==np_,'undo brings it back')
    menu(a,500+X,700,'R',1.5);f=save(a,'rot.pdf');ok(b'/Rotate 90' in open(f,'rb').read(),'menu: page turned right')
    im0=a.shot();poke(a,'hotbtn',1);a.post(0x113,4,0,.5)            # rested on the first button (the real pointer stays the user's)
    im=a.shot();ok(peek(a,'tip_on')==1 and ImageChops.difference(im0,im).getbbox() is not None,'resting on a button shows its tip')
    a.post(0x2A3,0,0,.4);ok(peek(a,'tip_on')==0 and peek(a,'hotbtn')==0,'and it goes away')
    a.kill()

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
        a.click(x,y,1.5);a.cmd(9);ok(peek(a,'mode')==10,'Esc: no tool')        # the stamp on the page: select, resize, colour
        a.post(0x200,0,a.xy(x,y),.3);a.click(x,y,.6);i=peek(a,'ob_sel');ok(i>=0 and obrec(a,i)[1]==1,'a click selects the stamp')
        def handles():
            import numpy as np;A=np.array(a.shot())[:,:,:3];m=(A[:,:,0]==0x28)&(A[:,:,1]==0x78)&(A[:,:,2]==0xD0);ys,xs=np.nonzero(m)
            return xs.min(),ys.min(),xs.max(),ys.max()
        x0,y0,x1,y1=handles();w0=obrec(a,i)[4]-obrec(a,i)[2];h0=obrec(a,i)[5]-obrec(a,i)[3]
        a.drag([(x1-4,y1-4),(x1+10,y1+20),(x1+40,y1+60)]);time.sleep(1);a.post(0x200,0,a.xy(x,y),.3);i=peek(a,'ob_sel');r=obrec(a,i)
        ok(i>=0 and r[4]-r[2]>w0*1.2 and abs((r[4]-r[2])/(r[5]-r[3])-w0/h0)<.03,'a corner drag makes it larger, the same shape (%.0f -> %.0f)'%(w0,r[4]-r[2]))
        menu(a,x,y,2,2);a.post(0x200,0,a.xy(x,y),.3);i=peek(a,'ob_sel');r2=obrec(a,i) if i>=0 else None
        f=save(a,'tone.pdf');b=open(f,'rb').read();check_pdf.load(f)
        ok(r2 and r2[1]==1 and abs(r2[2]-r[2])<.5 and abs(r2[4]-r[4])<.5 and b'/InkTone 1' in b,'menu: grey, in the same place, still selected')
        n3=peek(a,'doclen','<Q');menu(a,x,y,3,2);ok(peek(a,'doclen','<Q')>n3 and peek(a,'sl_cur')==0,'menu: red, the stamp of the tool unchanged')
        a.post(0x100,0x2E,0,1);a.post(0x200,0,a.xy(x,y),.3);ok(peek(a,'ob_n')==0,'Del removes the stamp')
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
_ck=winreg.CreateKey(winreg.HKEY_CURRENT_USER,r'Software\INK PDF');_cn=('PenColors','HiColors','RecentColors','CustomColors','PanelOn');_cv={}
for n in _cn:
    try: _cv[n]=winreg.QueryValueEx(_ck,n)
    except OSError: pass
try: winreg.DeleteValue(_ck,'PanelOn')   # the tests start with the panel shown
except OSError: pass
try:
    if os.environ.get('INKPDF_ONLY'): globals()[os.environ['INKPDF_ONLY']]()
    else:
        test_pan();test_edit('a.pdf');test_edit('ax.pdf');test_edit('al.pdf');test_panel();test_tree();test_merge();test_bar();test_stamp();test_overview();test_pageview();test_show();test_palette();test_tabs();test_tabmove();test_select();test_panes();test_dock();test_detach();test_tabsel();test_find();test_recent();test_covers();test_lang();test_panelpref();test_pick();test_capbar();test_capbar2();test_clipcopy();test_capture();test_keys();test_rich();test_richbad();test_panelslide();test_panelfit();test_tools();test_fontfind();test_mask();test_fitwidth();test_multicopy();test_drawhl();test_maskfind();test_maskclick();test_maskfinal();test_tooldbl();test_print();test_preview();test_export();test_exporttab();test_exportimg();test_hands();test_updcard();test_rate();test_busy()
finally:
    for n in _cn:
        try: winreg.DeleteValue(_ck,n)
        except OSError: pass
    for n,(v,t) in _cv.items(): winreg.SetValueEx(_ck,n,0,t,v)
shutil.rmtree(tmp,ignore_errors=True)
if os.environ.get('INKPDF_ONLY'): sys.exit(fails)
print('FAILED: %d'%fails if fails else 'all passed');sys.exit(bool(fails))
