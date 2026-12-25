import 'dart:io';

import '../../packages/natively_cli/bin/install.dart' as installer;

/// Tests an archived Windows SDK with an Android device or in build-only CI.
/// The loopback server exercises the release download and checksum path.
Future<void> main(List<String> args) => acceptWindows(args);

Future<void> acceptWindows(
  List<String> args, {
  Map<String, String> environment = const {},
}) async {
  if (!Platform.isWindows || args.length != 2) {
    throw ArgumentError(
      'On Windows, run dart tool/distribution/accept_windows.dart '
      '<Windows SDK archive directory> <connected Android serial or --build-only>',
    );
  }

  final assets = Directory(args[0]).absolute;
  final device = args[1];
  if (!RegExp(r'^[a-zA-Z0-9_.:-]+$').hasMatch(device)) {
    throw ArgumentError('Invalid Android serial.');
  }
  const applicationId = 'dev.natively.windows.acceptance.helloandroid';
  final buildOnly = device == '--build-only';
  if (!buildOnly) {
    final connected = await Process.run('adb.exe', ['-s', device, 'get-state']);
    if (connected.exitCode != 0 ||
        connected.stdout.toString().trim() != 'device') {
      throw StateError(
        'Android device $device is unavailable. Check adb devices.',
      );
    }
    final existing = await Process.run('adb.exe', [
      '-s',
      device,
      'shell',
      'pm',
      'path',
      applicationId,
    ]);
    if (existing.stdout.toString().contains('package:')) {
      throw StateError(
        'An existing app uses the acceptance ID $applicationId.',
      );
    }
  }
  const archive = 'natively-sdk-windows.zip';
  final artifact = File('${assets.path}/$archive');
  final checksum = File('${artifact.path}.sha256').readAsBytesSync();
  final temp = Directory.systemTemp.createTempSync('Natively Windows ');
  final sdk = Directory('${temp.path}/installed SDK');
  final app = Directory('${temp.path}/Hello Android');
  final pathVariable = Platform.environment.keys.firstWhere(
    (key) => key.toUpperCase() == 'PATH',
    orElse: () => 'Path',
  );
  final runtimeEnvironment = {
    'NATIVELY_HOME': '${temp.path}/runtime',
    pathVariable:
        '${sdk.path}\\bin;${Platform.environment[pathVariable] ?? ''}',
  };
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  var corruptChecksum = false;
  server.listen((request) async {
    switch (request.uri.path) {
      case '/$archive':
        await request.response.addStream(artifact.openRead());
      case '/$archive.sha256':
        request.response.add(
          corruptChecksum ? '0'.padRight(64, '0').codeUnits : checksum,
        );
      default:
        request.response.statusCode = HttpStatus.notFound;
    }
    await request.response.close();
  });

  Future<void> run(
    String executable,
    List<String> arguments, {
    required Directory directory,
  }) async {
    final process = await Process.start(
      executable,
      arguments,
      workingDirectory: directory.path,
      environment: {
        ...runtimeEnvironment,
        if (arguments.first == 'create') ...environment,
      },
      runInShell: executable.toLowerCase().endsWith('.bat'),
      mode: ProcessStartMode.inheritStdio,
    );
    final status = await process.exitCode;
    if (status != 0) {
      throw StateError(
        '$executable ${arguments.join(' ')} exited with $status.',
      );
    }
  }

  var passed = false;
  try {
    final channel = Uri.parse('http://127.0.0.1:${server.port}/');
    await installer.install(sdk, channel);
    final pointer = File('${sdk.path}/current.txt');
    final selected = pointer.readAsStringSync();
    await installer.install(sdk, channel);
    if (pointer.readAsStringSync() != selected) {
      throw StateError(
        'Installing the same SDK changed the active generation.',
      );
    }

    corruptChecksum = true;
    try {
      await installer.install(sdk, channel);
      throw StateError('An SDK with the wrong checksum was accepted.');
    } on StateError catch (error) {
      if (error.message != 'SDK checksum mismatch.') rethrow;
    }
    if (pointer.readAsStringSync() != selected) {
      throw StateError('The failed install displaced the working SDK.');
    }

    final launcher = '${sdk.path}\\bin\\natively.bat';
    const cli = 'natively.bat';
    final smoke = Platform.script
        .resolve('../smoke_launch_generated.dart')
        .toFilePath();
    await run(cli, ['--version'], directory: temp);
    await run(cli, [
      'create',
      'Hello Android',
      '--org',
      'dev.natively.windows.acceptance',
    ], directory: temp);
    await run(cli, ['runtime', 'repair'], directory: app);
    await run(cli, ['runtime', 'verify'], directory: app);
    if (environment.containsKey('PUB_CACHE')) {
      // The managed compiler double-decodes the loopback registry port.
      // Use the same cache layout as a regular pub.dev install.
      final hosted = Directory(
        '${environment['PUB_CACHE']}/hosted',
      ).listSync().whereType<Directory>().single;
      final alias = Link('${temp.path}/pub.dev')..createSync(hosted.path);
      final config = File('${app.path}/.dart_tool/package_config.json');
      config.writeAsStringSync(
        config.readAsStringSync().replaceAll(
          hosted.uri.toString(),
          '${alias.uri}/',
        ),
      );
    }
    if (buildOnly) {
      await run(cli, ['build', 'apk', '--debug', '--no-pub'], directory: app);
    } else {
      await run(Platform.resolvedExecutable, [
        smoke,
        '--app',
        app.path,
        '--cli',
        launcher,
        '--device',
        device,
      ], directory: temp);
    }
    await run(cli, [
      'build',
      'apk',
      '--release',
      if (buildOnly) '--no-pub',
    ], directory: app);
    if (!buildOnly) {
      await run(Platform.resolvedExecutable, [
        smoke,
        '--android-release-apk',
        '${app.path}/build/app/outputs/flutter-apk/app-release.apk',
        '--device',
        device,
        '--activity',
        '$applicationId/.MainActivity',
        '--expect-text',
        'Count: 0',
      ], directory: temp);
    }
    passed = true;
    stdout.writeln('Windows Android SDK acceptance passed.');
  } finally {
    await server.close(force: true);
    if (!buildOnly) {
      final removed = await Process.run('adb.exe', [
        '-s',
        device,
        'uninstall',
        applicationId,
      ]);
      if (passed && removed.exitCode != 0) {
        stderr.writeln(
          'Unable to uninstall $applicationId after verification.',
        );
      }
    }
    if (passed) {
      temp.deleteSync(recursive: true);
    } else {
      stderr.writeln('Windows acceptance files retained in ${temp.path}');
    }
  }
}
