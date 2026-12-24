# The whole of uitest.py in parts that run at the same time. Each part has a build, a registry key,
# a stamp folder, a temporary folder and a hidden desktop of its own: they do not meet, and the
# settings of the user are not touched. The tests that copy have a clipboard of their own.
# python tests/parallel.py [folder for the logs]
import os,re,sys,shutil,subprocess,tempfile,time,winreg
root=os.path.dirname(os.path.dirname(os.path.abspath(__file__)));N=int(os.environ.get('INKPDF_PARTS','8'))
T=tempfile.mkdtemp(prefix='inkpar');logs=sys.argv[1] if len(sys.argv)>1 else T;t0=time.time()
def edit(f,*p):
    t=open(f,encoding='utf-8').read()
    for a,b in p: assert a in t,(f,a);t=t.replace(a,b)
    open(f,'w',encoding='utf-8',newline='\n').write(t)
R=open(os.path.join(root,'tests','uitest.py'),encoding='utf-8').read();line=next(l for l in R.split('\n') if l.strip().startswith('test_pan();'))
cost={'test_tooldbl':5,'test_edit':5,'test_panes':5,'test_dock':5,'test_detach':4,'test_tools':4,'test_stamp':4,'test_tabmove':4,'test_find':3,'test_select':4,'test_merge':3,'test_rate':3,'test_rich':4,'test_capture':3}
own=re.findall(r'@alone\ndef (\w+)',R)   # they wait for each other: all in one part
P=[[0,[]] for _ in range(N)];P[0]=[99,[n+'()' for n in own]]
for t in sorted((t for t in line.strip().split(';') if t.split('(')[0] not in own),key=lambda t:-cost.get(t.split('(')[0],2)):
    p=min(P,key=lambda p:p[0]);p[0]+=cost.get(t.split('(')[0],2);p[1].append(t)
def wipe(i):
    k=r'Software\INK PDF part%d'%i
    try: winreg.DeleteKey(winreg.HKEY_CURRENT_USER,k)
    except OSError: pass
    shutil.rmtree(os.path.expandvars(r'%%APPDATA%%\INK PDF part%d'%i),ignore_errors=True)
    shutil.rmtree(os.path.expandvars(r'%%LOCALAPPDATA%%\INK PDF part%d'%i),ignore_errors=True)
    shutil.rmtree(os.path.expandvars(r'%%ProgramData%%\INK PDF part%d'%i),ignore_errors=True)
B=[]
for i in range(N):
    d=os.path.join(T,str(i));wipe(i)
    for x in ('src','tests'): shutil.copytree(os.path.join(root,x),os.path.join(d,x),ignore=shutil.ignore_patterns('__pycache__'))
    os.makedirs(os.path.join(d,'tools'))
    for x in ('gen_lang.py','lang_en.py'): shutil.copy(os.path.join(root,'tools',x),os.path.join(d,'tools'))
    shutil.copy(os.path.join(root,'build.ps1'),d);n='INK PDF part%d'%i
    edit(os.path.join(d,'src','setup.s'),(r'k_app: .asciz "Software\\INK PDF"',r'k_app: .asciz "Software\\%s"'%n))
    edit(os.path.join(d,'src','rate.s'),(r'rt_dir: .asciz "\\INK PDF"',r'rt_dir: .asciz "\\%s"'%n))
    edit(os.path.join(d,'src','stamp.s'),("'P','D','F',0","'P','D','F',' ','p','a','r','t','%d',0"%i))
    edit(os.path.join(d,'tests','uitest.py'),(r"r'Software\INK PDF'",r"r'Software\%s'"%n),(r'%APPDATA%\INK PDF',r'%%APPDATA%%\%s'%n),(r'%LOCALAPPDATA%\INK PDF',r'%%LOCALAPPDATA%%\%s'%n),('InkPdfTest','InkPdfTest%d'%i),(line,'        '+';'.join(P[i][1])))
    B.append(subprocess.Popen(['powershell','-NoProfile','-ExecutionPolicy','Bypass','-File',os.path.join(d,'build.ps1')],stdout=subprocess.DEVNULL))
assert all(b.wait()==0 for b in B),'build failed'
env=dict(os.environ,PYTHONIOENCODING='utf-8');env.pop('INKPDF_OUT',None);F=[open(os.path.join(logs,'part%d.log'%i),'w',encoding='utf-8') for i in range(N)]
Q=[subprocess.Popen([sys.executable,os.path.join(T,str(i),'tests','uitest.py')],stdout=F[i],stderr=subprocess.STDOUT,env=env) for i in range(N)]
end=[0]*N
while not all(end):
    time.sleep(.3)
    for i,q in enumerate(Q):
        if not end[i] and q.poll() is not None: end[i]=time.time()-t0
good=bad=0
for i,q in enumerate(Q):
    F[i].close();x=open(F[i].name,encoding='utf-8').read();good+=len(re.findall('^ok',x,re.M));f=re.findall('^FAIL .*|^Traceback[\\s\\S]*',x,re.M);bad+=len(f)+(q.returncode!=0 and not f)
    print('part %d: %3ds  %s'%(i,end[i],' '.join(t.split('(')[0][5:] for t in P[i][1])));[print('   ',y) for y in f];wipe(i)
shutil.rmtree(T,ignore_errors=True)
print('%d ok, %s, %ds'%(good,'FAILED: %d'%bad if bad else 'all passed',time.time()-t0));sys.exit(bool(bad))
