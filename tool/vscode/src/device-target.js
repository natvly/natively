const path = require('node:path');

const noDevices = 'No Natively devices are connected. Boot an iOS simulator or Android emulator, or connect a device.';

function connectedDevices(devices) {
  return devices.filter((device) =>
    ['iOS', 'Android'].includes(device.platform) &&
    ['available', 'Booted', 'connected'].includes(device.status));
}

function launchDevices(connected, { pinnedId, selectedId, mode }) {
  const pinned = connected.find((device) => device.id === pinnedId);
  if (pinnedId && !pinned) throw new Error(`Device ${pinnedId} is unavailable.`);
  if (!connected.length) throw new Error(noDevices);

  const candidates = (pinned ? [pinned] : connected).filter((device) =>
    mode === 'debug' || device.platform !== 'iOS' || device.category !== 'Simulator');
  if (!candidates.length) {
    throw new Error(`iOS simulators only support debug mode. Choose an Android target or a physical iOS device for ${mode} mode.`);
  }

  return { candidates, device: pinned ?? candidates.find((device) => device.id === selectedId) };
}

function legacyDeviceScopes(selected, app) {
  const sdkPackages = path.join(app, 'natively_sdk', 'packages');
  return Object.keys(selected).filter((directory) => path.dirname(directory) === sdkPackages);
}

function rememberedDevice(selected, app) {
  const candidates = [app, ...legacyDeviceScopes(selected, app)]
    .map((directory) => selected[directory])
    .filter((device) => device?.id);
  // Earlier versions could store a second choice under an SDK package. Only
  // reuse the stored ID when all scopes agree on the target.
  if (new Set(candidates.map((device) => device.id)).size === 1) {
    return candidates[0];
  }
}

module.exports = { connectedDevices, launchDevices, legacyDeviceScopes, noDevices, rememberedDevice };
