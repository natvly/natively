import os,subprocess,xml.etree.ElementTree as E,re,time,pathlib,json
adb=os.environ.get('ADB', 'adb')
serial=os.environ.get('ANDROID_SERIAL', 'emulator-5554')
out=pathlib.Path('/tmp/natively-entry-android-flows');out.mkdir(exist_ok=True)
def run(*args):return subprocess.check_output([adb,'-s',serial,*args],stderr=subprocess.STDOUT)
def tree():
 run('shell','uiautomator','dump','/sdcard/entry-ui.xml')
 return E.fromstring(run('shell','cat','/sdcard/entry-ui.xml').decode())
def find(t,label):return [n for n in t.iter('node') if n.get('text')==label or n.get('content-desc')==label]
def wait(label,timeout=15):
 until=time.monotonic()+timeout
 while time.monotonic()<until:
  t=tree();ns=find(t,label)
  if ns:return t,ns[-1]
 raise AssertionError('Absent '+label+' '+E.tostring(t).decode())
def tapnode(n):
 b=list(map(int,re.findall(r'\d+',n.get('bounds'))));run('shell','input','tap',str((b[0]+b[2])//2),str((b[1]+b[3])//2))
def tap(label):t,n=wait(label);tapnode(n)
def shot(name):
 b=run('exec-out','screencap','-p');(out/(name+'.png')).write_bytes(b[b.index(b'\x89PNG'):])
for mode in ['adaptive automatic','adaptive appBar','icon automatic','icon appBar','field automatic','field appBar','none automatic','none appBar']:
 print('START',mode,flush=True)
 run('shell','am','force-stop','com.natively.acceptance.searchacceptance')
 run('shell','am','start','-n','com.natively.acceptance.searchacceptance/com.natively.counter.MainActivity')
 tap(mode);wait('Open search');shot(mode+'-idle')
 t=tree()
 if mode.startswith('none'):tap('Open search')
 elif mode.startswith('icon'):
  ns=find(t,'Search');assert ns;tapnode(ns[-1])
 else:
  ns=[n for n in t.iter('node') if n.get('text')=='Search documents' or n.get('resource-id','').endswith('search_bar')];assert ns;tapnode(ns[-1])
 wait('Close search')
 t=tree();ed=[n for n in t.iter('node') if n.get('class')=='android.widget.EditText' and n.get('focused')=='true'];assert len(ed)==1
 tapnode(ed[0]);run('shell','input','keycombination','113','29');run('shell','input','text','report')
 t=tree();ed=[n for n in t.iter('node') if n.get('class')=='android.widget.EditText' and n.get('focused')=='true'];assert ed[0].get('text')=='report',ed[0].attrib
 ime=run('shell','dumpsys','input_method').decode();assert 'mInputShown=true' in ime
 shot(mode+'-keyboard')
 # Same emulator/Gboard configuration: actual on-screen magnifying-glass key,
 # independently located in retained keyboard capture (1080 x 2424).
 run('shell','input','tap','995','2220')
 wait('Submitted 1 report');tap('report report result');wait('Activated 1');shot(mode+'-results')
 # Native Back may first hide IME; require search eventually hidden by native Back.
 run('shell','input','keyevent','4');t=tree()
 if find(t,'Close search'):run('shell','input','keyevent','4')
 wait('Open search');shot(mode+'-dismissed')
 tap('Open search');wait('Close search');tap('Remove page');wait('Search entries')
 print('PASS',mode,'keyboard Search, current callback once, result, native Back, reopen, removal',flush=True)
print('ALL 8 PASS',flush=True)
