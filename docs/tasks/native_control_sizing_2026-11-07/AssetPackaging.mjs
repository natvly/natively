// Run from the repository root after building the standalone Chat app.
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import {execFileSync} from 'node:child_process';

const assets = [];
const apk = 'examples/chat/build/app/outputs/flutter-apk/app-debug.apk';
const ios = process.env.CHAT_IOS_APP ||
  '/tmp/natively-chat-theme-native/products/Debug-iphonesimulator/Runner.app';
const hash = bytes => crypto.createHash('sha256').update(bytes).digest('hex');

function walk(directory) {
  for (const entry of fs.readdirSync(directory, {withFileTypes: true})) {
    if (entry.name.startsWith('.')) continue;

    const file = path.join(directory, entry.name);
    if (entry.isDirectory()) walk(file);
    else assets.push(file);
  }
}

walk('examples/chat/assets');

const result = assets.map(source => {
  const asset = source.replace('examples/chat/', '');
  const sourceHash = hash(fs.readFileSync(source));
  const androidHash = hash(execFileSync('unzip', [
    '-p', apk, `assets/natively_assets/${asset}`,
  ], {maxBuffer: 8_000_000}));
  const iosHash = hash(fs.readFileSync(`${ios}/NativelyAssets/${asset}`));

  if (sourceHash !== androidHash || sourceHash !== iosHash) {
    throw Error(`Packaged asset differs: ${asset}`);
  }

  return {asset, source: sourceHash, android: androidHash, ios: iosHash};
});

const output = new URL('./evidence/asset-packaging.json', import.meta.url);
fs.writeFileSync(output, JSON.stringify({
  checkedAt: new Date().toISOString(),
  excluded: ['assets/.gitkeep (hidden placeholder, not a runtime asset)'],
  assets: result,
}, null, 2));

console.log(`${result.length} managed assets match source, APK and iOS app`);
