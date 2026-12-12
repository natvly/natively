const vscode = require('vscode');
const { DeviceInventory } = require('./device-inventory');
const { launchDevices, legacyDeviceScopes, rememberedDevice } = require('./device-target');
const { appForDefaultLaunch, workspaceApps } = require('./workspace-apps');
const { nativelyExecutable, runtimeInfo } = require('./toolchain');

const selectedDeviceCommand = 'flutter.getSelectedDeviceId';
const selectDeviceCommand = 'flutter.selectDevice';
const nativelySelectDevice = 'natively.selectDevice';
const selectionKey = 'natively.launchDevices';

async function hasDevicePeer() {
  const commands = await vscode.commands.getCommands(true);
  return commands.includes(selectDeviceCommand) && commands.includes(selectedDeviceCommand);
}

async function peerCommand(command, output) {
  try {
    return await vscode.commands.executeCommand(command);
  } catch (error) {
    output.appendLine(`Device selection: ${error.message}`);
  }
}

function pickDevice(pendingInventory, mode, unavailableId) {
  const picker = vscode.window.createQuickPick();
  const prompt = unavailableId
    ? `Device ${unavailableId} is unavailable for this launch. Select a device for Natively.`
    : 'Select a device for Natively';
  picker.placeholder = prompt;
  picker.matchOnDetail = true;
  picker.busy = true;

  return new Promise((resolve, reject) => {
    let inventory;
    let watcher;
    let ready = false;
    let open = true;

    function update() {
      if (!open) return;
      if (inventory.error) {
        reject(inventory.error);
        picker.hide();
        return;
      }

      let candidates = [];
      let placeholder = prompt;
      try {
        candidates = launchDevices(inventory.devices, { mode }).candidates;
      } catch (error) {
        if (ready) placeholder = error.message;
      }

      const activeId = picker.activeItems[0]?.device.id;
      picker.items = candidates.map((device) => ({
        label: device.name,
        description: `${device.platform} · ${device.category}`,
        detail: device.id,
        device,
      }));
      const activeItem = picker.items.find((item) => item.device.id === activeId);
      if (activeItem) picker.activeItems = [activeItem];
      picker.placeholder = placeholder;
      picker.busy = !ready && candidates.length === 0;
    }

    picker.onDidHide(() => {
      open = false;
      watcher?.dispose();
      picker.dispose();
      resolve(undefined);
    });
    picker.onDidAccept(() => {
      const id = picker.selectedItems[0]?.device.id;
      if (!id || !inventory) return;

      try {
        const { device } = launchDevices(inventory.devices, { pinnedId: id, mode });
        resolve(device);
        picker.hide();
      } catch (error) {
        update();
        picker.placeholder = error.message;
      }
    });

    picker.show();
    void pendingInventory.then(async (value) => {
      if (!open) return;

      inventory = value;
      watcher = inventory.subscribe(update);
      update();
      await inventory.ready;
      ready = true;
      update();
    }).catch((error) => {
      if (!open) return;

      reject(error);
      picker.hide();
    });
  });
}

async function commandApp() {
  const document = vscode.window.activeTextEditor?.document;
  const folder = document && vscode.workspace.getWorkspaceFolder(document.uri);
  const active = await appForDefaultLaunch(folder, document);
  if (active) return active;

  const folders = folder ? [folder] : (vscode.workspace.workspaceFolders ?? []);
  const apps = (await Promise.all(folders.map(workspaceApps))).flat();
  if (!apps.length) throw new Error('Open a Natively app to select its launch device.');
  if (apps.length === 1) return apps[0];

  const picked = await vscode.window.showQuickPick(apps, { placeHolder: 'Select a Natively app' });
  return picked;
}

function registerDevices(context, output) {
  const inventories = new Map();
  const selected = context.workspaceState.get(selectionKey, {});
  const status = vscode.window.createStatusBarItem('device', vscode.StatusBarAlignment.Right, 50);
  status.name = 'Natively Device';
  status.command = nativelySelectDevice;
  status.tooltip = 'Select the Natively launch device';

  let statusApp;
  let scopeRevision = 0;
  let peerCheck;
  let disposed = false;

  async function updateStatus() {
    const revision = scopeRevision;
    if (!statusApp || disposed) return;

    const peer = await hasDevicePeer();
    if (disposed || revision !== scopeRevision) return;

    if (peer) {
      status.hide();
    } else {
      status.text = `$(device-mobile) ${rememberedDevice(selected, statusApp)?.name ?? 'Select Device'}`;
      status.show();
    }
  }

  function checkStatus() {
    void updateStatus().catch((error) => output.appendLine(`Device status: ${error.message}`));
  }

  async function updateStatusScope() {
    const revision = ++scopeRevision;
    const document = vscode.window.activeTextEditor?.document;
    const folders = vscode.workspace.workspaceFolders ?? [];
    const folder = document
      ? vscode.workspace.getWorkspaceFolder(document.uri)
      : folders.length === 1 ? folders[0] : undefined;
    const app = await appForDefaultLaunch(folder, document);
    if (disposed || revision !== scopeRevision) return;

    statusApp = app;
    if (!app) {
      clearInterval(peerCheck);
      peerCheck = undefined;
      status.hide();
      return;
    }

    // Command registration can finish after an extension activates and has no change event.
    peerCheck ??= setInterval(checkStatus, 500);
    checkStatus();
  }

  function checkScope() {
    void updateStatusScope().catch((error) => output.appendLine(`Device status: ${error.message}`));
  }

  async function remember(app, device) {
    for (const legacy of legacyDeviceScopes(selected, app)) delete selected[legacy];
    selected[app] = { id: device.id, name: device.name };

    checkStatus();
    await context.workspaceState.update(selectionKey, selected);
  }

  function inventoryFor(app, cli, verifiedRuntime) {
    const current = inventories.get(cli);
    if (current && !current.inventory?.error &&
        (!verifiedRuntime || !current.sdkPath || current.sdkPath === verifiedRuntime.sdkPath)) {
      return current.pending;
    }

    current?.inventory?.dispose();
    const entry = {};
    entry.pending = Promise.resolve(verifiedRuntime ?? runtimeInfo(cli, app, output)).then((info) => {
      if (disposed) throw new Error('The Natively device inventory was closed.');

      entry.sdkPath = info.sdkPath;
      entry.inventory = new DeviceInventory(info, app, output);
      return entry.inventory;
    }).catch((error) => {
      if (inventories.get(cli) === entry) inventories.delete(cli);
      throw error;
    });
    inventories.set(cli, entry);
    return entry.pending;
  }

  context.subscriptions.push(status,
    vscode.window.onDidChangeActiveTextEditor(checkScope),
    vscode.window.onDidChangeWindowState(checkStatus),
    vscode.workspace.onDidChangeWorkspaceFolders(checkScope),
    vscode.extensions.onDidChange(checkStatus), {
    dispose() {
      disposed = true;
      clearInterval(peerCheck);
      for (const entry of inventories.values()) entry.inventory?.dispose();
      inventories.clear();
    },
  }, vscode.commands.registerCommand(nativelySelectDevice, async () => {
    try {
      if (await hasDevicePeer()) {
        await peerCommand(selectDeviceCommand, output);
        return;
      }

      const app = await commandApp();
      if (!app) return;

      const cli = await nativelyExecutable(vscode.Uri.file(app));
      const device = await pickDevice(inventoryFor(app, cli), 'debug');
      if (device) await remember(app, device);
    } catch (error) {
      void vscode.window.showErrorMessage(error.message);
    }
  }));

  checkScope();

  return async function deviceForLaunch(app, cli, { pinnedId, mode }, runtimeReady) {
    const available = runtimeReady.then((info) => inventoryFor(app, cli, info));
    if (pinnedId) {
      const inventory = await available;
      await inventory.ready;
      if (inventory.error) throw inventory.error;
      return launchDevices(inventory.devices, { pinnedId, mode }).device;
    }

    const peer = await hasDevicePeer();
    const selectedId = peer
      ? await peerCommand(selectedDeviceCommand, output)
      : rememberedDevice(selected, app)?.id;
    if (selectedId) {
      const inventory = await available;
      await inventory.ready;
      if (inventory.error) throw inventory.error;
      if (inventory.devices.length) {
        try {
          const { device } = launchDevices(inventory.devices, { selectedId, mode });
          if (device) return device;
        } catch {
          // The live picker can accept a suitable device when it connects.
        }
      }
    }

    const device = await pickDevice(available, mode, selectedId);
    if (device && !peer) await remember(app, device);
    return device;
  };
}

module.exports = { registerDevices };
