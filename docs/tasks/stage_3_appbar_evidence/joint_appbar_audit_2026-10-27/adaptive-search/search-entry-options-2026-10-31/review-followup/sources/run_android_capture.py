import subprocess as s
from pathlib import Path
B=Path('/tmp/natively-search-entry-review-20261031'); adb=['adb','-s','emulator-5554']
for theme,night in [('light','no'),('dark','yes')]:
 s.run(adb+['shell','cmd','uimode','night',night],check=True)
 s.run(adb+['shell','am','start','-n','com.natively.acceptance.searchacceptance/.SearchOptionsActivity','--es','mode','field'],check=True,stdout=s.DEVNULL)
 remote=f'/sdcard/search-options-{theme}-committed.mp4'
 with open(B/f'android-{theme}-committed-record.log','w') as f: rec=s.Popen(adb+['shell','screenrecord','--bit-rate','3000000',remote],stdout=f,stderr=s.STDOUT)
 with open(B/f'android-{theme}-committed.log','w') as f:
  run=s.run(adb+['shell','am','instrument','-w','-e','class','com.natively.android.SearchOptionsProbeTest','com.natively.acceptance.searchacceptance.test/androidx.test.runner.AndroidJUnitRunner'],stdout=f,stderr=s.STDOUT)
 s.run(adb+['shell','pkill','-2','screenrecord'],stdout=s.DEVNULL)
 rec.wait(timeout=20)
 s.run(adb+['pull',remote,str(B/f'android-{theme}-committed.mp4')],check=True,stdout=s.DEVNULL)
 dest=B/f'android-{theme}-committed-captures';dest.mkdir(exist_ok=True)
 s.run(adb+['pull','/sdcard/Android/data/com.natively.acceptance.searchacceptance/files/.',str(dest)],check=True,stdout=s.DEVNULL)
 print(theme,run.returncode,flush=True)
