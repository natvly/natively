import { execFileSync } from 'node:child_process';
import { mkdirSync, writeFileSync } from 'node:fs';
import assert from 'node:assert/strict';
const device = process.env.CENTER_TITLE_ANDROID_DEVICE ?? 'emulator-5554';
const bundle = 'dev.natively.centertitleacceptance';
const directory = process.argv[2] ?? '/tmp/center-title-android-input';
mkdirSync(directory, { recursive: true });
const adb = (...args) => execFileSync('adb', ['-s', device, ...args]);
const pause = () => new Promise(resolve => setTimeout(resolve, 1100));
function snapshot() {
  adb('shell', 'am', 'broadcast', '-n', `${bundle}/.CenterSnapshotReceiver`);
  return JSON.parse(adb('shell', 'run-as', bundle, 'cat', 'files/center-snapshot.json'));
}
const records = [];
async function capture(name) {
  await pause();
  const nodes = snapshot();
  writeFileSync(`${directory}/${name}.png`, adb('exec-out', 'screencap', '-p'));
  records.push({ name, nodes });
  writeFileSync(`${directory}/geometry.json`, JSON.stringify(records, null, 2));
  console.log(name, nodes.find(n => n.text.startsWith('Shared:'))?.text);
  return nodes;
}
async function tap(label) {
  const nodes = snapshot();
  const node = nodes.find(n => n.shown && n.clickable && (n.text === label || n.description === label));
  assert(node, `missing input ${label}`);
  assert(node.y > 100 && node.y + node.height < 2800, `offscreen input ${label}`);
  adb('shell', 'input', 'tap', String(Math.round(node.x + node.width / 2)), String(Math.round(node.y + node.height / 2)));
  await pause();
}
for (let i = 0; i < 15; i++) {
  await pause();
  if (snapshot().some(n => n.type === 'MaterialToolbar' && n.title === 'Workspace')) break;
}
const initial = await capture('plain-null');
const toolbar = initial.find(n => n.type === 'MaterialToolbar' && n.title === 'Workspace');
const title = initial.find(n => n.text === 'Workspace');
for (const label of ['true', 'false', 'cleared']) {
  await tap('Next alignment');
  const nodes = await capture(`plain-${label}`);
  assert.equal(nodes.find(n => n.type === 'MaterialToolbar' && n.title === 'Workspace').identity, toolbar.identity);
  assert.equal(nodes.find(n => n.text === 'Workspace').identity, title.identity);
}
assert.equal(records[0].nodes.find(n=>n.text==='Workspace').x, records[3].nodes.find(n=>n.text==='Workspace').x);
assert(records[1].nodes.find(n=>n.text==='Workspace').x > title.x);
await tap('Toggle composed');
const composed = await capture('composed-null');
const team = composed.find(n=>n.text==='Team');
const available = composed.find(n=>n.text==='Available');
for (const label of ['true', 'false', 'cleared']) {
  await tap('Next alignment');
  const nodes = await capture(`composed-${label}`);
  const next = nodes.find(n=>n.text==='Team');
  assert.equal(next.identity, team.identity);
  const second = nodes.find(n=>n.text==='Available');
  assert.equal(second.x-next.x, available.x-team.x);
  assert.equal(second.y-next.y, available.y-team.y);
}
assert.equal(records[4].nodes.find(n=>n.text==='Team').x, records[7].nodes.find(n=>n.text==='Team').x);
assert(records[5].nodes.find(n=>n.text==='Team').x > team.x);
await tap('Action input');
await tap('Leading input');
const callbacks = await capture('composed-current-callbacks');
assert(callbacks.find(n=>n.text==='Shared: true · calls: 15'));
await tap('Next alignment'); await tap('Next alignment');
await tap('Toggle leading'); await tap('Toggle RTL');
await capture('composed-rich-rtl-null');
for (const label of ['true','false','cleared']) { await tap('Next alignment'); await capture(`composed-rich-rtl-${label}`); }
await tap('Toggle RTL'); await tap('Toggle leading'); await tap('Toggle composed');
await tap('Toggle large');
await capture('large-expanded');
adb('shell','input','swipe','640','1800','640','650','550');
await capture('large-collapsed');
await tap('Action input');
await capture('large-collapsed-retained-update');
adb('shell','input','swipe','640','650','640','1900','600');
await capture('large-expanded-after-update');
const collapsed = records.find(r=>r.name==='large-collapsed').nodes.find(n=>n.type==='CollapsingToolbarLayout');
const updated = records.find(r=>r.name==='large-collapsed-retained-update').nodes.find(n=>n.type==='CollapsingToolbarLayout');
assert.equal(updated.identity, collapsed.identity);
assert.equal(updated.y, collapsed.y);
assert.equal(updated.expandedGravity, collapsed.expandedGravity);
assert.notEqual(updated.compactGravity, collapsed.compactGravity);
