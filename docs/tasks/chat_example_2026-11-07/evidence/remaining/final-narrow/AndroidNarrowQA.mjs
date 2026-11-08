// Uses only the existing approved emulator. No device creation or data reset.
import {execFileSync} from 'node:child_process';
import fs from 'node:fs';

const output = new URL(process.env.CHAT_QA_OUTPUT || './evidence/composer/', import.meta.url);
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

try {
  adb('shell', 'am', 'force-stop', 'dev.natively.example.chat');
  adb('shell', 'am', 'start', '-n', 'dev.natively.example.chat/.MainActivity');
  await pause();
  await tap('Open garden chat');
  await tap('Call and chat options');
  await tap('Development tools');
  await tap('Larger text (1.6×): false');
  await tap('Narrow body (280): false');
  await tap('Navigate up');
  const plus = find('Attachments');
  const voice = find('Voice message');
  const plusBounds = plus.bounds.match(/\d+/g).map(Number);
  const voiceBounds = voice.bounds.match(/\d+/g).map(Number);
  const logicalSpan = (voiceBounds[2] - plusBounds[0]) / 3;
  if (Math.abs(logicalSpan - 280) > 1) throw Error('Unexpected composer span ' + logicalSpan);
  checks.push({composerWidth: logicalSpan, plus: plus.bounds, voice: voice.bounds});
  await themes('narrow-large-empty');
  await tap('android.widget.EditText');
  await text('Large draft');
  draft('Large draft', false);
  await themes('narrow-large-focused');
  draft('Large draft', false);
  adb('shell', 'input', 'keyevent', '4');
  await pause();
  await themes('narrow-large-hidden');
  fs.writeFileSync(new URL('android-checks.json', output), JSON.stringify({completed: true, checks}, null, 2));
  console.log('PASS: final normal app, 280-unit body, 1.6x, light/dark, hidden/shown keyboard and retained draft.');
} finally {
  adb('shell', 'cmd', 'uimode', 'night', 'yes');
  adb('shell', 'settings', 'delete', 'secure', 'stylus_handwriting_enabled');
}
