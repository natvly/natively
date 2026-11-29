const assert = require('node:assert/strict');
const test = require('node:test');
const { connectedDevices, launchDevices, legacyDeviceScopes, noDevices, rememberedDevice } = require('../src/device-target');

const android = { id: 'emulator-5562', platform: 'Android', category: 'Emulator', status: 'available' };
const simulator = { id: 'iphone-simulator', platform: 'iOS', category: 'Simulator', status: 'Booted' };
const phone = { id: 'iphone-device', platform: 'iOS', category: 'Physical Device', status: 'connected' };
const connected = [android, simulator, phone];

test('requires a fresh choice when old app and SDK-package picks disagree in either direction', () => {
  const app = '/workspace/app';
  const sdk = `${app}/natively_sdk/packages/natively_widgets`;
  const unrelated = '/workspace/other/natively_sdk/packages/natively_widgets';
  for (const [rootDevice, editorDevice] of [[android, simulator], [simulator, android]]) {
    const selected = {
      [app]: rootDevice, [sdk]: editorDevice, [unrelated]: phone,
    };
    assert.deepEqual(legacyDeviceScopes(selected, app), [sdk]);
    assert.equal(rememberedDevice(selected, app), undefined);
    assert.equal(rememberedDevice({ [sdk]: editorDevice, [unrelated]: phone }, app), editorDevice);
    assert.equal(rememberedDevice({ ...selected, [sdk]: rootDevice }, app), rootDevice);
  }
});

test('offers connected mobile devices from managed discovery or the CLI fallback', () => {
  assert.deepEqual(connectedDevices([
    ...connected,
    { ...simulator, status: 'Shutdown' },
    { ...android, status: 'offline' },
    { platform: 'macOS', status: 'available' },
  ]), connected);
});

test('a pinned launch target overrides the peer selection', () => {
  assert.deepEqual(launchDevices(connected, { pinnedId: phone.id, selectedId: android.id, mode: 'debug' }), {
    candidates: [phone], device: phone,
  });
  assert.throws(() => launchDevices(connected, { pinnedId: 'gone', selectedId: android.id, mode: 'debug' }),
    /Device gone is unavailable/);
});

test('a desktop selection from the peer offers the connected mobile devices', () => {
  const macOS = { id: 'macos', platform: 'macOS', category: 'Physical Device', status: 'available' };
  assert.deepEqual(launchDevices(connectedDevices([macOS, android]), {
    selectedId: macOS.id,
    mode: 'debug',
  }), { candidates: [android], device: undefined });
});

test('uses a connected selection and reprompts when that selection disconnects', () => {
  assert.equal(launchDevices(connected, { selectedId: android.id, mode: 'debug' }).device, android);
  assert.deepEqual(launchDevices([phone], { selectedId: android.id, mode: 'debug' }), {
    candidates: [phone], device: undefined,
  });
  assert.throws(() => launchDevices([], { mode: 'debug' }), { message: noDevices });
});

test('an incompatible saved simulator offers compatible devices for this run', () => {
  for (const mode of ['profile', 'release']) {
    assert.deepEqual(launchDevices(connected, { selectedId: simulator.id, mode }), {
      candidates: [android, phone], device: undefined,
    });
    assert.throws(() => launchDevices(connected, { pinnedId: simulator.id, mode }), /only support debug mode/);
    assert.throws(() => launchDevices([simulator], { mode }), /only support debug mode/);
  }
});
