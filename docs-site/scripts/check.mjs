import {existsSync, readFileSync, readdirSync, statSync} from 'node:fs';
import {join, relative} from 'node:path';
import {fileURLToPath} from 'node:url';

const root = fileURLToPath(new URL('../build/site/', import.meta.url));
const errors = [];
const anchorCache = new Map();
const origin = 'http://localhost';
let checked = 0;

if (existsSync(join(root, 'source'))) errors.push('Unexpected contributor output: /source');

function generatedPath(url) {
  const pathname = decodeURIComponent(url.pathname);
  const path = join(root, pathname);
  if (!existsSync(path)) return null;
  const file = statSync(path).isDirectory() ? join(path, 'index.html') : path;
  return existsSync(file) ? file : null;
}

function checkReference(href, base) {
  const url = new URL(href, origin + base);
  if (url.origin !== origin) return;

  checked++;
  const file = generatedPath(url);
  if (!file) {
    errors.push(`${base} → ${href} (missing path)`);
    return;
  }
  if (!url.hash) return;

  if (!anchorCache.has(file)) {
    const html = readFileSync(file, 'utf8');
    const ids = [...html.matchAll(/\s(?:id|name)=["']([^"']+)["']/g)].map(([, id]) => id);
    anchorCache.set(file, new Set(ids));
  }
  const id = decodeURIComponent(url.hash.slice(1));
  if (!anchorCache.get(file).has(id)) errors.push(`${base} → ${href} (missing anchor)`);
}

for (const entry of readdirSync(root, {recursive: true, withFileTypes: true})) {
  if (!entry.isFile() || !entry.name.endsWith('.html')) continue;
  const file = join(entry.parentPath, entry.name);
  const local = relative(root, file);
  if (local.startsWith('api/reference/')) continue; // dart doc --validate-links owns this tree.

  const base = '/' + local.split('/').map(encodeURIComponent).join('/').replace(/index\.html$/, '');
  const html = readFileSync(file, 'utf8');
  const ids = [...html.matchAll(/\sid=["']([^"']+)["']/g)].map(([, id]) => id);
  if (new Set(ids).size !== ids.length) errors.push(`${base} (duplicate IDs)`);
  for (const [, href] of html.matchAll(/\s(?:href|src)=["']([^"']+)["']/g)) {
    checkReference(href.replaceAll('&amp;', '&'), base);
  }
}

for (const name of ['search-index.json', 'icon-search-Icons.json', 'icon-search-SFSymbols.json']) {
  const file = join(root, name);
  if (!existsSync(file) && name !== 'search-index.json') continue; // Guides-only build.
  const index = JSON.parse(readFileSync(file, 'utf8'));
  for (const [, href] of index) checkReference(href, '/' + name);
}

if (errors.length) {
  console.error(errors.slice(0, 60).join('\n'));
  console.error(`${errors.length} errors across ${checked} local links and search targets.`);
  process.exitCode = 1;
} else {
  console.log(`Verified ${checked} local links and search targets.`);
}
