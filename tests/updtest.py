# Updating from start to end, against a server on this computer: builds two copies of the source
# in a temporary folder (one that asks 127.0.0.1, and a newer one it is offered).
# python tests/updtest.py [folder for pictures]
import sys,os,re,shutil,subprocess,tempfile,threading,time,hashlib,socket,http.server
here=os.path.dirname(os.path.abspath(__file__));root=os.path.dirname(here);sys.path.insert(0,here)
W0=os.environ.get('INKPDF_UPD')
if not W0:                         # uitest.py starts this again on its hidden desktop: build only once
    W0=os.environ['INKPDF_UPD']=tempfile.mkdtemp(prefix='inkupd')
    k=socket.socket();k.bind(('127.0.0.1',0));port=os.environ['INKPDF_UPORT']=str(k.getsockname()[1]);k.close()   # a free one
    def build(o,ver):
        s=os.path.join(W0,'src_'+o);os.makedirs(s);shutil.copytree(os.path.join(root,'src'),os.path.join(s,'src'));shutil.copy(os.path.join(root,'build.ps1'),s)
        for f,a,b in (('update.s','"github.com"','"127.0.0.1"'),('defs.s','UPD_PORT,443','UPD_PORT,'+port),('defs.s','UPD_FLAGS,0x00800000','UPD_FLAGS,0'),('version.s',r'"([\d.]+)"','"%s"'%ver if ver else r'"\1"')):
            f=os.path.join(s,'src',f);t=open(f,encoding='utf-8').read();assert re.search(a,t),a
            open(f,'w',encoding='utf-8',newline='\n').write(re.sub(a,b,t))
        return subprocess.Popen(['powershell','-NoProfile','-ExecutionPolicy','Bypass','-File',os.path.join(s,'build.ps1'),'-OutDir',os.path.join(W0,o)],stdout=subprocess.DEVNULL)
    for b in [build('old',None),build('new','999.8.7')]: assert b.wait()==0,'build failed'
os.environ['INKPDF_OUT']=os.path.join(W0,'old')
f=os.path.join(here,'uitest.py');src=open(f,encoding='utf-8').read();src=src[:src.index('import winreg                     # drawing')]
g={'__file__':os.path.abspath(__file__),'__name__':'upd'};exec(compile(src,f,'exec'),g)
App,P,peek,u,W,C,ok,EXE=(g[k] for k in ('App','P','peek','u','W','C','ok','EXE'))
pics=sys.argv[1] if len(sys.argv)>1 else None
new=open(os.path.join(W0,'new','inkpdf.exe'),'rb').read();sha=hashlib.sha256(new).hexdigest()
class S: ver='999.8.7';bad=False;delay=.08;length=True
class H(http.server.BaseHTTPRequestHandler):
    def log_message(s,*a): pass
    def do_GET(s):
        txt=s.path.endswith('update.txt');b=(S.ver+' '+sha+'\n').encode() if txt else new
        if S.bad and not txt: b=b[:-1]+b'x'
        s.send_response(200)
        if S.length: s.send_header('Content-Length',str(len(b)))
        s.end_headers()
        try:
            for i in range(0,len(b),8192): s.wfile.write(b[i:i+8192]);s.wfile.flush();time.sleep(0 if txt else S.delay)
        except OSError: pass
def serve(): 
    http.server.ThreadingHTTPServer.allow_reuse_address=False;v=http.server.ThreadingHTTPServer(('127.0.0.1',int(os.environ['INKPDF_UPORT'])),H);threading.Thread(target=v.serve_forever,daemon=True).start();return v
def state(a): return peek(a,'uc_state')
def until(a,s,t=12):
    e=time.time()+t
    while time.time()<e and state(a)!=s: time.sleep(.03)
    return state(a)==s
def press(a,n,t=.3):
    x0,y0,x1,y1=g['struct'].unpack('<4i',peek(a,'uc_r%d'%n,'<16s'))
    u.PostMessageW(W.HWND(peek(a,'uc_hwnd','<Q')),0x202,0,((y0+y1)//2<<16)|((x0+x1)//2));time.sleep(t);a.alive()
def pic(a,n):
    im=a.shot();w,h=im.size
    if pics: im.crop((w-380,h-190,w,h)).save(os.path.join(pics,'upd_%s.png'%n))
    return im
def windows():
    r=[]
    def cb(h,l):
        b=C.create_unicode_buffer(400);u.GetClassNameW(W.HWND(h),b,64)
        if b.value=='InkPdfViewer':
            p=W.DWORD();u.GetWindowThreadProcessId(W.HWND(h),C.byref(p));u.GetWindowTextW(W.HWND(h),b,400);r.append((h,p.value,b.value))
        return 1
    T=C.WINFUNCTYPE(C.c_int,C.c_void_p,C.c_void_p);u.EnumWindows(T(cb),0);return r
oldexe=open(EXE,'rb').read()
a=App(P('a.pdf'));g['hand'](a,P('many.pdf'));kid=None;inst=[]
try:
    a.cmd(70);ok(until(a,6),'no server: could not check');pic(a,'nocheck')
    sv=serve();S.ver='0.0.1';press(a,1);ok(until(a,2),'tried again: this is the latest');pic(a,'latest');press(a,2);ok(state(a)==0 and not peek(a,'uc_hwnd','<Q'),'closed')
    S.ver='999.8.7';a.cmd(70);ok(until(a,3) and peek(a,'upd_new')==1,'a new version: the card tells');pic(a,'new')
    ok(not a.dialog(),'no message box')
    press(a,1);time.sleep(.5);press(a,2);ok(state(a)==0,'given up: the card goes')
    for _ in range(100):
        if not peek(a,'upd_busy'): break
        time.sleep(.05)
    ok(not peek(a,'upd_busy') and not peek(a,'upd_cancel') and not os.path.exists(EXE+'.new'),'and the download stops')
    S.bad=True;S.delay=0;a.cmd(70);press(a,1);ok(until(a,8),'a damaged download is not taken');pic(a,'noload')
    ok(open(EXE,'rb').read()!=new,'the program is as it was')
    S.bad=False;S.length=False;S.delay=.05;press(a,1);time.sleep(.4);ok(state(a)==4 and peek(a,'upd_total')==0,'length not told: the bar just runs');pic(a,'run');press(a,2,1)
    S.length=True;S.delay=.08;a.cmd(70);press(a,1,0);seen=[];got=[];mid=0
    while state(a)==4 and len(seen)<900:
        seen.append(peek(a,'uc_shown'));got.append(peek(a,'upd_got'))
        if not mid and seen[-1]>550: pic(a,'load');mid=1
        time.sleep(.01)
    ok(until(a,5),'done: start again?');seen.append(peek(a,'uc_shown'));pic(a,'done')   # full for one tick only: a look may come too late, the value stays
    ok(seen==sorted(seen) and len(set(seen))>15 and seen[-1]==1000,'the bar runs from start to end (%d steps)'%len(set(seen)))
    ok(peek(a,'upd_total')==len(new) and max(got)==len(new),'by the bytes that came')
    ok(open(EXE,'rb').read()==new,'the program is replaced')
    press(a,2);a.cmd(70);ok(state(a)==5,'later: the button asks again')
    old=a.p.pid;u.PostMessageW(W.HWND(peek(a,'uc_hwnd','<Q')),0x202,0,(lambda r:((r[1]+r[3])//2<<16)|((r[0]+r[2])//2))(g['struct'].unpack('<4i',peek(a,'uc_r1','<16s'))))
    for _ in range(60):
        time.sleep(.1);w=[x for x in windows() if x[1]!=old]
        if w and a.p.poll() is not None: break
    ok(a.p.poll() is not None and len(w)==1,'started again, the old one is gone')
    time.sleep(1.5);kid=[x for x in windows() if x[1]!=old][0]
    ok('many.pdf' in kid[2],'with the open document (%s)'%kid[2])
    h=C.windll.kernel32.OpenProcess(0x1F0FFF,0,kid[1])
    class Q: pass
    q=Q();q.p=Q();q.p._handle=h
    ok(peek(q,'tab_n')==2,'and the other tab')
    # the installer: it asks first, and the newest one takes over
    d=os.path.join(g['tmp'],'dl');os.makedirs(d);setup=os.path.join(d,'InkPdfSetup.exe');open(setup,'wb').write(oldexe)
    newset=os.path.join(tempfile.gettempdir(),'InkPdfSetup-new.exe')
    if os.path.exists(newset): os.remove(newset)
    def pids(n): return [int(l.split('","')[1]) for l in subprocess.run(['tasklist','/FI','IMAGENAME eq '+n,'/FO','CSV','/NH'],capture_output=True,text=True).stdout.splitlines() if l.startswith('"'+n)]
    def dialogs(pid):
        r=[];T=C.WINFUNCTYPE(C.c_int,C.c_void_p,C.c_void_p)
        def cb(h,l):
            p=W.DWORD();u.GetWindowThreadProcessId(W.HWND(h),C.byref(p));b=C.create_unicode_buffer(64);u.GetClassNameW(W.HWND(h),b,64)
            if p.value==pid and b.value=='#32770' and u.IsWindowVisible(W.HWND(h)): r.append(h)
            return 1
        u.EnumWindows(T(cb),0);return r
    def wait_dialog(n,t=10):
        e=time.time()+t
        while time.time()<e:
            for pid in pids(n):
                if dialogs(pid): return pid
            time.sleep(.2)
    S.ver='999.8.7';S.bad=False;S.delay=0;p0=subprocess.Popen([setup]);inst.append(p0)
    pid=wait_dialog('InkPdfSetup-new.exe');ok(pid is not None,'an old installer: the newest one opens in its place')
    ok(p0.poll() is not None and not pids('InkPdfSetup.exe'),'and the old one is gone');ok(os.path.exists(newset) and open(newset,'rb').read()==new,'the one that opened is the newest')
    if pid: subprocess.run(['taskkill','/F','/PID',str(pid)],capture_output=True)
    time.sleep(.5)
    S.bad=True;p1=subprocess.Popen([setup]);inst.append(p1)
    ok(wait_dialog('InkPdfSetup.exe') is not None and not pids('InkPdfSetup-new.exe'),'a download that fails the check: this installer goes on by itself')
    p1.kill();S.bad=False;S.ver='0.0.1';p2=subprocess.Popen([setup]);inst.append(p2)
    ok(wait_dialog('InkPdfSetup.exe') is not None and not pids('InkPdfSetup-new.exe'),'already the newest: it goes on by itself')
    p2.kill()
finally:
    for q in inst:
        if q.poll() is None: q.kill()
    for pid in pids('InkPdfSetup-new.exe'): subprocess.run(['taskkill','/F','/PID',str(pid)],capture_output=True)
    time.sleep(.3)
    try: os.remove(os.path.join(tempfile.gettempdir(),'InkPdfSetup-new.exe'))
    except OSError: pass
    if a.p.poll() is None: a.kill()
    if kid: subprocess.run(['taskkill','/F','/PID',str(kid[1])],capture_output=True)
    time.sleep(.5);shutil.rmtree(g['tmp'],ignore_errors=True);shutil.rmtree(W0,ignore_errors=True)
print('FAILED: %d'%g['fails'] if g['fails'] else 'all passed');sys.exit(bool(g['fails']))
