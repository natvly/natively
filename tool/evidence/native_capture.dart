import 'dart:io';
import 'common.dart';

/// Explicit native capture operations used by capture.dart recipes. No implicit
/// device discovery: the caller must supply the authorized target identifier.
Future<void> main(List<String> args) => entry(() async {
  require(
    args.length == 2,
    'Usage: dart tool/evidence/native_capture.dart trace|collect CONFIG.json',
  );
  final c = readJson(args[1]) as Map<String, dynamic>;
  final device = c['device'] as String;
  final out = c['output'] as String;
  final bundle = c['bundle'] as String;
  Directory(out).createSync(recursive: true);
  if (args[0] == 'trace') {
    require(
      c['physical'] == true,
      'Physical tracing requires explicit physical:true',
    );
    for (final kind in ['apps', 'processes']) {
      await command([
        'xcrun',
        'devicectl',
        'device',
        'info',
        kind,
        '--device',
        device,
        '--json-output',
        '$out/$kind.json',
      ]);
    }
    final appDocument = readJson('$out/apps.json') as Map<String, dynamic>;
    final appResult = appDocument['result'] as Map<String, dynamic>;
    final apps = (appResult['apps'] as List).cast<Map<String, dynamic>>();
    final app = apps.singleWhere((a) => a['bundleIdentifier'] == bundle);
    final processDocument =
        readJson('$out/processes.json') as Map<String, dynamic>;
    final processResult = processDocument['result'] as Map<String, dynamic>;
    final processes = (processResult['runningProcesses'] as List)
        .cast<Map<String, dynamic>>();
    final process = processes.singleWhere(
      (p) =>
          (p['executable'] as String? ?? '').startsWith(app['url'] as String),
    );
    final pid = process['processIdentifier'];
    writeJson('$out/attach.json', {
      'pid': pid,
      'epoch': DateTime.now().millisecondsSinceEpoch / 1000,
    });
    await command([
      'xcrun',
      'xctrace',
      'record',
      '--template',
      'Animation Hitches',
      '--device',
      device,
      '--attach',
      '$pid',
      '--time-limit',
      '38s',
      '--output',
      '$out/hitches.trace',
      '--no-prompt',
    ]);
    require(
      Directory('$out/hitches.trace').existsSync() &&
          Directory('$out/hitches.trace')
              .listSync(recursive: true)
              .whereType<File>()
              .any((f) => f.lengthSync() > 0),
      'Missing recorded trace',
    );
  } else {
    require(args[0] == 'collect', 'Unknown operation');
    final files = (c['files'] as List).cast<String>();
    require(files.isNotEmpty, 'No required files');
    for (final file in files) {
      require(
        !file.contains('..') && !file.startsWith('/'),
        'Invalid relative file',
      );
      require(
        !File('$out/$file').existsSync(),
        'Refusing to overwrite capture $file',
      );
      File('$out/$file').parent.createSync(recursive: true);
      if (c['physical'] == true) {
        await command([
          'xcrun',
          'devicectl',
          'device',
          'copy',
          'from',
          '--device',
          device,
          '--domain-type',
          'appDataContainer',
          '--domain-identifier',
          bundle,
          '--source',
          'Documents/$file',
          '--destination',
          '$out/$file',
        ]);
      } else {
        final root = (await command([
          'xcrun',
          'simctl',
          'get_app_container',
          device,
          bundle,
          'data',
        ])).stdout.toString().trim();
        File('$root/Documents/$file').copySync('$out/$file');
      }
      require(File('$out/$file').lengthSync() > 0, 'Empty capture $file');
    }
  }
});
