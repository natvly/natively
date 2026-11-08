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

adb('shell', 'settings', 'put', 'secure', 'stylus_handwriting_enabled', '0');
try {
  await themes('empty-hidden');
  await tap('android.widget.EditText');
  await themes('empty-focused');
  const emptyBounds = find('android.widget.EditText').bounds.match(/\d+/g).map(Number);
  await text('a');
  draft('a', false);
  const typingBounds = find('android.widget.EditText').bounds.match(/\d+/g).map(Number);
  if (typingBounds[2] - emptyBounds[2] !== 144) throw Error('Camera space not reclaimed');
  await capture('android-final-first-character');
  await text('bc');
  draft('abc', false);
  for (let index = 0; index < 3; index++) adb('shell', 'input', 'keyevent', '67');
  await pause();
  draft('', true);
  await capture('android-final-deleted-empty');

  for (const letter of ['g', 'a', 'r']) await keyboardKey(letter);
  draft('gar', false);
  await themes('native-keyboard-prefix');
  for (const letter of ['d', 'e', 'n']) await keyboardKey(letter);
  await capture('android-final-native-keyboard-word');
  await tap('Send message');
  draft('', true);
  await text('Immediate continuation');
  draft('Immediate continuation', false);
  await capture('android-final-immediate-continuation');
  await tap('Send message');
  for (let index = 0; index < 3; index++) {
    const message = `Quick message ${index}`;
    await text(message);
    await tap('Send message');
    draft('', true);
    const published = nodes().filter(node =>
      node.text === message || node.text.startsWith(`${message}\u2066`));
    if (published.length !== 1) {
      throw Error(`Message not published once: ${message}`);
    }
  }
  checks.push({rapidMessages: 3, keyboardAndFocusRetained: true, reclaimedCameraDp: 48});
  await capture('android-final-rapid-sent');
  await text('Keep selected text');
  await themes('populated-focused');
  adb('shell', 'input', 'keycombination', '113', '29');
  await themes('selection');
  await text('Replacement');
  if (find('android.widget.EditText').text !== 'Replacement') {
    throw Error('Native selection did not survive theme changes');
  }
  checks.push({selectionRetained: true, replacedText: 'Replacement'});
  for (const line of ['Second line', 'Third line']) {
    adb('shell', 'input', 'keyevent', '66');
    await text(line);
  }
  await themes('multiline-focused');
  adb('shell', 'input', 'keyevent', '4');
  await pause();
  await themes('multiline-hidden');
  await tap('Send message', true);
  find('Voice message');
  checks.push({sendClearedDraft: ['', 'Message'].includes(find('android.widget.EditText').text)});

  for (const label of ['Attachments', 'Stickers', 'Camera', 'Voice message']) {
    await tap(label, true);
    if (!nodes().some(node => node.text.includes('are unavailable in this example'))) {
      throw Error(`Edge tap failed: ${label}`);
    }
    await tap('Navigate up');
  }

  await tap('Call and chat options');
  await tap('Development tools');
  await tap('Larger text (1.6×): false');
  await tap('Narrow body (280): false');
  await tap('Navigate up');
  await themes('narrow-large-empty');
  await tap('android.widget.EditText');
  await text('Large draft');
  await themes('narrow-large-focused');
  adb('shell', 'input', 'keyevent', '4');
  await pause();
  await themes('narrow-large-hidden');
  fs.writeFileSync(new URL('android-checks.json', output), JSON.stringify(checks, null, 2));
} finally {
  adb('shell', 'cmd', 'uimode', 'night', 'yes');
  adb('shell', 'settings', 'delete', 'secure', 'stylus_handwriting_enabled');
}
