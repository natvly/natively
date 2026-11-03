import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import assert from 'node:assert/strict';

// Run from the repository root, including an export of the staged Git index.
const task = 'docs/tasks/app_bar_center_title_2026-11-03';
const evidence = `${task}/evidence/implementation`;
const hash = file => crypto.createHash('sha256').update(fs.readFileSync(file)).digest('hex');
const read = file => JSON.parse(fs.readFileSync(file, 'utf8'));
let artifacts = 0;
let sources = 0;
let links = 0;

for (const [relative, expected] of Object.entries(read(`${evidence}/artifact-manifest.json`).files)) {
  const file = `${evidence}/${relative}`;
  assert.equal(fs.statSync(file).size, expected.bytes, file);
  assert.equal(hash(file), expected.sha256, file);
  artifacts++;
}

const recorded = read(`${evidence}/source-manifest.json`);
// These are the owning slice and retained fixtures. Other recorded native and
// measurement hashes describe historical/concurrent snapshots, not this commit.
for (const [file, expected] of Object.entries({
  'packages/natively_widgets/lib/src/app_bar.dart': recorded.currentOwningSource['packages/natively_widgets/lib/src/app_bar.dart'],
  'packages/natively_widgets/test/app_bar_center_title_test.dart': recorded.currentOwningSource['packages/natively_widgets/test/app_bar_center_title_test.dart'],
  ...recorded.fixtures,
})) {
  assert.equal(hash(file), expected, file);
  sources++;
}

const commitValidation = read(`${task}/evidence/commit/validation.json`);
for (const [file, expected] of Object.entries({ ...commitValidation.fixtureHashes, ...commitValidation.freshArtifacts })) {
  assert.equal(hash(file), expected, file);
}

function visit(directory) {
  for (const entry of fs.readdirSync(directory, { withFileTypes: true })) {
    const file = `${directory}/${entry.name}`;
    if (entry.isDirectory()) {
      visit(file);
    } else if (file.endsWith('.md')) {
      const markdown = fs.readFileSync(file, 'utf8');
      for (const match of markdown.matchAll(/!?\[[^\]]*\]\(([^)]+)\)/g)) {
        const target = match[1].replace(/^<|>$/g, '').split('#')[0];
        if (!target || /^[a-z][a-z0-9+.-]*:/i.test(target)) continue;
        const resolved = path.resolve(path.dirname(file), decodeURIComponent(target));
        assert(fs.existsSync(resolved), `${file}: missing ${target}`);
        links++;
      }
    }
  }
}

visit(task);
console.log(`PASS: ${artifacts} retained artifact hashes, ${sources} owning/fixture hashes, ${links} local evidence links`);
console.log('Historical source/native snapshots remain provenance, not assertions of current native integration.');
