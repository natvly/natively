import re,sys,glob,os
d=sys.argv[1]
pat=re.compile(r'(\S+) progress=(\S+) top(?:=none|\[hidden=(\w+) tx=(\S+)dp alpha=(\S+) vis=(\w)\]) under(?:=none|\[hidden=(\w+) tx=(\S+)dp alpha=(\S+) vis=(\w)\])')
for v in ['legacy','aosp','sharedAxis','sharedAxisTuned','slideFade']:
  f=os.path.join(d,v+'-samples.log')
  if not os.path.exists(f): continue
  rows={}
  for line in open(f):
    m=pat.search(line)
    if m: rows[m.group(1)]=m.groups()
  print('###',v)
  print('label progress | top tx alpha | under tx alpha vis')
  for k in ['commit-hold2','commit-hold4','commit-hold6','commit-hold8','commit-hold10','commit-hold12']+['commit-settle#%d'%i for i in (0,2,4,8,12,20,30)]+['push#%d'%i for i in (1,3,5,8,12,16,20,27)]+['inflight#%d'%i for i in (0,2,4,6,10,20,40,49)]:
    g=rows.get(k)
    if g: print(f"{k:16} {float(g[1]):.2f} | {g[3]} {g[4]} | {g[7]} {g[8]} {g[9]}")
