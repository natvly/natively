const vscode = require('vscode');
const { DeviceInventory } = require('./device-inventory');
const { launchDevices } = require('./device-target');
const { appForDocument, rootWorkspaceApp, workspaceApps } = require('./workspace-apps');
const { nativelyExecutable, runtimeInfo } = require('./toolchain');

const selectedDeviceCommand = 'flutter.getSelectedDeviceId';
const selectDeviceCommand = 'flutter.selectDevice';
const nativelySelectDevice = 'natively.selectDevice';
const selectionKey = 'natively.launchDevices';

async function peerCommand(command, output) {
  const commands = await vscode.commands.getCommands();
  if (!commands.includes(command)) return {};

  try {
    return { handled: true, value: await vscode.commands.executeCommand(command) };
  } catch (error) {
    output.appendLine(`Device selection: ${error.message}`);
    return {};
  }
}

function pickDevice(pendingInventory, mode) {
  const picker = vscode.window.createQuickPick();
  const prompt = 'Select a device for Natively';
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
      const device = inventory?.devices.find((entry) => entry.id === id);
      if (!device) return;

      resolve(device);
      picker.hide();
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
  const active = await appForDocument(folder, document);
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

    const commands = await vscode.commands.getCommands(true);
    if (disposed || revision !== scopeRevision) return;

    if (commands.includes(selectDeviceCommand)) {
      status.hide();
    } else {
      status.text = `$(device-mobile) ${selected[statusApp]?.name ?? 'Select Device'}`;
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
    const app = document
      ? await appForDocument(vscode.workspace.getWorkspaceFolder(document.uri), document)
      : folders.length === 1 ? await rootWorkspaceApp(folders[0]) : undefined;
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
    if (device) selected[app] = { id: device.id, name: device.name };
    else delete selected[app];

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
      if ((await peerCommand(selectDeviceCommand, output)).handled) return;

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

    const peer = await peerCommand(selectedDeviceCommand, output);
    const selectedId = peer.handled ? peer.value : selected[app]?.id;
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
      if (!peer.handled) await remember(app);
    }

    const device = await pickDevice(available, mode);
    if (device && !peer.handled) await remember(app, device);
    return device;
  };
}

module.exports = { registerDevices };
