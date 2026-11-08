// Operates only the existing approved emulator; never creates or wipes a device.
import {execFileSync} from 'node:child_process';
import fs from 'node:fs';

const serial = 'emulator-5554';
const [action, argument] = process.argv.slice(2);

function adb(...args) {
  return execFileSync('adb', ['-s', serial, ...args], {
    encoding: 'utf8',
    maxBuffer: 16_000_000,
  });
}

function decode(value) {
  return value
    .replace(/&#(\d+);/g, (_, n) => String.fromCodePoint(Number(n)))
    .replaceAll('&amp;', '&')
    .replaceAll('&quot;', '"');
}

function nodes() {
  const xml = adb('exec-out', 'uiautomator', 'dump', '/dev/tty');
  return [...xml.matchAll(/<node\b([^>]+)/g)].map(match =>
    Object.fromEntries(
      [...match[1].matchAll(/([\w-]+)="([^"]*)"/g)].map(attribute =>
        [attribute[1], decode(attribute[2])],
      ),
    ),
  );
}

function find(label) {
  return nodes().find(node => {
    if (![node['content-desc'], node.text, node.class].includes(label)) return false;
    if (node.enabled !== 'true' || !node.bounds) return false;

    const [left, top, right, bottom] = node.bounds.match(/-?\d+/g).map(Number);
    return right > left && bottom > top && top >= 0 && bottom <= 2856;
  });
}

const pause = milliseconds => new Promise(resolve => setTimeout(resolve, milliseconds));

if (action === 'wait') {
  let found = false;
  for (let attempt = 0; attempt < 10; attempt++) {
    if (find(argument)) {
      found = true;
      break;
    }
    await pause(1000);
  }
  if (!found) throw Error(`Timed out waiting for ${argument}`);
}

if (action === 'tap') {
  const node = find(argument);
  if (!node) throw Error(`Missing ${argument}`);

  const [left, top, right, bottom] = node.bounds.match(/-?\d+/g).map(Number);
  adb('shell', 'input', 'tap', String(Math.round((left + right) / 2)),
    String(Math.round((top + bottom) / 2)));
  await pause(800);
}

if (action === 'text') {
  adb('shell', 'input', 'text', argument.replaceAll(' ', '%s'));
  await pause(800);
}

if (action === 'list') {
  console.log(nodes().filter(node => node.text || node['content-desc']));
}

if (action === 'capture') {
  fs.writeFileSync(`/tmp/${argument}.xml`,
    adb('exec-out', 'uiautomator', 'dump', '/dev/tty'));
  fs.writeFileSync(`/tmp/${argument}.png`,
    execFileSync('adb', ['-s', serial, 'exec-out', 'screencap', '-p'], {
      maxBuffer: 16_000_000,
    }));
}
