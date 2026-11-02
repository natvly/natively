import subprocess,xml.etree.ElementTree as ET,re,json,time
from pathlib import Path
D=Path('/tmp/natively-search-followup-20261031'); adb='/Users/binemmanuel/Library/Android/sdk/platform-tools/adb';base=[adb,'-s','emulator-5554']
def run(*args):return subprocess.check_output(base+list(args),text=True)
def tree(tag):
 s=run('exec-out','uiautomator','dump','/dev/tty');(D/f'android-{tag}.xml').write_text(s);return ET.fromstring(s[s.index('<?xml'):s.rfind('</hierarchy>')+12])
def target(label,tag):
 root=tree(tag)
 for n in root.iter('node'):
  if n.get('text')==label or n.get('content-desc')==label:
   a,b,c,d=map(int,re.findall(r'\d+',n.get('bounds')));return ((a+c)//2,(b+d)//2)
 raise RuntimeError(f'missing {label}')
def tap(label,tag):run('shell','input','tap',*map(str,target(label,tag)))
def ime():return 'mInputShown=true' in run('shell','dumpsys','input_method')
def capture(tag):
 data=subprocess.check_output(base+['exec-out','screencap','-p']); (D/f'android-{tag}.png').write_bytes(data[data.index(b'\x89PNG'):])
results=[]
for mode in ['manual','onDrag','interactive']:
 tap('Policy '+mode,mode+'-idle');tap('Open programmatically',mode+'-open')
 root=tree(mode+'-results');edit=next(n for n in root.iter('node') if n.get('class')=='android.widget.EditText')
 a,b,c,d=map(int,re.findall(r'\d+',edit.get('bounds')));run('shell','input','tap',str((a+c)//2),str((b+d)//2));run('shell','input','text','report')
 assert ime(),mode+' keyboard not shown';capture(mode+'-before')
 # Root tree establishes the result bounds; gesture begins inside visible Result 1.
 p=target('Result 1',mode+'-keyboard');run('shell','input','swipe',str(p[0]),str(p[1]),str(p[0]),str(p[1]+220),'650')
 after=ime();capture(mode+'-after');assert after==(mode=='manual'),(mode,after)
 root=tree(mode+'-after');assert any(n.get('text')=='report' for n in root.iter('node'))
 results.append({'policy':mode,'inputShownBefore':True,'inputShownAfter':after,'dragStart':p,'query':'report'})
 if after:run('shell','input','keyevent','4')
 # native search back affordance, not the results close button which can be scrolled offscreen.
 root=tree(mode+'-back');back=next(n for n in root.iter('node') if n.get('content-desc')=='Back')
 a,b,c,d=map(int,re.findall(r'\d+',back.get('bounds')));run('shell','input','tap',str((a+c)//2),str((b+d)//2))
 # ordinary page editor and native drag use same current policy.
 tap('Ordinary editor',mode+'-ordinary');run('shell','input','text','ordinary');assert ime()
 root=tree(mode+'-ordinary-keyboard'); edit=next(n for n in root.iter('node') if n.get('class')=='android.widget.EditText'); bounds=list(map(int,re.findall(r'\d+',edit.get('bounds')))); p=(200,bounds[3]+40);run('shell','input','swipe',str(p[0]),str(p[1]),str(p[0]),str(p[1]-150),'650')
 after=ime();capture(mode+'-ordinary-after');assert after==(mode=='manual'),('ordinary',mode,after)
 results[-1]['ordinaryInputShownAfter']=after; print(json.dumps(results[-1]),flush=True)
 if after:run('shell','input','keyevent','4')
 run('shell','am','force-stop','com.natively.acceptance.searchacceptance');run('shell','am','start','-n','com.natively.acceptance.searchacceptance/com.natively.counter.MainActivity')
(D/'android-policy-results.json').write_text(json.dumps(results,indent=2));print(json.dumps(results,indent=2))
