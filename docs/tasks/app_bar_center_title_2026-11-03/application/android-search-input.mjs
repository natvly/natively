import { execFileSync } from 'node:child_process';
import { mkdirSync, writeFileSync } from 'node:fs';
import assert from 'node:assert/strict';
const bundle = 'dev.natively.centertitleacceptance';
const directory = '/tmp/center-title-android-search';
mkdirSync(directory, { recursive: true });
const device = process.env.CENTER_TITLE_ANDROID_DEVICE ?? 'emulator-5554';
const adb = (...args) => execFileSync('adb', ['-s', device, ...args]);
const pause = () => new Promise(resolve => setTimeout(resolve, 1200));
function snapshot() {
  adb('shell', 'am', 'broadcast', '-n', `${bundle}/.CenterSnapshotReceiver`);
  return JSON.parse(adb('shell', 'run-as', bundle, 'cat', 'files/center-snapshot.json'));
}
async function tap(label) {
  const node = snapshot().find(n => n.shown && n.clickable && (n.text === label || n.description === label));
  assert(node, `missing input ${label}`);
  assert(node.y > 100 && node.y + node.height < 2800, `offscreen input ${label}`);
  adb('shell','input','tap',String(Math.round(node.x + node.width / 2)),String(Math.round(node.y + node.height / 2)));
  await pause();
}
const records = [];
async function capture(name) {
  await pause();
  const nodes = snapshot();
  records.push({ name, nodes });
  writeFileSync(`${directory}/geometry.json`, JSON.stringify(records, null, 2));
  writeFileSync(`${directory}/${name}.png`, adb('exec-out','screencap','-p'));
  console.log(name, nodes.find(n=>n.text.startsWith('Shared:'))?.text);
  return nodes;
}
for (let i=0;i<15;i++) { await pause(); if(snapshot().some(n=>n.text==='Open search')) break; }
const initial = await capture('separate-null');
await tap('Open search');
adb('shell','input','text','needle');
const open = await capture('separate-search-open');
const editor = open.find(n=>n.type.includes('EditText') && n.text==='needle');
assert(editor, 'native search query');
for (let i=0;i<3;i++) {
  await tap('Next alignment in search');
  const next = await capture(`separate-search-update-${i}`);
  assert.equal(next.find(n=>n.type.includes('EditText') && n.text==='needle')?.identity, editor.identity);
}
// Native Back hides the keyboard first, then dismisses search on this target.
adb('shell','input','keyevent','4'); await pause();
adb('shell','input','keyevent','4'); await pause();
await capture('separate-native-back');
await tap('Toggle integrated');
const integrated = await capture('integrated-null');
for (const value of ['true','false','cleared']) { await tap('Next alignment'); await capture(`integrated-${value}`); }
await tap('Open search');
adb('shell','input','text','narrow');
const integratedOpen = await capture('integrated-search-open');
// Android retains the query on native close; typing appends to that query.
const integratedEditor = integratedOpen.find(n=>n.type.includes('EditText') && n.text==='needlenarrow');
assert(integratedEditor);
for (let i=0;i<3;i++) {
  await tap('Next alignment in search');
  const next = await capture(`integrated-search-update-${i}`);
  assert.equal(next.find(n=>n.type.includes('EditText') && n.text==='needlenarrow')?.identity, integratedEditor.identity);
}
