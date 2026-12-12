const fs = require('node:fs/promises');
const path = require('node:path');

function dependsOnNatively(manifest) {
  const sections = manifest.split(/^([a-zA-Z][\w-]*):/m);
  const dependencies = sections.indexOf('dependencies');
  if (dependencies === -1) return false;

  const block = sections[dependencies + 1];
  const indent = /^([ \t]+)[^\s#]/m.exec(block)?.[1];
  return Boolean(indent && block.split(/\r?\n/).some((line) =>
    line.startsWith(indent) && /^natively:(?:\s|$)/.test(line.slice(indent.length))));
}

async function hasDefaultEntry(directory) {
  try {
    return (await fs.stat(path.join(directory, 'lib', 'main.dart'))).isFile();
  } catch (error) {
    if (error.code !== 'ENOENT' && error.code !== 'ENOTDIR') throw error;
    return false;
  }
}

async function findApp(file, boundary) {
  let current = path.dirname(file);
  while (includesPath(boundary, current)) {
    try {
      const manifest = await fs.readFile(path.join(current, 'pubspec.yaml'), 'utf8');
      // SDK packages also declare Natively assets, but have no app entry point.
      if (dependsOnNatively(manifest) ||
          (/^natively:(?:\s|$)/m.test(manifest) && await hasDefaultEntry(current))) {
        return current;
      }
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
