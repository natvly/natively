const assert = require('node:assert/strict');
const test = require('node:test');
const { decode, encode, nativelyProgress } = require('../src/dap');

test('forwards fragmented and adjacent DAP messages with UTF-8 content', () => {
  const source = [
    { seq: 1, type: 'event', event: 'output', body: { output: 'é…📱' } },
    { seq: 2, type: 'event', event: 'terminated' },
  ];
  const seen = [];
  const receive = decode((message) => seen.push(message));
  const frames = Buffer.concat(source.map(encode));
  for (let index = 0; index < frames.length; index += 7) {
    receive(frames.subarray(index, index + 7));
  }
  assert.deepEqual(seen, source);
});

test('owns the title and preserves progress details and tool output', () => {
  const original = {
    seq: 4, type: 'event', event: 'progressStart',
    body: { progressId: 'launch', title: 'Flutter', message: 'Running Xcode build…' },
  };
  assert.deepEqual(nativelyProgress(original), {
    ...original, body: { ...original.body, title: 'Natively' },
  });
  const output = { seq: 5, type: 'event', event: 'output', body: { output: 'Flutter engine diagnostics' } };
  assert.equal(nativelyProgress(output), output);
  assert.equal(original.body.title, 'Flutter');
});
