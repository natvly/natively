import subprocess,time,signal,pathlib,json,sys,shutil
r=pathlib.Path('/Users/binemmanuel/Projects/natively (antigravity)'); d=pathlib.Path('/tmp/adr43-final-measurements')
udid=sys.argv[1]; version=sys.argv[2]
for kind in ['Table','Counter']:
 for workload in ['Fast','Overlap','Top']:
  name=f'{version}-{kind.lower()}-{workload.lower()}'; out=d/name;out.mkdir(exist_ok=True)
  bundle='com.natively.uikitcontrol' if kind=='Table' else 'com.natively.example.counter'
  with (out/'test.log').open('w') as log:
   cmd=['xcodebuild','test-without-building','-project','tool/ios_navigation_control/Control.xcodeproj','-scheme','Control','-configuration','Debug','-destination',f'platform=iOS Simulator,id={udid}','-derivedDataPath',str(d/'control-sim'),'-parallel-testing-enabled','NO',f'-only-testing:ControlTests/RangeTouchTests/testRange{kind}{workload}','-resultBundlePath',str(out/'test.xcresult')]
   p=subprocess.Popen(cmd,cwd=r,stdout=log,stderr=subprocess.STDOUT); video=None; start=None
   while p.poll() is None:
    content=(out/'test.log').read_text(errors='replace')
    if 'RANGE_READY' in content and video is None:
     vl=(out/'video.log').open('w');start=time.time()
     video=subprocess.Popen(['xcrun','simctl','io',udid,'recordVideo','--codec=h264',str(out/'screen.mp4')],stdout=vl,stderr=vl)
    time.sleep(.2)
   if video:
    video.send_signal(signal.SIGINT);video.wait(timeout=30)
   time.sleep(5)
   data=subprocess.check_output(['xcrun','simctl','get_app_container',udid,bundle,'data'],text=True).strip()
   for file in ['display-probe.csv','range-probe.txt','table-top.txt']:
    src=pathlib.Path(data)/'Documents'/file
    if src.exists(): shutil.copyfile(src,out/file)
   (out/'run.json').write_text(json.dumps({'udid':udid,'video_command_epoch':start,'test_exit':p.returncode},indent=2))
   print(name,p.returncode,flush=True)
   if p.returncode: sys.exit(p.returncode)
