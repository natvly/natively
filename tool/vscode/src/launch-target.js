const path = require('node:path');
const { findApp, includesPath } = require('./project');

const type = 'natively';
const defaultEntry = 'lib/main.dart';
const workspaceVariable = '${workspaceFolder}';

function launchProfiles(workspace, app) {
  const name = app ? path.basename(app) : 'Natively';
  const cwd = workspace && app ? path.relative(workspace, app).split(path.sep).join('/') : '';
  const debug = { name, request: 'launch', type, ...(cwd && { cwd }) };

  return [
    debug,
    { ...debug, name: `${name} (profile mode)`, nativelyMode: 'profile' },
    { ...debug, name: `${name} (release mode)`, nativelyMode: 'release' },
  ];
}

function launchModeArguments(configuration) {
  const toolArgs = configuration.toolArgs || [];
  const modeFlags = { debug: '--debug', profile: '--profile', release: '--release' };
  const flagModes = Object.keys(modeFlags).filter((mode) => toolArgs.includes(modeFlags[mode]));
  const mode = configuration.nativelyMode ?? flagModes[0] ?? 'debug';

  if (!Object.hasOwn(modeFlags, mode)) {
    throw new Error('nativelyMode must be debug, profile, or release.');
  }
  if (flagModes.some((flagMode) => flagMode !== mode)) {
    throw new Error('Use a single launch mode in nativelyMode and toolArgs.');
  }

  const args = mode !== 'debug' && !flagModes.length ? [modeFlags[mode], ...toolArgs] : toolArgs;
  return { mode, toolArgs: args };
}

async function resolveLaunchTarget(workspace, configuration, activeApp) {
  const { cwd, program } = configuration;
  const base = workspace || (cwd && path.isAbsolute(cwd) ? cwd : path.parse(program || '').root);
  if (!base) throw new Error('Open the Natively app folder before debugging.');

  const directory = cwd ? path.resolve(base, cwd) : undefined;
  const target = program ? path.resolve(directory || base, program) : undefined;
  const workspaceDefault = path.join(base, defaultEntry);
  const directoryApp = directory && await findApp(path.join(directory, defaultEntry), directory) === directory
    ? directory : undefined;
  const workspaceApp = await findApp(workspaceDefault, base) === base ? base : undefined;

  // Older generated profiles use the workspace entry point even when the
  // workspace is a repository containing several apps.
  const inheritedTemplate = target === workspaceDefault && (!directory || directory === base) && !workspaceApp;
  if (target && !inheritedTemplate) {
    const app = await findApp(target, directoryApp && includesPath(directoryApp, target) ? directoryApp : base);
    if (!app) throw new Error('The Dart entry point must be inside a Natively app.');
    if (directoryApp && directoryApp !== app) {
      throw new Error('The launch working directory and Dart entry point identify different Natively apps.');
    }
    return { cwd: app, program: target };
  }

  if (directory && directory !== base && !directoryApp) {
    throw new Error('The launch working directory must be a Natively app.');
  }
  const app = directoryApp || workspaceApp || (activeApp && includesPath(base, activeApp) ? activeApp : undefined);
  if (!app) throw new Error('Open a Dart file inside the Natively app or set its entry point in the launch profile.');
  return { cwd: app, program: path.join(app, defaultEntry) };
}

async function profilesForApp(configurations, workspace, activeApp, workspaceName) {
  const matching = [];
  const inherited = [];
  const expand = (value) => typeof value === 'string'
    ? value.replaceAll(workspaceVariable, workspace).replaceAll(`\${workspaceFolder:${workspaceName}}`, workspace)
    : undefined;
  for (const config of configurations) {
    if (config?.type !== type || config.request !== 'launch') continue;
    const cwd = expand(config.cwd);
    const program = expand(config.program);
    if (cwd?.includes('${') || program?.includes('${')) continue;

    try {
      const target = await resolveLaunchTarget(workspace, { cwd, program }, activeApp);
      if (target.cwd !== activeApp) continue;
      const resolved = { ...config, ...target };
      const ownsDirectory = cwd && path.resolve(workspace, cwd) === activeApp;
      const ownsProgram = program && includesPath(activeApp, path.resolve(cwd ? path.resolve(workspace, cwd) : workspace, program));
      (activeApp === workspace || ownsDirectory || ownsProgram ? matching : inherited).push(resolved);
    } catch {
      // Profiles for other targets remain selectable from Run and Debug.
    }
  }
  return matching.length ? matching : inherited;
}

module.exports = { type, launchProfiles, launchModeArguments, profilesForApp, resolveLaunchTarget };
