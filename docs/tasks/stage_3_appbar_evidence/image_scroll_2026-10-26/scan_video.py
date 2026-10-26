import subprocess, json,sys
p=sys.argv[1]; fps=10
cmd=['/opt/homebrew/bin/ffmpeg','-v','error','-i',p,'-vf',f'fps={fps},scale=264:574','-f','rawvideo','-pix_fmt','rgb24','-']
proc=subprocess.Popen(cmd,stdout=subprocess.PIPE);n=0;bad=[];partial=[]
while True:
 data=proc.stdout.read(264*574*3)
 if len(data)!=264*574*3:break
 colors=[]; whites=[]
 for y in range(85,554):
  i=(y*264+4)*3
  r,g,b=data[i:i+3]
  colors.append((r>g*1.5 and r>b*1.3) or (b>r*1.3 and b>g*1.15))
  whites.append(min(r,g,b)>235)
 cov=sum(colors)/len(colors);w=sum(whites)/len(whites)
 if cov<.05 and w>.9:bad.append(round(n/fps,1))
 elif w>.03:partial.append((round(n/fps,1),round(float(w),3),round(float(cov),3)))
 n+=1
print(json.dumps(dict(file=p,method='10fps sampled, colored-row spine x5pt y142..923pt; white threshold235',frames=n,complete_blank_candidates=bad,partial_white_candidates=partial)))
