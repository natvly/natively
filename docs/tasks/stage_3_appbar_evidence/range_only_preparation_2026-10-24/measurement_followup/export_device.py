from pathlib import Path
import subprocess,sys
p=Path(sys.argv[1])
for s in ['hitches','hitches-updates','hitches-renders','hitches-framewait','hitches-gpu','hitches-frame-lifetimes']:
 out=p/(s+'.xml')
 if not out.exists():
  subprocess.run(['xcrun','xctrace','export','--input',str(p/'hitches.trace'),'--xpath',f'/trace-toc/run[@number="1"]/data/table[@schema="{s}"]','--output',str(out)],check=True)
