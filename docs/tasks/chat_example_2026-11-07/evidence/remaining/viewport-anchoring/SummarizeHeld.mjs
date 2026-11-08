import fs from 'node:fs';
const rows=fs.readFileSync('/tmp/chat-reader-clean-held-history.jsonl','utf8').trim().split('\n').flatMap(x=>{try{return [JSON.parse(x)]}catch{return []}});
const draft=rows.filter(r=>r.draft==='History reversal draft'&&r.focused);
const active=draft.filter(r=>r.tracking||r.dragging);
let groups=[];
for(const r of active){if(!groups.length||r.t-groups.at(-1).at(-1).t>0.2)groups.push([]);groups.at(-1).push(r)}
const out={rows:rows.length,draftRows:draft.length,editorIds:[...new Set(draft.map(r=>r.editor))],selections:[...new Set(draft.map(r=>r.selection))],groups:groups.map(g=>({start:g[0].t,end:g.at(-1).t,guide:[Math.min(...g.map(r=>r.observationPaint[1])),Math.max(...g.map(r=>r.observationPaint[1]))],first:g[0].observationPaint[1],last:g.at(-1).observationPaint[1],offset:[g[0].viewportOffset,g.at(-1).viewportOffset],composerGap:[Math.min(...g.map(r=>r.observationPaint[1]-r.editorPaint[1]-r.editorPaint[3])),Math.max(...g.map(r=>r.observationPaint[1]-r.editorPaint[1]-r.editorPaint[3]))],viewportGap:[Math.min(...g.map(r=>r.editorPaint[1]-r.viewportPaint[1]-r.viewportPaint[3])),Math.max(...g.map(r=>r.editorPaint[1]-r.viewportPaint[1]-r.viewportPaint[3]))]}))};
console.log(JSON.stringify(out,null,2));fs.writeFileSync('/tmp/chat-reader-clean-held-summary.json',JSON.stringify(out,null,2));
