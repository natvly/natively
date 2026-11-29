const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const os = require('node:os');
const path = require('node:path');
const test = require('node:test');
const extension = require('../package.json');
const { launchProfiles, launchModeArguments, profilesForApp, resolveLaunchTarget } = require('../src/launch-target');
const { findApp } = require('../src/project');

async function repository(t) {
  const workspace = await fs.mkdtemp(path.join(os.tmpdir(), 'natively-launch-test-'));
  t.after(() => fs.rm(workspace, { recursive: true }));
  const app = path.join(workspace, 'examples', 'chat');
  await fs.mkdir(path.join(app, 'lib'), { recursive: true });
  await fs.writeFile(path.join(app, 'pubspec.yaml'), 'name: chat\ndependencies:\n  natively:\n    path: ../../packages/natively\n');
  const program = path.join(app, 'lib', 'main.dart');
  return { workspace, app, program };
}

test('finds apps with a path dependency and launches with no profile', async (t) => {
  const { workspace, app, program } = await repository(t);
  assert.equal(await findApp(program, workspace), app);
  assert.deepEqual(await resolveLaunchTarget(workspace, {}, app), { cwd: app, program });
  assert.deepEqual(await resolveLaunchTarget(app, {}), { cwd: app, program });
});

test('does not claim Dart files from a separate package inside a Natively app', async (t) => {
  const { workspace, app } = await repository(t);
  const peer = path.join(app, 'peer');
  await fs.mkdir(peer);
  await fs.writeFile(path.join(peer, 'pubspec.yaml'), 'name: flutter_peer\ndependencies:\n  flutter:\n    sdk: flutter\n');

  assert.equal(await findApp(path.join(peer, 'lib', 'main.dart'), workspace), undefined);
});

test('a generated SDK asset package is not the app launched by its workspace profile', async (t) => {
  const { app, program } = await repository(t);
  const sdk = path.join(app, 'natively_sdk', 'packages', 'natively_widgets');
  await fs.mkdir(path.join(sdk, 'lib'), { recursive: true });
  await fs.writeFile(path.join(sdk, 'pubspec.yaml'),
    'name: natively_widgets\nnatively:\n  assets:\n    - assets/NOTICE.md\n');
  const source = path.join(sdk, 'lib', 'natively_widgets.dart');
  await fs.writeFile(source, '');

  const active = await findApp(source, app);
  assert.equal(active, undefined);
  assert.deepEqual(await resolveLaunchTarget(app, {}, active), { cwd: app, program });
});

test('generates three app-named configurations with only the required launch fields', async (t) => {
  const { workspace, app } = await repository(t);
  const common = { type: 'natively', request: 'launch' };
  const expected = [
    { ...common, name: 'chat' },
    { ...common, name: 'chat (profile mode)', nativelyMode: 'profile' },
    { ...common, name: 'chat (release mode)', nativelyMode: 'release' },
  ];
  assert.deepEqual(launchProfiles(app, app), expected);
  assert.deepEqual(launchProfiles(workspace, app), expected.map((config) => ({
    ...config, cwd: 'examples/chat',
  })));
});

test('maps build modes to runner arguments and preserves custom arguments', () => {
  assert.deepEqual(launchModeArguments({}), { mode: 'debug', toolArgs: [] });
  assert.deepEqual(launchModeArguments({ nativelyMode: 'profile', toolArgs: ['--verbose'] }), {
    mode: 'profile', toolArgs: ['--profile', '--verbose'],
  });
  assert.deepEqual(launchModeArguments({ nativelyMode: 'release', toolArgs: ['--release'] }), {
    mode: 'release', toolArgs: ['--release'],
  });
  assert.deepEqual(launchModeArguments({ toolArgs: ['--verbose', '--release'] }), {
    mode: 'release', toolArgs: ['--verbose', '--release'],
  });
  assert.throws(() => launchModeArguments({ toolArgs: ['--profile', '--release'] }), /single launch mode/);
  assert.throws(() => launchModeArguments({ nativelyMode: 'debug', toolArgs: ['--profile'] }), /single launch mode/);
  assert.throws(() => launchModeArguments({ nativelyMode: 'other' }), /must be debug, profile, or release/);
});

test('advertises the same modes in the launch schema and configuration snippets', () => {
  const debuggerContribution = extension.contributes.debuggers[0];
  const profiles = launchProfiles('/app', '/app');
  const snippets = debuggerContribution.configurationSnippets;

  assert.equal(debuggerContribution.label, 'Dart & Natively');
  assert.equal(debuggerContribution.type, 'natively');
  assert.ok(extension.activationEvents.includes('onDebugInitialConfigurations'));
  assert.deepEqual(debuggerContribution.configurationAttributes.launch.properties.nativelyMode.enum,
    ['debug', 'profile', 'release']);
  assert.deepEqual(snippets.map(({ body }) => ({ ...body, name: body.name.replace('${1:app}', 'app') })),
    profiles);
});

test('resolves a nested entry point with an omitted or workspace cwd', async (t) => {
  const { workspace, app, program } = await repository(t);
  assert.deepEqual(await resolveLaunchTarget(workspace, { cwd: 'examples/chat' }), { cwd: app, program });
  assert.deepEqual(await resolveLaunchTarget(workspace, { program }), { cwd: app, program });
  assert.deepEqual(await resolveLaunchTarget(workspace, { cwd: workspace, program }), { cwd: app, program });
});

test('uses the active nested app for an inherited workspace template', async (t) => {
  const { workspace, app, program } = await repository(t);
  const template = { cwd: workspace, program: path.join(workspace, 'lib', 'main.dart') };
  assert.deepEqual(await resolveLaunchTarget(workspace, template, app), { cwd: app, program });
  await fs.writeFile(path.join(workspace, 'pubspec.yaml'), 'name: root_app\nnatively:\n');
  await fs.mkdir(path.join(workspace, 'lib'));
  await fs.writeFile(template.program, '');
  assert.deepEqual(await resolveLaunchTarget(workspace, template, app), template);
});

test('selects scoped Natively profiles, preserving flags, ahead of the inherited template', async (t) => {
  const { workspace, app } = await repository(t);
  const configurations = [
    { name: 'Flutter', type: 'dart', request: 'launch', cwd: app },
    { type: 'natively', request: 'launch', name: 'Natively',
      cwd: '${workspaceFolder}', program: '${workspaceFolder}/lib/main.dart' },
    { name: 'Other app', type: 'natively', request: 'launch', program: '${workspaceFolder}/examples/counter/lib/main.dart' },
    { name: 'Chat debug', type: 'natively', request: 'launch', cwd: '${workspaceFolder:Repository}/examples/chat',
      program: 'lib/alternate.dart', toolArgs: ['--verbose'], args: ['sample'] },
  ];
  assert.deepEqual(await profilesForApp(configurations, workspace, app, 'Repository'), [{
    ...configurations[3], cwd: app, program: path.join(app, 'lib', 'alternate.dart'),
  }]);
});

test('keeps the generated workspace-app profiles alongside a custom profile', async (t) => {
  const { app, program } = await repository(t);
  const configurations = [
    ...launchProfiles(app, app),
    { name: 'Custom debug', type: 'natively', request: 'launch', program: 'lib/main.dart', toolArgs: ['--verbose'] },
  ];
  assert.deepEqual(await profilesForApp(configurations, app, app, 'chat'),
    configurations.map((config) => ({ ...config, cwd: app, program })));
});

test('does not route an explicit profile to a different app', async (t) => {
  const { workspace, app, program } = await repository(t);
  await fs.writeFile(path.join(workspace, 'pubspec.yaml'), 'name: root_app\nnatively:\n');
  await fs.mkdir(path.join(workspace, 'lib'));
  await fs.writeFile(path.join(workspace, 'lib', 'main.dart'), '');
  assert.deepEqual(await resolveLaunchTarget(workspace, {}, app), {
    cwd: workspace, program: path.join(workspace, 'lib', 'main.dart'),
  });
  await assert.rejects(resolveLaunchTarget(workspace, { cwd: workspace, program }), /different Natively apps/);
  await assert.rejects(resolveLaunchTarget(workspace, {
    cwd: app, program: '/tmp/outside-example/main.dart',
  }), /inside a Natively app/);
});
