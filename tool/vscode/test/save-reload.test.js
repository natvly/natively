const assert = require('node:assert/strict');
const test = require('node:test');
const { reloadForSave } = require('../src/save-reload');
const extension = require('../package.json');

test('reloads on explicit saves by default and skips automatic saves', () => {
  const { default: setting } = extension.contributes.configuration.properties['natively.hotReloadOnSave'];
  assert.equal(setting, 'manual');
  assert.equal(reloadForSave(setting, true), true);
  assert.equal(reloadForSave(setting, false), false);
  assert.equal(reloadForSave(undefined, false), false);
});

test('keeps opt-in automatic saves and the behavior of existing boolean settings', () => {
  for (const setting of ['all', true]) {
    assert.equal(reloadForSave(setting, true), true);
    assert.equal(reloadForSave(setting, false), true);
  }
  for (const setting of ['never', false]) {
    assert.equal(reloadForSave(setting, true), false);
    assert.equal(reloadForSave(setting, false), false);
  }
});
