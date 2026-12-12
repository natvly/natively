const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const os = require('node:os');
const path = require('node:path');
const { pathToFileURL } = require('node:url');
const test = require('node:test');
const { ownsReloadFile } = require('../src/reload-target');

test('owns app files and resolved local package sources, including siblings outside cwd', async (t) => {
  const root = await fs.mkdtemp(path.join(os.tmpdir(), 'natively-reload-target-'));
  t.after(() => fs.rm(root, { recursive: true }));
  const app = path.join(root, 'app');
  await fs.mkdir(path.join(app, '.dart_tool'), { recursive: true });
  await fs.mkdir(path.join(app, 'lib'));
  await fs.writeFile(path.join(app, 'pubspec.yaml'), 'name: app\nnatively:\n');
  await fs.writeFile(path.join(app, 'lib', 'main.dart'), '');
  const config = path.join(app, '.dart_tool', 'package_config.json');
  const absolutePackage = path.join(root, 'external library');
  await fs.writeFile(config, JSON.stringify({
    packages: [
      { name: 'framework', rootUri: '../../framework', packageUri: 'lib/' },
      { name: 'external', rootUri: pathToFileURL(absolutePackage).href, packageUri: 'lib/' },
    ],
  }));

  assert.equal(await ownsReloadFile(app, path.join(app, 'lib/main.dart')), true);
  assert.equal(await ownsReloadFile(app, path.join(root, 'framework/lib/widget.dart')), true);
  assert.equal(await ownsReloadFile(app, path.join(root, 'framework/test/widget.dart')), false);
  assert.equal(await ownsReloadFile(app, path.join(root, 'unrelated/lib/main.dart')), false);
  assert.equal(await ownsReloadFile(app, path.join(app, '.dart_tool/generated.dart')), false);
  const externalFile = path.join(absolutePackage, 'lib/widget.dart');
  assert.equal(await ownsReloadFile(app, externalFile), false);
  assert.equal(await ownsReloadFile(app, externalFile, [root]), true);
});
