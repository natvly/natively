import 'dart:io';

import 'package:natively_cli/natively_cli.dart';

/// A synthetic toolchain for filesystem transaction tests, never platform evidence.
RuntimeManifest createRuntimeFixture(
  Directory source, {
  String flutterScript = '#!/bin/sh\nexit 0\n',
}) {
  source.createSync(recursive: true);
  void file(String path, String content) {
    final target = File('${source.path}/$path');
    target.parent.createSync(recursive: true);
    target.writeAsStringSync(content);
  }

  file('bin/flutter', flutterScript);
  file(
    'bin/cache/dart-sdk/bin/dart',
    '#!/bin/sh\necho "Dart SDK version: 3.15.0-37.0.dev (dev)"\n',
  );
  file('bin/cache/dart-sdk/version', '3.15.0-37.0.dev');
  file(
    'bin/cache/engine_stamp.json',
    '{"content_hash":"b62b9c7c4cbc13604b7b1dba48f9cd157e814671"}',
  );
  file('bin/cache/flutter_tools.snapshot', 'synthetic snapshot');
  for (final stamp in ['engine', 'engine-dart-sdk', 'android-sdk', 'ios-sdk']) {
    file('bin/cache/$stamp.stamp', 'b62b9c7c4cbc13604b7b1dba48f9cd157e814671');
  }
  for (final artifact in [
    'common/flutter_patched_sdk/platform_strong.dill',
    'common/flutter_patched_sdk/vm_outline_strong.dill',
    'darwin-x64/frontend_server_aot.dart.snapshot',
    'linux-x64/frontend_server_aot.dart.snapshot',
    for (final arch in ['arm', 'arm64', 'x64'])
      for (final mode in ['profile', 'release'])
        for (final host in ['darwin-x64', 'linux-x64'])
          'android-$arch-$mode/$host/gen_snapshot',
    for (final mode in ['ios', 'ios-profile', 'ios-release']) ...[
      '$mode/Flutter.xcframework/Info.plist',
      '$mode/Flutter.xcframework/ios-arm64/Flutter.framework/Flutter',
    ],
    'ios/Flutter.xcframework/ios-arm64_x86_64-simulator/Flutter.framework/Flutter',
  ]) {
    file('bin/cache/artifacts/engine/$artifact', 'synthetic artefact');
  }
  Process.runSync('chmod', [
    '+x',
    '${source.path}/bin/flutter',
    '${source.path}/bin/cache/dart-sdk/bin/dart',
  ]);
  file('.gitignore', 'bin/cache/\n');
  Process.runSync('git', ['init', source.path]);
  Process.runSync('git', ['add', '.'], workingDirectory: source.path);
  final commit = Process.runSync('git', [
    '-c',
    'user.name=Fixture',
    '-c',
    'user.email=fixture@example.invalid',
    'commit',
    '-m',
    'synthetic runtime',
  ], workingDirectory: source.path);
  if (commit.exitCode != 0) throw StateError('${commit.stderr}');
  final revision = Process.runSync('git', [
    'rev-parse',
    'HEAD',
  ], workingDirectory: source.path).stdout.toString().trim();
  return RuntimeManifest.fromJson({
    ...RuntimeManifest.canonical.toJson(),
    'toolingPatchDigest': null,
    'flutterZeroRevision': revision,
    'flutterZeroRemote': source.path,
  });
}
