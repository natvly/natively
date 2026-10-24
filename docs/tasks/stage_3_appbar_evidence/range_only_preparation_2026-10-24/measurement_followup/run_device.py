import subprocess,time,pathlib,json,sys
r=pathlib.Path('/Users/binemmanuel/Projects/natively (antigravity)');d=pathlib.Path('/tmp/adr43-final-measurements');udid='00008120-000C4CA61168C01E'
label=sys.argv[1]
for workload in (sys.argv[2:] or ['Fast','Overlap','Top']):
 out=d/f'{label}-device-{workload.lower()}';out.mkdir()
 with (out/'test.log').open('w') as log:
  cmd=['xcodebuild','test-without-building','-project','tool/ios_navigation_control/Control.xcodeproj','-scheme','Control','-configuration','Release','-destination',f'id={udid}','-derivedDataPath',str(d/'control-release'),'-parallel-testing-enabled','NO',f'-only-testing:ControlTests/RangeTouchTests/testRangeCounter{workload}','-resultBundlePath',str(out/'test.xcresult')]
  p=subprocess.Popen(cmd,cwd=r,stdout=log,stderr=subprocess.STDOUT); trace=None
  while p.poll() is None:
   if trace is None and 'RANGE_READY' in (out/'test.log').read_text(errors='replace'):
    subprocess.run(['xcrun','devicectl','device','info','apps','--device',udid,'--json-output',str(out/'apps.json')],stdout=subprocess.DEVNULL,check=True)
    apps=json.loads((out/'apps.json').read_text())['result']['apps'];url=next(a['url'] for a in apps if a['bundleIdentifier']=='com.natively.example.counter')
    subprocess.run(['xcrun','devicectl','device','info','processes','--device',udid,'--json-output',str(out/'processes.json')],stdout=subprocess.DEVNULL,check=True)
    processes=json.loads((out/'processes.json').read_text())['result']['runningProcesses'];pid=next(a['processIdentifier'] for a in processes if a.get('executable','').startswith(url))
    tl=(out/'trace.log').open('w')
    trace=subprocess.Popen(['xcrun','xctrace','record','--template','Animation Hitches','--device',udid,'--attach',('Counter' if label.startswith('production') else str(pid)),'--time-limit','38s','--output',str(out/'hitches.trace'),'--no-prompt'],stdout=tl,stderr=tl)
    (out/'attach.json').write_text(json.dumps({'pid':pid,'epoch':time.time()},indent=2))
   time.sleep(.2)
  if trace: trace.wait(timeout=90)
  print(label,workload,'test',p.returncode,'trace',None if trace is None else trace.returncode,flush=True)
  if p.returncode or trace is None or trace.returncode: sys.exit(1)
  for file in (['display-probe.csv'] if label.startswith('production') else ['display-probe.csv','range-probe.txt']):
   subprocess.run(['xcrun','devicectl','device','copy','from','--device',udid,'--domain-type','appDataContainer','--domain-identifier','com.natively.example.counter','--source','Documents/'+file,'--destination',str(out/file)],stdout=subprocess.DEVNULL)
  subprocess.run(['xcrun','xctrace','export','--input',str(out/'hitches.trace'),'--toc','--output',str(out/'toc.xml')],check=True)
