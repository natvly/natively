// Independent probe input. Never accesses or resets an existing UiAutomation session.
import { execFileSync, spawn } from 'node:child_process';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { resolve } from 'node:path';

const adbPath = process.env.ADB ?? '/Users/binemmanuel/Library/Android/sdk/platform-tools/adb';
const serial = process.env.ANDROID_SERIAL ?? 'emulator-5554';
const output = resolve(import.meta.dirname, '../evidence');
const build = '/tmp/natively-compose-menu-assessment/build/outputs/apk';
const results = [];
const files = [];
const runId = new Date().toISOString().replaceAll(':', '-');
const checkpoint = `${output}/capture-results-${runId}.json`;
const digest = bytes => createHash('sha256').update(bytes).digest('hex');
const scriptSha256 = digest(readFileSync(new URL(import.meta.url)));
mkdirSync(output, { recursive: true });

const wait = ms => new Promise(resolve => setTimeout(resolve, ms));
const adb = (...args) => execFileSync(adbPath, ['-s', serial, ...args], { encoding: 'utf8' });
const packageName = flavor => `org.natively.assessment.menu.${flavor}`;
let activePackage;
let activePid;

function save(status, detail) {
  writeFileSync(checkpoint, JSON.stringify({
    runId, serial, kind: 'independent native probe; not Natively support',
    scriptSha256, status, detail, results, files,
  }, null, 2) + '\n');
}

function record(result) {
  results.push(result);
  save('running');
}

process.on('uncaughtException', error => {
  save('interrupted', error.message);
  console.error(error);
  process.exitCode = 1;
});

function guard() {
  const top = adb('shell', 'dumpsys', 'activity', 'activities');
  const resumed = top.split('\n').filter(line => /topResumedActivity|mResumedActivity/.test(line));
  if (!resumed.some(line => line.includes(activePackage))) throw new Error('Another app owns the foreground; stopping input.');
}

function logs() {
  return adb('logcat', '-d', '--pid', activePid, '-s', 'MenuProbe:I', 'MenuBounds:I');
}

function key(name) {
  guard();
  adb('shell', 'input', 'keyevent', name);
}

function tapTrigger(label) {
  guard();
  const expression = new RegExp(`${label}:Rect\\((\\d+), (\\d+) - (\\d+), (\\d+)\\)`);
  const match = logs().match(expression);
  if (!match) throw new Error(`Native View-tree bounds missing for ${label}`);
  const [, left, top, right, bottom] = match.map(Number);
  adb('shell', 'input', 'tap', String(Math.round((left + right) / 2)), String(Math.round((top + bottom) / 2)));
}

async function launch(flavor, extras = []) {
  const current = adb('shell', 'dumpsys', 'activity', 'activities');
  const resumed = current.split('\n').filter(line => /topResumedActivity|mResumedActivity/.test(line));
  if (resumed.some(line => !/org\.natively\.assessment\.menu\.|com\.google\.android\.apps\.nexuslauncher|com\.android\.launcher/.test(line))) {
    throw new Error('A foreign app owns the foreground; do not launch a probe over it.');
  }
  activePackage = packageName(flavor);
  adb('shell', 'am', 'force-stop', activePackage);
  const shellExtras = extras.map(value => /\s/.test(value) ? `'${value.replaceAll("'", "'\\''")}'` : value);
  adb('shell', 'am', 'start', '-W', '-n', `${activePackage}/org.natively.assessment.menu.ProbeActivity`, ...shellExtras);
  activePid = adb('shell', 'pidof', '-s', activePackage).trim();
  await wait(600);
  guard();
}

function screenshot(name) {
  guard();
  const bytes = execFileSync(adbPath, ['-s', serial, 'exec-out', 'screencap', '-p']);
  writeFileSync(`${output}/${name}.png`, bytes);
  files.push({ name: `${name}.png`, capturedAt: new Date().toISOString(), sha256: digest(bytes) });
  save('running');
}

async function selectSecond() {
  key('KEYCODE_DPAD_DOWN');
  key('KEYCODE_DPAD_DOWN');
  key('KEYCODE_ENTER');
  await wait(450);
}

for (const flavor of ['baseline', 'expressive']) {
  adb('install', '-r', `${build}/${flavor}/debug/app-${flavor}-debug.apk`);

  for (const [theme, extras] of [
    ['light', []],
    ['dark', ['--ez', 'dark', 'true']],
    ['rtl-large', ['--ez', 'rtl', 'true', '--ef', 'font', '2.0']],
  ]) {
    await launch(flavor, extras);
    tapTrigger('Options menu');
    await wait(800);
    screenshot(`${flavor}-${theme}`);
    key('KEYCODE_BACK');
    await wait(400);
    tapTrigger('Account menu');
    await wait(600);
    screenshot(`${flavor}-${theme}-avatar`);
    key('KEYCODE_ESCAPE');
    await wait(400);
    record({ flavor, theme, input: 'View-tree-derived icon tap → Back → avatar tap → Escape', logs: logs() });
  }

  await launch(flavor);
  tapTrigger('Options menu');
  await wait(500);
  await selectSecond();
  tapTrigger('Options menu');
  await wait(600);
  screenshot(`${flavor}-unchecked`);
  key('KEYCODE_BACK');
  await wait(350);
  tapTrigger('Options menu');
  await wait(500);
  // The other button's own View-tree bounds are outside this popup.
  tapTrigger('Account menu');
  await wait(600);
  screenshot(`${flavor}-outside-dismissed`);
  record({ flavor, input: 'D-pad second-row selection → reopen unchecked → outside tap', logs: logs() });

  for (const mutation of ['Replace callback', 'Remove item', 'Disable item', 'Remove owner']) {
    await launch(flavor, ['--es', 'mutation', mutation]);
    tapTrigger('Options menu');
    await wait(2200);
    if (mutation !== 'Remove owner') await selectSecond();
    screenshot(`${flavor}-${mutation.toLowerCase().replaceAll(' ', '-')}`);
    const trace = logs();
    const expected = mutation === 'Replace callback' ? 'selected id=2 generation=2' : 'rejected id=2';
    if (mutation !== 'Remove owner' && !trace.includes(expected)) throw new Error(`${flavor}: ${mutation}: missing ${expected}\n${trace}`);
    record({ flavor, mutation, expectation: mutation === 'Remove owner' ? 'visually inspect no popup' : expected, logs: trace });
  }

  await launch(flavor, ['--ez', 'tint', 'true', '--es', 'mutation', 'Clear tint']);
  tapTrigger('Options menu');
  await wait(2200);
  screenshot(`${flavor}-tint-snapshot`);
  key('KEYCODE_BACK');
  await wait(400);
  tapTrigger('Options menu');
  await wait(700);
  screenshot(`${flavor}-tint-cleared`);
  key('KEYCODE_BACK');

  await launch(flavor);
  const remote = `/sdcard/natively-menu-assessment-${flavor}.mp4`;
  const recording = spawn(adbPath, ['-s', serial, 'shell', 'screenrecord', '--time-limit', '8', remote]);
  await wait(600);
  tapTrigger('Options menu');
  await wait(1700);
  key('KEYCODE_BACK');
  await wait(1200);
  tapTrigger('Account menu');
  await wait(1700);
  key('KEYCODE_BACK');
  await new Promise((resolve, reject) => recording.on('exit', code => code === 0 ? resolve() : reject(new Error(`screenrecord ${code}`))));
  adb('pull', remote, `${output}/${flavor}-motion.mp4`);
  adb('shell', 'rm', remote);
  files.push({ name: `${flavor}-motion.mp4`, capturedAt: new Date().toISOString(), sha256: digest(readFileSync(`${output}/${flavor}-motion.mp4`)) });
  save('running');
}

save('complete');
console.log(`Recorded ${results.length} native probe cases.`);
