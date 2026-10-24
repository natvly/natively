import xml.etree.ElementTree as E,json,re,datetime,sys,csv
from pathlib import Path
p=Path(sys.argv[1]);toc=E.parse(p/'toc.xml');epoch=datetime.datetime.fromisoformat(toc.findtext('.//start-date')).timestamp();log=(p/'test.log').read_text();begin=float(re.search(r'RANGE_BEGIN time=([\d.]+)',log)[1]);end=float(re.search(r'RANGE_END time=([\d.]+)',log)[1]);pid=json.loads((p/'attach.json').read_text())['pid']
def read(s):
 root=E.parse(p/(s+'.xml')).getroot();ids={e.get('id'):e for e in root.iter() if e.get('id')};cols=[c.findtext('mnemonic') for c in root.findall('.//schema/col')]
 def val(e):
  while e.get('ref'):e=ids[e.get('ref')]
  return e
 rows=[]
 for row in root.findall('.//row'):
  d={k:val(v) for k,v in zip(cols,row)};start=int(d['start'].text)/1e9+epoch
  if not begin<=start<=end:continue
  if 'process'in d and not d['process'].get('fmt','').endswith(f'({pid})'):continue
  rows.append({k:(v.text or v.get('fmt')) for k,v in d.items()})
 return rows
app_swaps={r['swap-id'] for r in read('hitches-updates')}
result={'pid':pid,'capture_start':epoch,'workload_start':begin,'workload_end':end,'tables':{}}
for s in ['hitches','hitches-updates','hitches-renders','hitches-framewait','hitches-gpu','hitches-frame-lifetimes']:
 rows=read(s)
 if s not in ['hitches','hitches-updates']: rows=[r for r in rows if r.get('swap-id') in app_swaps]
 ds=sorted(int(r['duration'])/1e6 for r in rows)
 result['tables'][s]={'count':len(ds),'max_ms':max(ds,default=0),'p95_ms':ds[int((len(ds)-1)*.95)] if ds else 0,'over_8_333_ms':sum(x>8.333333 for x in ds)}
 if s=='hitches': result['hitches']=rows
for h in result['hitches']:
 h['associated_phases_ms']={s:[round(int(r['duration'])/1e6,6) for r in read(s) if r.get('swap-id')==h['swap-id']] for s in ['hitches-updates','hitches-renders','hitches-gpu']}
lines=(p/'display-probe.csv').read_text().splitlines();pan=[l for l in lines if l.startswith('PAN,')];rows=list(csv.DictReader([l for l in lines if not l.startswith('PAN,')]))
active=[r for r in rows if begin<=float(r['epoch'])<=end]
result['telemetry']={'pans':len(pan),'decelerating_pan_starts':sum('=true'in l for l in pan),'first_offset':active[0]['offset'] if active else None,'last_offset':active[-1]['offset'] if active else None,'last_inset':active[-1]['inset'] if active else None,'last_epoch':float(rows[-1]['epoch'])}
(p/'summary.json').write_text(json.dumps(result,indent=2));print(json.dumps(result,indent=2))
