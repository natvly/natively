import fs from 'node:fs';
import assert from 'node:assert/strict';
const root = process.argv[2];
assert(root, 'supply the implementation evidence directory');
const read = path => JSON.parse(fs.readFileSync(`${root}/${path}`));
const records = Object.fromEntries(read('android/geometry.json').map(r => [r.name, r.nodes]));
const frame = n => [n.x, n.y, n.width, n.height];
const summary = [];
const initialAction = records['plain-null'].find(n => n.text === 'Action input');
const initialLeading = records['plain-null'].find(n => n.description === 'Leading input');
for (const name of ['plain-null', 'plain-true', 'plain-false', 'plain-cleared', 'composed-null', 'composed-true', 'composed-false', 'composed-cleared']) {
  assert.equal(records[name].find(n => n.text === 'Action input').identity, initialAction.identity);
  assert.equal(records[name].find(n => n.description === 'Leading input').identity, initialLeading.identity);
}
for (const prefix of ['plain', 'composed', 'composed-rich-rtl']) {
  const labels = prefix === 'plain' ? ['Workspace', 'Native subtitle'] : ['Team', 'Available'];
  const initial = labels.map(text => records[`${prefix}-null`].find(n => n.text === text));
  const states = ['null', 'true', 'false', 'cleared'].map(value => {
    const nodes = records[`${prefix}-${value}`];
    const title = labels.map(text => nodes.find(n => n.text === text));
    for (let i = 0; i < title.length; i++) {
      assert.equal(title[i].identity, initial[i].identity);
      assert.equal(title[i].width, initial[i].width);
      assert.equal(title[i].height, initial[i].height);
      if (value === 'cleared') assert.deepEqual(frame(title[i]), frame(initial[i]));
    }
    if (prefix === 'plain' && value === 'true') {
      const toolbar = nodes.find(n => n.type === 'MaterialToolbar' && n.title === 'Workspace');
      for (const label of title) assert(Math.abs(label.x + label.width / 2 - toolbar.x - toolbar.width / 2) <= 0.5);
    }
    if (prefix !== 'plain') {
      assert.equal(title[1].x - title[0].x, initial[1].x - initial[0].x);
      assert.equal(title[1].y - title[0].y, initial[1].y - initial[0].y);
      if (value === 'true') {
        assert(prefix.endsWith('rtl') ? title[0].x < initial[0].x : title[0].x > initial[0].x);
      }
    }
    return { value, labels: title.map(n => ({ text: n.text, frame: frame(n), identity: n.identity })) };
  });
  summary.push({ prefix, states });
}
const ctl = name => records[name].find(n => n.type === 'CollapsingToolbarLayout');
const collapsed = ctl('large-collapsed');
const updated = ctl('large-collapsed-retained-update');
assert.equal(collapsed.identity, updated.identity);
assert.equal(collapsed.y, updated.y);
assert.equal(collapsed.expandedGravity, updated.expandedGravity);
assert.notEqual(collapsed.compactGravity, updated.compactGravity);
const searches = Object.fromEntries(read('android-search/geometry.json').map(r => [r.name, r.nodes]));
for (const [prefix, query] of [['separate', 'needle'], ['integrated', 'needlenarrow']]) {
  const editor = searches[`${prefix}-search-open`].find(n => n.type.includes('EditText') && n.text === query);
  assert(editor);
  for (let i = 0; i < 3; i++) {
    const next = searches[`${prefix}-search-update-${i}`].find(n => n.type.includes('EditText') && n.text === query);
    assert.equal(next?.identity, editor.identity);
  }
}
const ios = read('ios/geometry.json');
assert.equal(new Set(ios.map(r => r.barIdentity)).size, 1);
const composed = ios.filter(r => r.key.startsWith('0x'));
assert.equal(new Set(composed.map(r => r.key.split('|')[0])).size, 1);
for (const value of ['null', 'true', 'false']) assert(composed.some(r => r.state.startsWith(`Shared: ${value}`)));
for (const key of new Set(ios.filter(r => !r.searchActive).map(r => r.key))) {
  const rows = ios.filter(r => r.key === key);
  for (const row of rows) {
    assert.deepEqual(row.labels, rows[0].labels);
    assert.equal(row.titleView, rows[0].titleView);
  }
}
assert(ios.some(r => r.searchActive && r.state.startsWith('Shared: true')));
assert(ios.some(r => r.searchActive && r.state.startsWith('Shared: false')));
fs.writeFileSync(`${root}/comparison.json`, JSON.stringify({ android: summary, collapse: { collapsed, updated }, ios }, null, 2) + '\n');
console.log('PASS native geometry, composed descendant layout/clearing, retained collapse, active search and UIKit no-op records');
