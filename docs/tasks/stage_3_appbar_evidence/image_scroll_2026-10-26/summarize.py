import datetime, json, math, pathlib, re, statistics, sys
root=pathlib.Path(sys.argv[1]); results={}
for run in ('before4','after','after26'):
    control=(root/f'control-{run}.log').read_text()
    lines=(root/f'console-{run}.log').read_text().splitlines()
    windows={}
    for mode in ('empty','images'):
        start=float(re.search(r'IMAGE_RUN_BEGIN mode='+mode+r' date=([\d.]+)',control)[1])
        end=float(re.search(r'IMAGE_RUN_END mode='+mode+r' date=([\d.]+)',control)[1])
        selected=[]
        for line in lines:
            if not re.match(r'\d{4}-\d\d-\d\d ',line): continue
            time=datetime.datetime.strptime(line[:23],'%Y-%m-%d %H:%M:%S.%f').replace(tzinfo=datetime.timezone(datetime.timedelta(hours=1))).timestamp()
            if start <= time <= end: selected.append(line)
        held=sorted(float(re.search(r'heldMS=([\d.]+)',x)[1]) for x in selected if 'IMG_RELEASE' in x)
        requested=[float(re.search(r'requested=([-\d.]+)',x)[1]) for x in selected if 'IMG_PROGRESS' in x]
        batches=[dict((k,float(v)) for k,v in re.findall(r'(batches|batchMS|loads|loadMS)=([\d.]+)',x)) for x in selected if 'IMG_BATCH' in x]
        windows[mode]=dict(duration_s=end-start,completed_holds=len(held),hold_median_ms=statistics.median(held),hold_p95_nearest_rank_ms=held[math.ceil(.95*len(held))-1],hold_max_ms=max(held),max_requested_logical_pt=max(requested),first_batch_snapshot=batches[0],last_batch_snapshot=batches[-1])
    results[run]=windows
print(json.dumps(results,indent=2))
