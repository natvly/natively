import subprocess,numpy as np
from pathlib import Path
for file in ['comparison4.mp4']:
 for name,center in [('swift',(388,1860)),('uikit',(501,2166)),('native',(460,636))]:
  x,y=center
  data=subprocess.check_output(['/opt/homebrew/bin/ffmpeg','-v','error','-i',str(Path('/tmp/natively-button-comparison')/file),'-vf',f'crop=180:180:{x-90}:{y-90},fps=60,scale=60:60,format=gray','-f','rawvideo','-'])
  a=np.frombuffer(data,np.uint8).reshape(-1,60,60).mean(axis=(1,2)); baseline=np.median(a);active=a>baseline+8
  spans=[];start=None
  for i,on in enumerate(active):
   if on and start is None:start=i
   if not on and start is not None:
    if i-start>2:spans.append((round(start/60,2),round((i-start)/60,2),round(float(max(a[start:i])-baseline),1)))
    start=None
  print(file,name,round(baseline,1),spans)
