import os,socket,subprocess,time,pathlib,sys,threading
adb=os.environ.get('ADB', 'adb')
serial=os.environ.get('ANDROID_SERIAL', 'emulator-5554')
tag="avatar"
# The console maps through the AVD's base panel even when the Fold's cover
# display is active. Translate current display pixels into that public input space.
avd=subprocess.check_output([adb,'-s',serial,'emu','avd','name'],text=True).splitlines()[0].strip()
avd_ini=dict(line.split('=',1) for line in pathlib.Path.home().joinpath('.android','avd',avd+'.ini').read_text().splitlines() if '=' in line)
config=dict(line.split('=',1) for line in pathlib.Path(avd_ini['path']).joinpath('config.ini').read_text().splitlines() if '=' in line)
import re
active=re.findall(r'(\d+)x(\d+)',subprocess.check_output([adb,'-s',serial,'shell','wm','size'],text=True))[-1]
active_width,active_height=map(int,active)
base_width=int(config['hw.lcd.width']);base_height=int(config['hw.lcd.height'])
print(f"Console mapping: active={active_width}x{active_height}, base={base_width}x{base_height}",flush=True)
s=socket.create_connection(('localhost',5554)); s.settimeout(3)
def read():
    b=b''
    while not (b.endswith(b'OK\r\n') or b.endswith(b'OK\n')):
        b+=s.recv(4096)
    return b
read()
s.sendall(('auth '+pathlib.Path.home().joinpath('.emulator_console_auth_token').read_text().strip()+'\n').encode());read()
def cmd(x):
    s.sendall((x+'\n').encode());r=read()
    if b'KO' in r: raise RuntimeError(r)
def contact(x,y,down):
    x=round(x*base_width/active_width);y=round(y*base_height/active_height)
    cmd(f'event mouse {x} {y} 0 {1 if down else 0}')
def gesture(kind):
    if kind.startswith('EXPLORE '):
        _,x,y=kind.split();contact(int(x),int(y),True);time.sleep(.15);contact(int(x),int(y),False)
    elif kind=='DOUBLE_TAP':
        for i in range(2):
            contact(540,808,True);time.sleep(.05);contact(540,808,False);time.sleep(.09)
    else:
        a,b=(270,810) if kind=='RIGHT' else (810,270)
        contact(a,808,True)
        for i in range(1,10):
            time.sleep(.018);contact(round(a+(b-a)*i/9),808,True)
        contact(b,808,False)
subprocess.run([adb,'-s',serial,'logcat','-c'],check=True)
log=subprocess.Popen([adb,'-s',serial,'logcat','-v','brief','-s','SEARCH_A11Y:I','*:S'],stdout=subprocess.PIPE,text=True)
run=subprocess.Popen([adb,'-s',serial,'shell','am','instrument','-w','-e','class','com.natively.android.AppBarAvatarAcceptanceTest#talkBackTraversalActivationAndSearchRestoration','com.example.nativelyavatarapp.test/androidx.test.runner.AndroidJUnitRunner'],stdout=open(f'/tmp/natively-entry-a11y-{tag}-result.log','w'),stderr=subprocess.STDOUT)
def stop():run.wait();time.sleep(1);log.terminate()
threading.Thread(target=stop,daemon=True).start()
with open(f'/tmp/natively-entry-a11y-{tag}-events.log','w') as output:
    for line in log.stdout:
        output.write(line);output.flush();print(line,end='',flush=True)
        if 'GESTURE ' in line:
            gesture(line.split('GESTURE ')[1].strip())
run.wait()
s.close()
