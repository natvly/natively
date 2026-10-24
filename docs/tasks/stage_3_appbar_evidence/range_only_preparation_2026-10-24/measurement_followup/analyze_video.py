import subprocess,json,pathlib,csv,re,sys
import numpy as np
p=pathlib.Path(sys.argv[1]);meta=json.loads((p/'run.json').read_text());log=(p/'test.log').read_text();begin=float(re.search(r'RANGE_BEGIN time=(\d+\.\d+)',log)[1]);end=float(re.search(r'RANGE_END time=(\d+\.\d+)',log)[1]);epoch=meta['video_command_epoch']
s=(p/'display-probe.csv').read_text().splitlines();r=list(csv.DictReader(x for x in s if not x.startswith('PAN')))
t=np.array([float(x['epoch']) for x in r]);offset=np.array([float(x['offset']) for x in r]);height=float(r[0]['height'])
frames=json.loads(subprocess.check_output(['ffprobe','-v','error','-select_streams','v:0','-show_frames','-show_entries','frame=best_effort_timestamp_time','-of','json',str(p/'screen.mp4')]))['frames'];pts=np.array([float(x['best_effort_timestamp_time']) for x in frames]);
w=220;h=round(height*w/float(r[0]['width']));scale=h/height
q=subprocess.Popen(['ffmpeg','-v','error','-i',str(p/'screen.mp4'),'-vf',f'scale={w}:{h}','-fps_mode','passthrough','-f','rawvideo','-pix_fmt','rgb24','-'],stdout=subprocess.PIPE)
rows=[];last=None
for n,stamp in enumerate(pts):
 raw=q.stdout.read(w*h*3)
 if len(raw)!=w*h*3:break
 a=np.frombuffer(raw,np.uint8).reshape(h,w,3);time=epoch+stamp
 if time<begin or time>min(end,t[-1]):continue
 off=float(np.interp(time,t,offset));nextoff=float(np.interp(time+1/60,t,offset));moving=abs(nextoff-off)>0.5
 top=max(round(62*scale),round(-off*scale));bottom=h-round(20*scale)
 white=(a[top:bottom,12:w-12].min(axis=2)>243).mean(axis=1)>.95
 padded=np.r_[False,white,False];starts=np.where(np.diff(padded.astype(int))==1)[0];ends=np.where(np.diff(padded.astype(int))==-1)[0]
 runs=[(int(x+top),int(y+top)) for x,y in zip(starts,ends) if y-x>=round(16*scale)]
 roi=a[top:bottom,12:w-12];same=False
 if last is not None and last.shape==roi.shape:same=float(np.abs(roi.astype(float)-last).mean())<.05
 last=roi.copy()
 rows.append({'frame':n,'pts':stamp,'offset':off,'moving':moving,'blank':bool(runs),'behind_bar_blank':any(x<round(116*scale) for x,y in runs),'runs':runs,'same_as_previous':same,'hold_ms':float((pts[n+1]-stamp)*1000) if n+1<len(pts) else 0})
q.wait();out={'frames_analyzed':len(rows),'blank_candidate_frames':sum(x['blank'] for x in rows),'behind_bar_blank_candidate_frames':sum(x['behind_bar_blank'] for x in rows),'unchanged_encoded_frames_while_offset_moving':sum(x['moving'] and x['same_as_previous'] for x in rows),'moving_holds_over_33ms':sum(x['moving'] and x['hold_ms']>33.34 for x in rows),'max_moving_hold_ms':max((x['hold_ms'] for x in rows if x['moving']),default=0),'pan_lines':[x for x in s if x.startswith('PAN')],'offset_start':offset[0],'offset_end':offset[-1],'decelerating_samples':sum(x['decelerating']=='true' for x in r),'rows':rows};(p/'analysis.json').write_text(json.dumps(out,indent=2));print({k:v for k,v in out.items() if k not in ['rows','pan_lines']})
