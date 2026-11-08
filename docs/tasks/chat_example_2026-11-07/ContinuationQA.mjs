// Uses only the existing approved emulator. No device creation or data reset.
import {execFileSync} from 'node:child_process';
import fs from 'node:fs';

const appearanceOnly = process.argv.includes('--appearance-only');
const readerOnly = process.argv.includes('--reader-only');
const defaultOutput = readerOnly
  ? './evidence/remaining/android-reader/'
  : appearanceOnly
  ? './evidence/continuation/android-appearance/'
  : './evidence/continuation/android-narrow/';
const output = new URL(process.env.CHAT_QA_OUTPUT || defaultOutput, import.meta.url);
fs.mkdirSync(output, {recursive: true});
const serial = 'emulator-5554';
const pause = () => new Promise(resolve => setTimeout(resolve, 800));
const checks = [];

function adb(...args) {
  return execFileSync('adb', ['-s', serial, ...args], {
    encoding: 'utf8',
    maxBuffer: 16_000_000,
    timeout: 30_000,
  });
}

function nodes() {
  return [...adb('exec-out', 'uiautomator', 'dump', '/dev/tty')
    .matchAll(/<node\b([^>]+)/g)].map(match => Object.fromEntries(
    [...match[1].matchAll(/([\w-]+)="([^"]*)"/g)]
      .map(attribute => [attribute[1], attribute[2]
        .replaceAll('&amp;', '&').replaceAll('&quot;', '"')
        .replace(/&#(\d+);/g, (_, value) => String.fromCodePoint(Number(value)))]),
  ));
}

function find(label, snapshot = nodes()) {
  const result = snapshot.find(node =>
    [node.text, node['content-desc'], node.class].includes(label) &&
    node.enabled === 'true');
  if (!result) throw Error(`Missing ${label}`);
  return result;
}

async function tap(label, edge = false) {
  const node = find(label);
  const [left, top, right, bottom] = node.bounds.match(/\d+/g).map(Number);
  if (edge) {
    if (right - left < 144 || bottom - top < 144) {
      throw Error(`Touch target smaller than 48 dp: ${label}`);
    }
    checks.push({label, bounds: node.bounds, testedAt: '10% width, 50% height'});
  }
  adb('shell', 'input', 'tap', String(Math.round(left + (right - left) *
    (edge ? 0.1 : 0.5))), String(Math.round((top + bottom) / 2)));
  await pause();
}

async function capture(name) {
  fs.writeFileSync(new URL(`${name}.xml`, output),
    adb('exec-out', 'uiautomator', 'dump', '/dev/tty'));
  fs.writeFileSync(new URL(`${name}.png`, output), execFileSync('adb',
    ['-s', serial, 'exec-out', 'screencap', '-p'], {
      maxBuffer: 16_000_000,
      timeout: 30_000,
    }));
  fs.writeFileSync(new URL('android-progress.json', output), JSON.stringify({
    lastCapture: name,
    completed: false,
    checks,
  }, null, 2));
}

async function themes(state) {
  for (const theme of ['light', 'dark']) {
    adb('shell', 'cmd', 'uimode', 'night', theme === 'dark' ? 'yes' : 'no');
    await pause();
    await capture(`android-${theme}-${state}`);
  }
}

async function text(value) {
  adb('shell', 'input', 'text', value.replaceAll(' ', '%s'));
  await pause();
}

function draft(expected, camera) {
  const snapshot = nodes();
  const editor = find('android.widget.EditText', snapshot);
  const matches = expected ? editor.text === expected : ['', 'Message'].includes(editor.text);
  if (!matches) throw Error(`Draft mismatch: ${editor.text}`);
  if (editor.focused !== 'true') throw Error('Editor lost native focus');
  const present = snapshot.some(node => node['content-desc'] === 'Camera');
  if (present !== camera) throw Error('Camera visibility mismatch');
  if (!adb('shell', 'dumpsys', 'input_method').includes('mInputShown=true')) {
    throw Error('Keyboard closed');
  }
}

async function keyboardKey(letter) {
  // Observed Gboard key centers on this approved 1280 × 2856 target.
  // Gboard does not expose its individual keys in the UIAutomator tree.
  const centers = {
    g: [640, 2250],
    a: [130, 2250],
    r: [448, 2076],
    d: [384, 2250],
    e: [320, 2076],
    n: [892, 2426],
  };
  adb('shell', 'input', 'tap', ...centers[letter].map(String));
  await pause();
}


function rect(label) { return find(label).bounds.match(/-?\d+/g).map(Number); }
async function development(action) {
  await tap('Call and chat options');
  await tap('Development tools');
  await tap(action);
  await tap('Navigate up');
}
for (let attempt = 0; attempt < 10; attempt++) {
  if (nodes().some(node => node.text === 'Open garden chat')) break;
  await pause();
}

await tap('Open garden chat');

if (readerOnly) {
  await development('Larger text (1.6×): false');
  for (let index = 0; index < 3; index++) {
    adb('shell', 'input', 'swipe', '600', '1000', '600', '2100', '500');
    await pause();
  }

  const candidates = nodes().filter(node => {
    const frame = node.bounds.match(/-?\d+/g).map(Number);
    return node.class === 'android.widget.TextView' && node.text.length > 25 &&
      frame[1] > 400 && frame[3] < 2100;
  });
  if (!candidates.length) throw Error('No fully visible older reader anchor');
  const anchor = candidates[0];
  const newest = nodes().find(node => node.text.startsWith('Perfect. See you'));
  if (newest) {
    const frame = newest.bounds.match(/-?\d+/g).map(Number);
    if (frame[1] >= 300 && frame[3] < 2600) {
      throw Error('Reader precondition failed: newest message is still visible');
    }
  }
  checks.push({precondition: 'newest message outside visible reader viewport'});
  await capture('android-reader-before-pagination');

  for (const action of ['Load older messages', 'Simulate incoming']) {
    await development(action);
    const after = find(anchor.text);
    if (after.bounds !== anchor.bounds) {
      throw Error(`${action}: reader moved ${anchor.bounds} -> ${after.bounds}`);
    }
    checks.push({action, anchor: anchor.text, before: anchor.bounds, after: after.bounds});
    await capture(action === 'Load older messages'
      ? 'android-reader-after-pagination' : 'android-reader-after-incoming');
  }

  await themes('older-reader');
  if (find(anchor.text).bounds !== anchor.bounds) throw Error('Theme moved reader');
  for (let index = 0; index < 5; index++) {
    adb('shell', 'input', 'swipe', '600', '2100', '600', '700', '400');
    await pause();
  }
  await development('Simulate incoming');
  const incoming = nodes().filter(node => node.text.startsWith('Local incoming'));
  if (!incoming.some(node => {
    const frame = node.bounds.match(/-?\d+/g).map(Number);
    return frame[1] > 300 && frame[3] < 2600;
  })) throw Error('End reader did not follow incoming');
  await capture('android-reader-end-following');
  fs.writeFileSync(new URL('android-checks.json', output), JSON.stringify({
    completed: true, mode: 'reader', checks,
  }, null, 2));
  process.exit(0);
}

if (appearanceOnly) {
  await themes('final-empty-hidden');
  await tap('Call and chat options');
  await tap('Voice call');
  await tap('Navigate up');
  await capture('android-final-call-return');

  fs.writeFileSync(new URL('android-checks.json', output), JSON.stringify({
    completed: true,
    mode: 'appearance',
    checks,
  }, null, 2));
  process.exit(0);
}

await tap('Call and chat options');
await tap('Voice call');
await tap('Navigate up');
await capture('android-native-call-return');
await development('Narrow body (280): false');
let plus = rect('Attachments'), voice = rect('Voice message');
if (voice[2] - plus[0] !== 840) throw Error('Narrow allocation is not 280 dp');
checks.push({actualBodyDp:(voice[2]-plus[0])/3});
await themes('actual-narrow-empty');
await tap('android.widget.EditText');
await text('Narrow draft');
draft('Narrow draft', false);
await development('Larger text (1.6×): false');
await development('RTL layout: false');
await capture('android-actual-narrow-large-rtl');
if (find('android.widget.EditText').text !== 'Narrow draft') throw Error('Lost draft');
await tap('android.widget.EditText');
adb('shell','input','keyevent','66');
await text('Second line');
adb('shell','input','keyevent','66');
await text('Third line');
await themes('actual-narrow-multiline-rtl');
const labels=['Attachments','android.widget.EditText','Stickers','Send message'];
const frames=labels.map(label=>({label,frame:rect(label)}));
for(let i=0;i<frames.length;i++) for(let j=i+1;j<frames.length;j++) {
 const a=frames[i].frame,b=frames[j].frame;
 if(Math.min(a[2],b[2])>Math.max(a[0],b[0]) && Math.min(a[3],b[3])>Math.max(a[1],b[1])) throw Error('Overlapping native frames');
}
checks.push({disjointNativeFrames:frames});
await tap('Send message');
draft('',true);
await themes('actual-narrow-restored');
await development('Narrow body (280): true');
await development('Larger text (1.6×): true');
await development('RTL layout: true');
if (adb('shell', 'dumpsys', 'input_method').includes('mInputShown=true')) {
  adb('shell', 'input', 'keyevent', '4');
  await pause();
}
fs.writeFileSync(new URL('composer-checks.json', output), JSON.stringify({completed: true, checks}, null, 2));

await development('Load older messages');
await development('Simulate incoming');
adb('shell','input','swipe','600','1000','600','2100','500');
await pause();
let candidates=nodes().filter(n=>n.class==='android.widget.TextView' && n.text.length>25 && n.bounds.match(/-?\d+/g).map(Number)[1]>400 && n.bounds.match(/-?\d+/g).map(Number)[3]<2200);
if(!candidates.length) throw Error('No older reader anchor');
let anchor=candidates[0];
await capture('android-reader-before');
await development('Simulate incoming');
let after=find(anchor.text);
if(after.bounds!==anchor.bounds) throw Error('Reader anchor changed '+anchor.bounds+' -> '+after.bounds);
checks.push({readerAnchor:anchor.text,before:anchor.bounds,after:after.bounds});
await capture('android-reader-after');
fs.writeFileSync(new URL('android-checks.json',output),JSON.stringify({completed:true,checks},null,2));
adb('shell','cmd','uimode','night','yes');
