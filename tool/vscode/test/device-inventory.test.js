const assert = require('node:assert/strict');
const { EventEmitter } = require('node:events');
const { PassThrough } = require('node:stream');
const test = require('node:test');
const { DeviceInventory } = require('../src/device-inventory');

function startInventory() {
  const child = new EventEmitter();
  child.stdin = new PassThrough();
  child.stdout = new PassThrough();
  child.stderr = new PassThrough();
  child.kill = () => { child.killed = true; };

  const requests = [];
  child.stdin.on('data', (data) => requests.push(...JSON.parse(data)));
  const inventory = new DeviceInventory({ sdkPath: '/sdk' }, '/app', {}, () => child);
  const receive = (message) => child.stdout.write(JSON.stringify([message]) + '\n');
  receive({ event: 'daemon.connected' });

  return { inventory, child, receive, requests };
}

const android = { id: 'emulator-5562', name: 'Generic Android emulator', platformType: 'android', emulator: true, emulatorId: 'Pixel_9_Pro' };
const ios = { id: 'sim', name: 'iPhone', platformType: 'ios', emulator: true };

test('takes one mobile snapshot and updates it from connection events', async () => {
  const { inventory, receive, requests } = startInventory();
  const lists = [];
  const subscription = inventory.subscribe(() => lists.push(inventory.devices.map(({ id }) => id)));

  receive({ id: 'initial', result: [android, { id: 'chrome', name: 'Chrome', platformType: 'web' }, { ...ios, isConnected: false }] });
  receive({ id: 'watch' });
  await inventory.ready;
  assert.deepEqual(inventory.devices, [{ id: android.id, name: 'Pixel 9 Pro', platform: 'Android', category: 'Emulator' }]);

  receive({ event: 'device.removed', params: { id: android.id } });
  receive({ event: 'device.added', params: ios });
  assert.deepEqual(lists, [[android.id], [], [ios.id]]);
  assert.deepEqual(requests.map(({ method }) => method), ['device.getDevices', 'device.enable']);

  subscription.dispose();
  inventory.dispose();
});

test('clears the inventory when the daemon exits after discovery', async () => {
  const { inventory, child, receive } = startInventory();
  receive({ id: 'initial', result: [android] });
  receive({ id: 'watch' });
  await inventory.ready;

  child.emit('close');
  assert.match(inventory.error.message, /daemon exited/);
  assert.deepEqual(inventory.devices, []);
  assert.equal(child.killed, true);
});

test('rejects initialization failure without keeping a stale snapshot', async () => {
  const { inventory, child, receive } = startInventory();
  receive({ id: 'initial', result: [android] });
  receive({ id: 'watch', error: 'unsupported' });

  await assert.rejects(inventory.ready, /could not initialize discovery/);
  assert.deepEqual(inventory.devices, []);
  assert.equal(child.killed, true);
});
