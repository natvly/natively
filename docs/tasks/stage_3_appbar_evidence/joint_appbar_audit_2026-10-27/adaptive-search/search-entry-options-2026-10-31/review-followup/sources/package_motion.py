from pathlib import Path
import subprocess,json
r=Path('/tmp/natively-search-entry-review-20261031')
e=Path('docs/tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/search-entry-options-2026-10-31/review-followup')
records=[]
cases=[('icon','light',1.7,2.6,'other26-motion.mov',8.4,9),('custom','light',4.4,2.6,'other26-motion.mov',21,10),('row','light',7.1,2.2,'other26-motion.mov',33,10),('field','light',9.45,1.95,'inline26-motion.mov',7,9),('icon','dark',1.4,2.5,'other26-dark-motion.mov',8,11),('custom','dark',4.1,1.8,'other26-dark-motion.mov',22,9),('row','dark',6.6,1.6,'other26-dark-motion.mov',34,8),('field','dark',8.8,1.4,'inline26-motion.mov',25,9)]
for name,theme,a_start,a_duration,i_source,i_start,i_duration in cases:
 output=e/f'visuals/motion-{name}-{theme}.mp4'
 filt=f"[0:v]trim=start={a_start}:duration={a_duration},setpts=PTS-STARTPTS,fps=20,crop=1080:2424:498:0,scale=284:640,setsar=1,tpad=stop_mode=clone:stop_duration={i_duration}[a];[1:v]trim=start={i_start}:duration={i_duration},setpts=PTS-STARTPTS,fps=20,scale=294:640,setsar=1[b];[a][b]hstack=inputs=2,fps=20[v]"
 subprocess.run(['/opt/homebrew/bin/ffmpeg','-v','error','-i',str(r/f'android-{theme}-committed.mp4'),'-i',str(r/i_source),'-filter_complex',filt,'-map','[v]','-t',str(i_duration),'-an','-c:v','libx264','-crf','28','-preset','fast','-pix_fmt','yuv420p','-movflags','+faststart','-y',str(output)],check=True)
 records.append(dict(output=str(output.relative_to(e)),left='Android API 37 / MDC 1.14',right='iOS 26.4 / UIKit',android_source_local=str(r/f'android-{theme}-committed.mp4'),android_start=a_start,android_duration=a_duration,android_crop='centered cover display: 1080x2424 at x=498,y=0 within 2076x2424 recording',ios_source_local=str(r/i_source),ios_start=i_start,ios_duration=i_duration,playback='1x; independent input timing; left holds final frame; no synchronized performance claim'))
(e/'motion-provenance.json').write_text(json.dumps(records,indent=2)+'\n')
for theme in ['light','dark']:
 for name in ['icon','custom','row','field']:
  subprocess.run(['/opt/homebrew/bin/ffmpeg','-v','error','-i',str(e/f'visuals/motion-{name}-{theme}.mp4'),'-vf','fps=1,scale=289:320,tile=6x2','-frames:v','1','-y',str(r/f'checked-motion-{name}-{theme}.jpg')],check=True)
