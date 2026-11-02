from pathlib import Path
import json, shutil, re, subprocess
from PIL import Image, ImageOps, ImageDraw, ImageFont
r=Path('/tmp/natively-search-entry-review-20261031')
e=Path('docs/tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/search-entry-options-2026-10-31/review-followup')
for name in ['sources/ios','sources/android','visuals','excerpts']: (e/name).mkdir(parents=True,exist_ok=True)
for name in ['AppDelegate.swift','ControlTests.swift']: shutil.copy2(r/'ios'/name,e/'sources/ios'/name)
shutil.copytree(r/'ios/Control.xcodeproj', e/'sources/ios/Control.xcodeproj',dirs_exist_ok=True)
a=Path('/tmp/natively-search-final/search_acceptance/android/app/src')
shutil.copy2(a/'main/kotlin/com/natively/acceptance/searchacceptance/SearchOptionsActivity.kt',e/'sources/android/SearchOptionsActivity.kt')
shutil.copy2(a/'androidTest/kotlin/com/natively/android/SearchOptionsProbeTest.kt',e/'sources/android/SearchOptionsProbeTest.kt')
for name in ['run_android_capture.py','record_inline.py','record_other.py']: shutil.copy2(r/name,e/'sources'/name)
def attachments(runtime):
 d=r/f'matched{runtime}-captures'
 entries=json.loads((d/'manifest.json').read_text())[0]['attachments']
 return {x['suggestedHumanReadableName'].split('_0_')[0]: d/x['exportedFileName'] for x in entries}
m26=attachments(26);m27=attachments(27)
font=ImageFont.truetype('/System/Library/Fonts/Supplemental/Arial.ttf',17)
small=ImageFont.truetype('/System/Library/Fonts/Supplemental/Arial.ttf',14)
for theme in ['light','dark']:
 for am,im,label in [('icon','icon','Actions icon; Documents / Personal workspace'),('custom','custom','Custom leading trigger; Documents / Personal workspace'),('row','stacked-first','Search-first persistent row; no heading'),('field','titlefield-entry','Search-first primary toolbar field; no heading')]:
  canvas=Image.new('RGB',(1040,1250),'#eeeeee');draw=ImageDraw.Draw(canvas)
  draw.text((12,9),f'{label} — {theme}',font=font,fill='black')
  for row,platform in enumerate(['Android 37 / MDC 1.14','iOS 26.4 / UIKit']):
   y=40+row*590
   draw.text((12,y),platform,font=font,fill='black')
   for col,(state,iosstate) in enumerate([('idle','idle'),('results','editing'),('dismissed','dismissed')]):
    draw.text((12+col*344,y+26),'editing + populated / IME' if state=='results' else state,font=small,fill='black')
    if row==0: path=r/f'android-{theme}-committed-captures/options-{am}-{state}.png'
    else: path=m26[f'{im}{"-dark" if theme=="dark" else ""}-{iosstate}']
    img=Image.open(path).convert('RGB');img.thumbnail((330,540))
    canvas.paste(img,(12+col*344,y+48))
  draw.text((12,1225),'Independent native references; platform layouts differ. Not a Natively implementation.',font=small,fill='black')
  canvas.save(e/f'visuals/{am}-{theme}.jpg',quality=86)
# Preserve the new iOS 27 inline comparison without pretending it contains an onscreen keyboard.
canvas=Image.new('RGB',(1040,650),'#eeeeee');draw=ImageDraw.Draw(canvas)
draw.text((12,8),'iOS 27 inline-entry candidate: keyboard remains outside captured screen',font=font,fill='black')
for col,state in enumerate(['idle','editing','results','dismissed']):
 draw.text((12+col*258,36),state,font=small,fill='black')
 img=Image.open(m27[f'titlefield-entry-{state}']).convert('RGB');img.thumbnail((250,570));canvas.paste(img,(12+col*258,60))
canvas.save(e/'visuals/inline-ios27-keyboard-gap.jpg',quality=86)
for runtime,mapping in [(26,m26),(27,m27)]:
 for name,path in mapping.items():
  if name.endswith('hierarchy') and name.startswith('titlefield-entry'): shutil.copy2(path,e/f'excerpts/ios{runtime}-{name}.txt')
for name in ['matched26','matched27','diagnostic26','entry26','inline-motion-test']:
 lines=(r/f'{name}.log').read_text().splitlines()
 selected=[x for x in lines if any(p in x for p in ['REVIEW ', 'Test Case ', 'Executed 1 test', '** TEST ', 'error:', 'Assertion Failure', 'XCTAssert', 'keyboard absent'])]
 (e/f'excerpts/{name}.txt').write_text('\n'.join(selected)+'\n')
for name in ['titlefield26-explicit','titlefield27-explicit']:
 lines=(r/f'{name}.log').read_text().splitlines()
 (e/f'excerpts/{name}.txt').write_text('\n'.join(x for x in lines if any(p in x for p in ['Test Case ', '** TEST ', 'error:', 'keyboard absent', 'XCTAssert']))+'\n')
for theme in ['light','dark']: shutil.copy2(r/f'android-{theme}-committed.log',e/f'excerpts/android-{theme}-result.txt')
metrics=[x for x in (r/'android-metrics.log').read_text().splitlines() if 'SEARCH_OPTIONS' in x]
(e/'excerpts/android-metrics.txt').write_text('\n'.join(metrics[-32:])+'\n')
for runtime,device in [(26,'21D1D23A-4F67-45D6-8002-4522F9BC3403'),(27,'394B2939-328F-412D-9199-74C45E9164E6')]:
 container=subprocess.check_output(['xcrun','simctl','get_app_container',device,'com.natively.uikitcontrol','data'],text=True).strip()
 source=Path(container)/'Documents/review.log'
 if source.exists():
  lines=source.read_text().splitlines()
  (e/f'excerpts/ios{runtime}-native-callbacks.txt').write_text('\n'.join(lines[-160:])+'\n')
print(e)
