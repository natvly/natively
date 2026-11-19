const fs = require('node:fs/promises');
const path = require('node:path');

async function findApp(file, boundary) {
  let current = path.dirname(file);
  while (includesPath(boundary, current)) {
    try {
      const manifest = await fs.readFile(path.join(current, 'pubspec.yaml'), 'utf8');
      if (/^natively:|^[ \t]+natively:(?:[ \t]|$)/m.test(manifest)) return current;
      return;
    } catch (error) {
      if (error.code !== 'ENOENT' && error.code !== 'ENOTDIR') throw error;
    }
    const parent = path.dirname(current);
    if (current === boundary || parent === current) return;
    current = parent;
  }
}

function includesPath(directory, file) {
  const relative = path.relative(directory, file);
  return relative !== '..' && !relative.startsWith('..' + path.sep) && !path.isAbsolute(relative);
}

module.exports = { findApp, includesPath };
