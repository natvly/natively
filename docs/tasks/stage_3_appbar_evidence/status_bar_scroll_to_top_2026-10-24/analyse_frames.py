import subprocess,json,sys,numpy as np
from pathlib import Path
video,start,end,out=sys.argv[1:]; start=float(start);end=float(end)
meta=json.loads(subprocess.check_output(['ffprobe','-v','error','-select_streams','v:0','-show_entries','frame=best_effort_timestamp_time','-of','json',video]))
times=[float(x['best_effort_timestamp_time']) for x in meta['frames']]
p=subprocess.Popen(['ffmpeg','-v','error','-i',video,'-vf','scale=440:956','-fps_mode','passthrough','-f','rawvideo','-pix_fmt','rgb24','-'],stdout=subprocess.PIPE)
rows=[]
for t in times:
 b=p.stdout.read(440*956*3)
 if len(b)!=440*956*3:break
 if not(start<=t<=end):continue
 a=np.frombuffer(b,np.uint8).reshape(956,440,3)
 white=(a[170:920,25:415,:].min(axis=2)>242).mean(axis=1)>.98
 run=best=0
 for v in white:
  run=run+1 if v else 0;best=max(best,run)
 rows.append((t,best,int(best>15)))
p.wait()
Path(out).write_text('pts_seconds,max_full_width_white_run_points,possible_unprepared\n'+''.join(f'{t:.6f},{r},{v}\n'for t,r,v in rows))
print(out,'frames',len(rows),'flagged',sum(x[2]for x in rows),'maxrun',max(x[1]for x in rows))
