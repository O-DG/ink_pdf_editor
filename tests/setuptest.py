# Installing, updating and removing, from start to end, with a copy of the source built in a temporary
# folder under names of its own (registry keys, folder, shortcuts, file type, window class): the
# INK PDF installed on this computer and its settings are not touched. On a hidden desktop.
# python tests/setuptest.py [folder for pictures]
import sys,os,re,shutil,subprocess,tempfile,time,winreg,datetime,ctypes as C
from ctypes import wintypes as W
here=os.path.dirname(os.path.abspath(__file__));root=os.path.dirname(here)
src=open(os.path.join(here,'uitest.py'),encoding='utf-8').read()     # its hidden desktop, under another name
exec(compile(src[:src.index('import winreg,atexit')].replace('InkPdfTest','InkPdfTestS'),'uitest.py','exec'))
from PIL import Image
u=C.windll.user32;g=C.windll.gdi32;u.SetProcessDpiAwarenessContext(C.c_void_p(-4))
for f in ('GetDC','GetDlgItem'): getattr(u,f).restype=C.c_void_p
for f in ('CreateCompatibleDC','CreateCompatibleBitmap','SelectObject','CreateFontW'): getattr(g,f).restype=C.c_void_p
pics=sys.argv[1] if len(sys.argv)>1 else None;fails=0
def ok(c,t):
    global fails
    fails+=not c;print('ok  ' if c else 'FAIL',t,flush=True)
NAME='INK PDF itest';HK=winreg.HKEY_CURRENT_USER;KA='Software\\'+NAME;KU=r'Software\Microsoft\Windows\CurrentVersion\Uninstall\InkPdfITest';KC=r'Software\Classes\.pdfitest'
T=tempfile.mkdtemp(prefix='inkset');d=os.path.join(T,'s');os.makedirs(d);shutil.copytree(os.path.join(root,'src'),os.path.join(d,'src'));shutil.copy(os.path.join(root,'build.ps1'),d)
def edit(f,*p):
    f=os.path.join(d,'src',f);t=open(f,encoding='utf-8').read()
    for a,b in p: assert a in t,(f,a);t=t.replace(a,b)
    open(f,'w',encoding='utf-8',newline='\n').write(t)
edit('setup.s',(r'Software\\INK PDF',r'Software\\'+NAME),(r'Uninstall\\InkPdf',r'Uninstall\\InkPdfITest'),('InkPdf.Document','InkPdfITest.Document'),(r'Software\\Classes\\.pdf',r'Software\\Classes\\.pdfitest'),
 (r'Applications\\inkpdf.exe',r'Applications\\inkpdfitest.exe'),(r'RegisteredApplications\0INK PDF\0',r'RegisteredApplications\0'+NAME+r'\0'),('appname: .asciz "INK PDF"','appname: .asciz "%s"'%NAME),
 (r'\\INK PDF.lnk',r'\\'+NAME+'.lnk'),(r'\\Programs\\INK PDF',r'\\Programs\\'+NAME))
edit('stamp.s',("'P','D','F',0","'P','D','F',' ','i','t','e','s','t',0"))
edit('rate.s',(r'rt_dir: .asciz "\\INK PDF"',r'rt_dir: .asciz "\\'+NAME+'"'))
for f in ('main.s','pane.s','setup.s','tabs.s'): edit(f,('"InkPdfViewer"','"InkPdfITestView"'))
left=[l for l in open(os.path.join(d,'src','setup.s'),encoding='utf-8') if re.search(r'(Software\\\\INK PDF|Uninstall\\\\InkPdf|Classes\\\\\.pdf|Applications\\\\inkpdf)(?!( |)i?itest|ITest)',l)]
assert not left,left
subprocess.run(['powershell','-NoProfile','-ExecutionPolicy','Bypass','-File',os.path.join(d,'build.ps1')],stdout=subprocess.DEVNULL,check=True)
SETUP=os.path.join(T,'InkPdfSetup.exe');shutil.copy(os.path.join(d,'build','inkpdf.exe'),SETUP);data=open(SETUP,'rb').read()
VER=re.search(r'"([\d.]+)"',open(os.path.join(d,'src','version.s')).read())[1]
def folder(n): b=C.create_unicode_buffer(300);C.windll.shell32.SHGetFolderPathW(None,n,None,0,b);return b.value
DIR=os.path.join(folder(0x1C),'Programs',NAME);EXE=os.path.join(DIR,'inkpdf.exe');DESK=os.path.join(folder(0x10),NAME+'.lnk');MENU=os.path.join(folder(2),NAME+'.lnk')
def val(k,n):
    try:
        with winreg.OpenKey(HK,k) as h: return winreg.QueryValueEx(h,n)[0]
    except OSError: return None
def put(k,n,v):
    with winreg.CreateKey(HK,k) as h: winreg.SetValueEx(h,n,0,winreg.REG_DWORD if isinstance(v,int) else winreg.REG_SZ,v)
def drop(k,n):
    try:
        with winreg.OpenKey(HK,k,0,winreg.KEY_SET_VALUE) as h: winreg.DeleteValue(h,n)
    except OSError: pass
def tree(k):
    try:
        with winreg.OpenKey(HK,k,0,winreg.KEY_ALL_ACCESS) as h:
            while 1:
                try: tree(k+'\\'+winreg.EnumKey(h,0))
                except OSError: break
        winreg.DeleteKey(HK,k)
    except OSError: pass
def run(exe,*a): return subprocess.run([exe,*a],timeout=30).returncode
def until(f,t=20):
    e=time.time()+t
    while time.time()<e:
        if f(): return True
        time.sleep(.1)
    return False
def windows(pid,cls):
    r=[]
    def cb(h,l):
        p=W.DWORD();u.GetWindowThreadProcessId(W.HWND(h),C.byref(p));b=C.create_unicode_buffer(64);u.GetClassNameW(W.HWND(h),b,64)
        if p.value==pid and b.value==cls and u.IsWindowVisible(W.HWND(h)): r.append(h)
        return 1
    u.EnumWindows(C.WINFUNCTYPE(C.c_int,C.c_void_p,C.c_void_p)(cb),0);return r
def text(h,i): b=C.create_unicode_buffer(400);u.GetWindowTextW(W.HWND(u.GetDlgItem(W.HWND(h),i)),b,400);return b.value
def fits(h,i):                 # the text is not wider than its control
    c=W.HWND(u.GetDlgItem(W.HWND(h),i));r=W.RECT();u.GetClientRect(c,C.byref(r));dc=u.GetDC(c)
    ft=g.CreateFontW(-round(9*u.GetDpiForWindow(c)/72),0,0,0,400,0,0,0,1,0,0,0,0,'Malgun Gothic');g.SelectObject(W.HDC(dc),C.c_void_p(ft));s=text(h,i);z=W.SIZE();g.GetTextExtentPoint32W(W.HDC(dc),s,len(s),C.byref(z));u.ReleaseDC(c,W.HDC(dc));g.DeleteObject(C.c_void_p(ft));return 0<z.cx<=r.right
def shot(h,n):
    if not pics: return
    r=W.RECT();u.GetWindowRect(W.HWND(h),C.byref(r));w,q=r.right-r.left,r.bottom-r.top;dc=u.GetDC(None);m=g.CreateCompatibleDC(W.HDC(dc));b=g.CreateCompatibleBitmap(W.HDC(dc),w,q);g.SelectObject(W.HDC(m),C.c_void_p(b));u.PrintWindow(W.HWND(h),W.HDC(m),2)
    class B(C.Structure):_fields_=[('s',C.c_uint32),('w',C.c_int32),('h',C.c_int32),('p',C.c_uint16),('b',C.c_uint16),('r',C.c_uint32*6)]
    bi=B(40,w,-q,1,32);buf=C.create_string_buffer(w*q*4);g.GetDIBits(W.HDC(m),C.c_void_p(b),0,q,buf,C.byref(bi),0);Image.frombuffer('RGB',(w,q),buf,'raw','BGRX',0,1).save(os.path.join(pics,'setup_%s.png'%n));g.DeleteDC(W.HDC(m));g.DeleteObject(C.c_void_p(b));u.ReleaseDC(None,W.HDC(dc))
def dialog(pic,press=None,exe=None):   # opens the setup window: its line and its button
    p=subprocess.Popen([exe or SETUP,'/install'])
    try:
        ok(until(lambda:windows(p.pid,'#32770'),8),'the setup window opens (%s)'%pic);h=windows(p.pid,'#32770')[0];time.sleep(.3);r=(text(h,205),text(h,1));shot(h,pic)
        ok(fits(h,205) and fits(h,201),'its texts fit')
        if press: u.PostMessageW(W.HWND(h),0x111,press,0);p.wait(20)
        return r
    finally:
        if p.poll() is None: p.kill();p.wait()
def clean():
    for k in (KA,KU,KC,r'Software\Classes\InkPdfITest.Document',r'Software\Classes\Applications\inkpdfitest.exe'): tree(k)
    drop(r'Software\RegisteredApplications',NAME)
    for f in (DESK,MENU):
        if os.path.exists(f): os.remove(f)
    shutil.rmtree(DIR,ignore_errors=True)
app=None;clean()
try:
    put(KA,'Lang',0)
    info=lambda q:C.windll.version.VerQueryValueW(vb,q,C.byref(vp),C.byref(vn)) and C.wstring_at(vp.value,vn.value).rstrip('\0')
    vb=C.create_string_buffer(8000);vp=C.c_void_p();vn=W.UINT();C.windll.version.GetFileVersionInfoW(SETUP,0,8000,vb);q='\\StringFileInfo\\040904B0\\'
    ok(all(info(q+k)==VER for k in ('FileVersion','ProductVersion')) and info(q+'FileDescription')=='INK PDF' and info(q+'CompanyName')=='O-DG','the file tells its version (%s)'%info(q+'FileVersion'))
    ok(run(SETUP,'/uninstall','/quiet')==1,'nothing installed: nothing to remove')
    r=dialog('first');ok(r==('설치할 위치와 항목을 고르세요.','설치'),'first time: %s [%s]'%r)
    ok(not os.path.exists(EXE) and val(KA,'InstallPath') is None,'closed: nothing was installed')
    put(KC,'','Other.Document')
    ok(run(SETUP,'/install','/quiet')==0 and open(EXE,'rb').read()==data,'installed without a question')
    ok(val(KA,'InstallPath')==EXE and val(KU,'DisplayVersion')==VER and val(KU,'DisplayName')=='INK PDF','registered')
    ok(val(KU,'EstimatedSize')==(len(data)+1023)//1024,'with its size (%s KB)'%val(KU,'EstimatedSize'))
    ok(val(KU,'InstallDate') in [(datetime.date.today()-datetime.timedelta(i)).strftime('%Y%m%d') for i in (0,1)] and val(KU,'InstallLocation')==DIR,'the day and the folder')
    ok([val(KU,'VersionMajor'),val(KU,'VersionMinor')]==[int(x) for x in VER.split('.')[:2]],'the version as numbers')
    ok(val(KU,'UninstallString')=='"%s" /uninstall'%EXE and val(KU,'QuietUninstallString')=='"%s" /uninstall /quiet'%EXE and val(KU,'ModifyPath')=='"%s" /install'%EXE,'the commands')
    ok(os.path.exists(DESK) and os.path.exists(MENU) and val(KC,'')=='InkPdfITest.Document','shortcuts and file type')
    r=dialog('same');ok(r==('이미 설치되어 있습니다. 바꿀 항목을 고르세요.','적용'),'this version: %s [%s]'%r)
    put(KU,'DisplayVersion','1.2.10');r=dialog('older');ok(r==('설치된 버전 1.2.10 → 새 버전 '+VER,'업데이트'),'an older one: %s [%s]'%r)
    put(KU,'DisplayVersion','99.0.1');r=dialog('newer');ok(r==('설치된 버전 99.0.1 → 이전 버전 '+VER,'설치'),'a newer one: %s [%s]'%r)
    put(KA,'Lang',1);dialog('newer_en');put(KU,'DisplayVersion','1.2.10');r=dialog('older_en');ok(r==('Installed 1.2.10 → new version '+VER,'Update'),'in English: %s [%s]'%r);put(KA,'Lang',0)
    # choices are kept
    put(KA,'opt_desk',0);ok(run(SETUP,'/install','/quiet')==0 and not os.path.exists(DESK) and os.path.exists(MENU),'installed again: the choices are kept')
    # after an update from the program itself: only the version was written
    put(KA,'opt_auto',0);drop(KA,'RegVersion');put(KU,'EstimatedSize',100);drop(KU,'QuietUninstallString')
    app=subprocess.Popen([EXE],env=dict(os.environ,INKPDF_NO_HANDOFF='1'))
    ok(until(lambda:windows(app.pid,'InkPdfITestView')) and until(lambda:val(KA,'RegVersion')==VER,5),'the program starts')
    ok(val(KU,'EstimatedSize')==(len(data)+1023)//1024 and val(KU,'QuietUninstallString') is not None,'and puts right what is registered')
    ok(run(EXE,'/uninstall','/quiet')==1 and os.path.exists(EXE) and val(KA,'InstallPath')==EXE,'not removed while it is running')
    ok(run(SETUP,'/install','/quiet')==0 and open(EXE,'rb').read()==data,'but it can be installed over')
    app.kill();app.wait()
    # a place where nothing can be made: below a file
    f=os.path.join(T,'file');open(f,'w').close();put(KA,'InstallPath',f+r'\x\inkpdf.exe');ok(run(SETUP,'/install','/quiet')==1,'a folder that cannot be made: failed, without a message');put(KA,'InstallPath',EXE)
    ok(run(EXE,'/uninstall','/quiet')==0,'removed without a question')
    ok(val(KA,'InstallPath') is None and val(KU,'DisplayName') is None and not os.path.exists(DESK) and not os.path.exists(MENU),'nothing registered any more')
    ok(val(KC,'')=='Other.Document' and val(r'Software\RegisteredApplications',NAME) is None,'the file type as it was before')
    ok(until(lambda:not os.path.exists(DIR),25),'the folder is gone')
finally:
    if app and app.poll() is None: app.kill();app.wait()
    clean();time.sleep(.3);shutil.rmtree(T,ignore_errors=True)
print('FAILED: %d'%fails if fails else 'all passed');sys.exit(bool(fails))
