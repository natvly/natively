from pathlib import Path
import subprocess, signal
r=Path('/tmp/natively-search-entry-review-20261031')
with (r/'other-dark-motion-record.log').open('w') as out:
 recorder=subprocess.Popen(['xcrun','simctl','io','21D1D23A-4F67-45D6-8002-4522F9BC3403','recordVideo','--codec=h264',str(r/'other26-dark-motion.mov')],stdout=out,stderr=subprocess.STDOUT)
 with (r/'other-dark-motion-test.log').open('w') as log:
  code=subprocess.run(['xcodebuild','test','-project',str(r/'ios/Control.xcodeproj'),'-scheme','Control','-destination','platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403','-derivedDataPath',str(r/'derived26'),'-resultBundlePath',str(r/'other-dark-motion.xcresult'),'PROBE_MODES=icon-dark,custom-dark,stacked-first-dark'],stdout=log,stderr=subprocess.STDOUT).returncode
 recorder.send_signal(signal.SIGINT)
 recorder.wait(timeout=20)
 print('test exit',code)
