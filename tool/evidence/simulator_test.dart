import 'dart:io';

import 'capture.dart';
import 'common.dart';
import 'recipes.dart';

/// Reuses the existing project registration in a disposable copy, never edits it.
Future<void> main(List<String> args) => entry(() async {
  require(
    args.length == 2 && args[0] != 'booted' && !Directory(args[1]).existsSync(),
    'Usage: simulator_test.dart EXPLICIT_SIMULATOR NEW_OUTPUT',
  );
  final device = args[0], out = Directory(args[1]).absolute.path;
  final prior = (await command([
    'xcrun',
    'simctl',
    'ui',
    device,
    'appearance',
  ])).stdout.toString().trim();
  final project = Directory('$out/fixture')..createSync(recursive: true);
  final original = Directory(
    'tool/ios_navigation_control/Control.xcodeproj',
  ).absolute;
  for (final source in original.listSync(recursive: true).whereType<File>()) {
    final target = File(
      '${project.path}/Control.xcodeproj/${source.path.substring(original.path.length + 1)}',
    );
    target.parent.createSync(recursive: true);
    source.copySync(target.path);
  }
  for (final name in ['AppDelegate.swift', 'ControlTests.swift']) {
    File('tool/evidence/fixtures/$name').copySync('${project.path}/$name');
  }
  final params = {
    'device': device,
    'output': '$out/capture',
    'project': '${project.path}/Control.xcodeproj',
    'scheme': 'Control',
    'derivedData': '$out/build',
    'test': 'ControlTests/ControlTests/testToolingInput',
    'driver': ['/usr/bin/true'],
  };
  final config = recipe('button', params);
  (config['triggers'] as List).addAll(
    recipe('foreground', params)['triggers'] as List,
  );
  config['requiredPatterns'] = [
    'PASS native tooling input',
    'Executed 1 test',
    r'\*\* TEST SUCCEEDED \*\*',
  ];
  config['timeoutSeconds'] = 240;
  config['cleanup'] = [
    ['xcrun', 'simctl', 'ui', device, 'appearance', prior],
  ];
  config['after'] = [
    [
      Platform.resolvedExecutable,
      'tool/evidence/native_capture.dart',
      'collect',
      '$out/collection.json',
    ],
  ];
  writeJson('$out/collection.json', {
    'device': device,
    'output': '$out/collected',
    'bundle': 'com.natively.uikitcontrol',
    'files': ['tooling-input.txt'],
  });
  config['requiredFiles'] = [
    '$out/capture/screen.mp4',
    '$out/capture/native-input.png',
    '$out/capture/native-input-pressed.png',
    '$out/collected/tooling-input.txt',
  ];
  writeJson('$out/capture.json', config);
  await capture(config);
  require(
    File('$out/collected/tooling-input.txt').readAsStringSync() == 'count=1\n',
    'Native input publication did not match',
  );
  await command([
    executable('ffprobe'),
    '-v',
    'error',
    '-show_streams',
    '$out/capture/screen.mp4',
  ]);
  stdout.writeln(
    'PASS: Xcode test, real native tap/text, ready-triggered recorder/driver, theme screenshots, app-container collection and restoration',
  );
});
