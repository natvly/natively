const path = require('node:path');
const vscode = require('vscode');
const { managedAdapter } = require('./dap');
const { registerDevices } = require('./devices');
const { type, launchProfiles, launchModeArguments, profilesForApp, resolveLaunchTarget } = require('./launch-target');
const { ownsReloadFile } = require('./reload-target');
const { reloadForSave } = require('./save-reload');
const { appForDocument, workspaceApps } = require('./workspace-apps');
const { nativelyExecutable, runtimeInfo } = require('./toolchain');

function registerDebug(context, output) {
  const deviceForLaunch = registerDevices(context, output);
  const sessions = new Map();
  const pendingReloads = new Map();
  const saveReasons = new WeakMap();
  const saveReloadTimers = new Map();
  const savingForReload = new Set();

  async function activeApp(folder) {
    return appForDocument(folder, vscode.window.activeTextEditor?.document);
  }

  async function resolveLaunch(folder, configuration) {
    const { cwd, program } = await resolveLaunchTarget(folder?.uri.fsPath, configuration, await activeApp(folder));
    const { mode, toolArgs } = launchModeArguments(configuration);
    if (toolArgs.some((arg) => /^(?:-d|--device(?:-id)?|--target|-t)(?:=|$)/.test(arg))) {
      throw new Error('Use deviceId and program in the launch configuration to select the target.');
    }

    const uri = vscode.Uri.file(cwd);
    const cli = await nativelyExecutable(uri);
    const pinnedId = configuration.deviceId;
    const runtime = vscode.window.withProgress({
      location: vscode.ProgressLocation.Notification,
      title: 'Preparing the Natively runtime',
    }, () => runtimeInfo(cli, cwd, output));
    const device = await deviceForLaunch(cwd, cli, { pinnedId, mode }, runtime);
    if (!device) return;
    const info = await runtime;

    return {
      ...configuration,
      cwd,
      program,
      customTool: cli,
      customToolReplacesArgs: 0,
      nativelyMode: mode,
      deviceId: device.id,
      toolArgs: [...toolArgs, '-d', device.id],
      nativelyRuntime: info,
    };
  }

  function reload(session, reason) {
    if (session?.type !== type || session.configuration.nativelyMode !== 'debug' ||
        session.configuration.noDebug) return Promise.resolve();
    const existing = pendingReloads.get(session.id);
    if (existing) {
      existing.next = reason;
      return existing.work;
    }
    const pending = { next: reason };
    pendingReloads.set(session.id, pending);
    pending.work = (async () => {
      while (pending.next) {
        const current = pending.next;
        pending.next = undefined;
        await session.customRequest('hotReload', { reason: current });
      }
    })().finally(() => pendingReloads.delete(session.id));
    return pending.work;
  }

  function report(error) {
    output.appendLine(error.message);
    void vscode.window.showErrorMessage(`Natively: ${error.message}`);
  }

  function isDartFile(document) {
    return document.languageId === 'dart' && document.uri.scheme === 'file';
  }

  async function saveAndReload() {
    const session = vscode.debug.activeDebugSession;
    if (session?.type !== type || session.configuration.nativelyMode !== 'debug' ||
        session.configuration.noDebug || savingForReload.has(session.id)) return;

    savingForReload.add(session.id);
    clearTimeout(saveReloadTimers.get(session.id));
    saveReloadTimers.delete(session.id);
    try {
      if (await vscode.workspace.saveAll(false) && sessions.has(session.id)) {
        await reload(session, 'manual');
      }
    } finally {
      savingForReload.delete(session.id);
    }
  }

  async function reloadAfterSave(document, reason) {
    const setting = vscode.workspace.getConfiguration('natively', document.uri).get('hotReloadOnSave');
    if (!reloadForSave(setting, reason === vscode.TextDocumentSaveReason.Manual)) return;

    const file = document.uri.fsPath;
    const folders = (vscode.workspace.workspaceFolders ?? [])
      .filter((folder) => folder.uri.scheme === 'file')
      .map((folder) => folder.uri.fsPath);
    for (const session of sessions.values()) {
      if (savingForReload.has(session.id) || session.configuration.nativelyMode !== 'debug' ||
          session.configuration.noDebug) continue;
      if (!await ownsReloadFile(session.configuration.cwd, file, folders) ||
          !sessions.has(session.id) || savingForReload.has(session.id)) continue;

      // A Save All can deliver several completed saves for the same session.
      clearTimeout(saveReloadTimers.get(session.id));
      const timer = setTimeout(() => {
        saveReloadTimers.delete(session.id);
        void reload(session, 'save').catch((error) => output.appendLine(`Hot reload: ${error.message}`));
      }, 100);
      saveReloadTimers.set(session.id, timer);
    }
  }

  context.subscriptions.push(
    vscode.commands.registerCommand('natively.startDebugging', async () => {
      try {
        const document = vscode.window.activeTextEditor?.document;
        const folder = document && vscode.workspace.getWorkspaceFolder(document.uri);
        const cwd = await activeApp(folder);
        if (!cwd) throw new Error('Open a Dart file in the Natively app to launch it.');
        const configurations = vscode.workspace.getConfiguration('launch', folder.uri).get('configurations', []);
        const profiles = await profilesForApp(configurations, folder.uri.fsPath, cwd, folder.name);
        const profile = profiles.length > 1
          ? (await vscode.window.showQuickPick(profiles.map((configuration) => ({
            label: configuration.name,
            description: path.relative(cwd, configuration.program),
            configuration,
          })), { placeHolder: 'Select a Natively launch profile for this app' }))?.configuration
          : profiles[0] ?? { ...launchProfiles(folder.uri.fsPath, cwd)[0], cwd };
        if (profile) await vscode.debug.startDebugging(folder, profile);
      } catch (error) {
        report(error);
      }
    }),
    vscode.debug.registerDebugConfigurationProvider(type, {
      async provideDebugConfigurations(folder) {
        if (!folder) return launchProfiles();

        const workspace = folder.uri.fsPath;
        const app = await activeApp(folder);
        if (app) return launchProfiles(workspace, app);

        const apps = await workspaceApps(folder);
        return apps.length ? apps.flatMap((app) => launchProfiles(workspace, app)) : launchProfiles();
      },
      async resolveDebugConfigurationWithSubstitutedVariables(folder, configuration) {
        try {
          return await resolveLaunch(folder, configuration);
        } catch (error) {
          report(error);
        }
      },
    }),
    vscode.debug.registerDebugAdapterDescriptorFactory(type, {
      createDebugAdapterDescriptor(session) {
        return managedAdapter(
          vscode,
          session.configuration.nativelyRuntime,
          session.configuration.cwd,
          output,
        );
      },
    }),
    vscode.commands.registerCommand('natively.hotReload', () =>
      reload(vscode.debug.activeDebugSession, 'manual').catch(report)),
    vscode.commands.registerCommand('natively.hotReload.withSave', () =>
      saveAndReload().catch(report)),
    vscode.commands.registerCommand('natively.hotRestart', () => {
      const session = vscode.debug.activeDebugSession;
      if (session?.type === type && session.configuration.nativelyMode === 'debug') {
        return session.customRequest('hotRestart', { reason: 'manual' }).catch(report);
      }
    }),
    vscode.workspace.onWillSaveTextDocument(({ document, reason }) => {
      if (isDartFile(document)) saveReasons.set(document, reason);
    }),
    vscode.workspace.onDidSaveTextDocument((document) => {
      const reason = saveReasons.get(document);
      saveReasons.delete(document);
      if (!sessions.size || !isDartFile(document)) return;

      void reloadAfterSave(document, reason).catch((error) => output.appendLine(`Hot reload: ${error.message}`));
    }),
    vscode.debug.onDidStartDebugSession((session) => {
      if (session.type === type) sessions.set(session.id, session);
    }),
    vscode.debug.onDidChangeActiveDebugSession((session) => {
      void vscode.commands.executeCommand('setContext', 'natively.debugBuild',
        session?.type === type && session.configuration.nativelyMode === 'debug');
    }),
    vscode.debug.onDidTerminateDebugSession((session) => {
      sessions.delete(session.id);
      clearTimeout(saveReloadTimers.get(session.id));
      saveReloadTimers.delete(session.id);
      const pending = pendingReloads.get(session.id);
      if (pending) pending.next = undefined;
    }),
    { dispose: () => saveReloadTimers.forEach(clearTimeout) },
  );
}

module.exports = { registerDebug };
