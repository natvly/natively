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

adb('shell','am','force-stop','dev.natively.example.chat');
adb('shell','am','start','-n','dev.natively.example.chat/.MainActivity');
await pause();
await tap('Open garden chat');
await capture('android-normal-dark');
await development('Larger text (1.6×): false');
const largeDark = {name:find('Robin Oak').bounds,status:find('Online').bounds};
await capture('android-large-dark');
adb('shell','cmd','uimode','night','no');
await pause();
await capture('android-large-light');
await development('Larger text (1.6×): true');
const cleared = {name:find('Robin Oak').bounds,status:find('Online').bounds};
await capture('android-cleared-light');
adb('shell','cmd','uimode','night','yes');
fs.writeFileSync(new URL('header-checks.json',output),JSON.stringify({completed:true,largeDark,cleared},null,2));
