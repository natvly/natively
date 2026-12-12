const { spawn } = require('node:child_process');
const { EventEmitter } = require('node:events');
const path = require('node:path');
const { createInterface } = require('node:readline');

function nativeDevice(device) {
  if (typeof device?.id !== 'string' || typeof device.name !== 'string') return;

  const platform = { ios: 'iOS', android: 'Android' }[device.platformType];
  if (!['iOS', 'Android'].includes(platform) || device.isConnected === false) return;

  const emulatorName = platform === 'Android' && device.emulator
    ? device.emulatorId?.replaceAll('_', ' ')
    : undefined;
  return {
    id: device.id,
    name: emulatorName || device.name,
    platform,
    category: device.emulator ? (platform === 'iOS' ? 'Simulator' : 'Emulator') : 'Physical Device',
  };
}

class DeviceInventory {
  #devices = new Map();
  #changes = new EventEmitter();
  #complete;
  #reject;
  #timer;
  #child;
  #lines;

  constructor(info, cwd, output, start = spawn) {
    this.ready = new Promise((resolve, reject) => {
      this.#complete = resolve;
      this.#reject = reject;
    });
    // Discovery also runs while there is no picker listening for errors.
    this.ready.catch(() => {});

    this.#child = start(path.join(info.sdkPath, 'bin', 'flutter'), ['daemon'], {
      cwd,
      env: { ...process.env, ...info.environment },
      stdio: ['pipe', 'pipe', 'pipe'],
    });
    this.#lines = createInterface({ input: this.#child.stdout });
    this.#lines.on('line', (line) => this.#receive(line));
    this.#child.stderr.setEncoding('utf8').on('data', (chunk) => output.append(chunk));
    this.#child.stdin.on('error', (error) => this.#finish(error));
    this.#child.on('error', (error) => this.#finish(error));
    this.#child.on('close', () => this.#finish(new Error('The managed device daemon exited.')));
    this.#timer = setTimeout(() => this.#finish(new Error('The managed device daemon did not finish discovery.')), 60000);
  }

  get devices() {
    return [...this.#devices.values()];
  }

  subscribe(listener) {
    this.#changes.on('change', listener);
    return { dispose: () => this.#changes.off('change', listener) };
  }

  dispose() {
    this.#finish(new Error('The managed device inventory was closed.'));
  }

  #send(id, method) {
    this.#child.stdin.write(JSON.stringify([{ id, method }]) + '\n');
  }

  #receive(line) {
    if (this.error || !line.startsWith('[')) return;

    let messages;
    try {
      messages = JSON.parse(line);
    } catch {
      // The Flutter launcher can emit text before the daemon protocol starts.
      return;
    }
    if (!Array.isArray(messages)) return;

    for (const message of messages) {
      this.#apply(message);
    }
  }

  #apply(message) {
    if (message?.event === 'daemon.connected') {
      // Take one snapshot before polling to avoid racing a disconnect against it.
      this.#send('initial', 'device.getDevices');
    } else if (message?.id === 'initial' && Array.isArray(message.result)) {
      this.#devices = new Map(message.result.map(nativeDevice).filter(Boolean).map((device) => [device.id, device]));
      this.#changes.emit('change');
      this.#send('watch', 'device.enable');
    } else if (message?.id === 'watch' && !message.error) {
      clearTimeout(this.#timer);
      this.#complete();
    } else if (['initial', 'watch'].includes(message?.id)) {
      this.#finish(new Error('The managed device daemon could not initialize discovery.'));
    } else if (message?.event === 'device.added') {
      const device = nativeDevice(message.params);
      if (device) {
        this.#devices.set(device.id, device);
        this.#changes.emit('change');
      }
    } else if (message?.event === 'device.removed' && this.#devices.delete(message.params?.id)) {
      this.#changes.emit('change');
    }
  }

  #finish(error) {
    if (this.error) return;

    this.error = error;
    clearTimeout(this.#timer);
    this.#devices.clear();
    this.#reject(error);
    this.#changes.emit('change');
    this.#lines.close();
    this.#child.stdin.end();
    this.#child.kill();
  }
}

module.exports = { DeviceInventory };
