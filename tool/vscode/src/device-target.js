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

module.exports = { connectedDevices, launchDevices, noDevices };
