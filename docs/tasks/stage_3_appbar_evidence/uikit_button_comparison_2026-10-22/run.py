import subprocess,time,pathlib,signal
root=pathlib.Path('/tmp/natively-button-comparison')
sim='394B2939-328F-412D-9199-74C45E9164E6'
common=['-destination',f'platform=iOS Simulator,id={sim}','-parallel-testing-enabled','NO']
log=(root/'observer4.log').open('w')
p=subprocess.Popen(['xcodebuild','test-without-building','-workspace','examples/counter/ios/Runner.xcworkspace','-scheme','Runner',*common,'-only-testing:RunnerTests/RunnerTests/testButtonControlledComparison','-resultBundlePath',str(root/'observer4.xcresult')],stdout=log,stderr=subprocess.STDOUT)
for i in range(120):
 if 'BUTTON_COMPARISON_READY' in (root/'observer4.log').read_text():break
 if p.poll() is not None:raise SystemExit('observer exited')
 time.sleep(1)
else:raise SystemExit('observer not ready')
v=subprocess.Popen(['xcrun','simctl','io',sim,'recordVideo','--codec=h264',str(root/'comparison4.mp4')],stdout=(root/'video.log').open('w'),stderr=subprocess.STDOUT)
with (root/'driver4.log').open('w') as f:
 d=subprocess.run(['xcodebuild','test-without-building','-project','tool/ios_navigation_control/Control.xcodeproj','-scheme','Control','NATIVELY_ACCEPTANCE_BUNDLE_ID=com.natively.example.counter',*common,'-only-testing:ControlTests/ControlTests/testButtonControlledComparison','-resultBundlePath',str(root/'driver4.xcresult')],stdout=f,stderr=subprocess.STDOUT)
v.send_signal(signal.SIGINT);v.wait()
print('driver',d.returncode,'observer',p.wait(),flush=True)
