import 'dart:io';

import 'android.dart' as android;
import 'capture.dart';
import 'common.dart';
import 'recipes.dart';

/// Shared transport/capture checks, not historical feature acceptance.
Future<void> main(List<String> args) => entry(() async {
  require(
    args.length == 3,
    'Usage: device_smoke.dart simulator|android TARGET NEW_OUTPUT',
  );
  final mode = args[0], target = args[1], out = args[2];
  require(!Directory(out).existsSync(), 'Output must not exist');
  Directory(out).createSync(recursive: true);
  final dart = Platform.resolvedExecutable;
  if (mode == 'simulator') {
    require(target != 'booted', 'Select one simulator explicitly');
    final prior = (await command([
      'xcrun',
      'simctl',
      'ui',
      target,
      'appearance',
    ])).stdout.toString().trim();
    final emitter = File('$out/markers.dart')
      ..writeAsStringSync('''
import 'dart:io';
Future<void> main() async {
  stdout.writeln('RANGE_READY');
  await Future<void>.delayed(const Duration(seconds: 2));
  stdout.writeln('FG_THEME dark');
  await Future<void>.delayed(const Duration(seconds: 2));
  stdout.writeln('FG_CAPTURE dark');
  stdout.writeln('FG_PRESS dark');
  await Future<void>.delayed(const Duration(seconds: 3));
  stdout.writeln('PASS shared capture');
}
''');
    final config = recipe('foreground', {
      'device': target,
      'output': '$out/capture',
      'project': 'unused',
      'scheme': 'unused',
      'derivedData': 'unused',
    });
    config['test'] = [dart, emitter.path];
    config['background'] = [
      {
        'command': [
          'xcrun',
          'simctl',
          'io',
          target,
          'recordVideo',
          '--codec=h264',
          '$out/screen.mp4',
        ],
        'log': 'video.log',
      },
      {
        'command': [
          'xcrun',
          'simctl',
          'spawn',
          target,
          'log',
          'stream',
          '--style',
          'compact',
          '--predicate',
          'process == "SpringBoard"',
        ],
        'log': 'runtime.log',
      },
    ];
    config['cleanup'] = [
      ['xcrun', 'simctl', 'ui', target, 'appearance', prior],
    ];
    config['requiredFiles'] = [
      '$out/screen.mp4',
      '$out/capture/dark.png',
      '$out/capture/dark-pressed.png',
    ];
    config['requiredPatterns'] = ['PASS shared capture'];
    writeJson('$out/capture.json', config);
    await capture(config);
    await command([
      executable('ffprobe'),
      '-v',
      'error',
      '-show_streams',
      '$out/screen.mp4',
    ]);
    require(
      (await command([
            'xcrun',
            'simctl',
            'ui',
            target,
            'appearance',
          ])).stdout.toString().trim() ==
          prior,
      'Appearance not restored',
    );
  } else {
    require(mode == 'android', 'Unknown mode');
    final a = android.Android(target, '$out/input');
    // The smoke target must be an idle emulator; caller restores Home afterward.
    try {
      await a.run([
        'shell',
        'am',
        'start',
        '-W',
        '-a',
        'android.settings.SETTINGS',
      ]);
      await a.shot('settings');
      final tree = await a.tree();
      final searches = tree
          .where(
            (n) =>
                (n['content-desc'] ?? '').toLowerCase().contains('search') ||
                (n['text'] ?? '').toLowerCase().contains('search settings'),
          )
          .toList();
      require(searches.isNotEmpty, 'No native Settings search target');
      await a.tapNode(searches.first);
      await a.query('display');
      await a.shot('typed');
      final remote =
          '/sdcard/natively-tooling-smoke-${DateTime.now().microsecondsSinceEpoch}.mp4';
      try {
        await capture({
          'output': '$out/capture',
          'background': [
            {
              'command': [
                dart,
                'tool/evidence/android_record.dart',
                target,
                remote,
              ],
              'log': 'video.log',
            },
          ],
          'test': ['/bin/sleep', '4'],
          'after': [
            [
              executable('adb'),
              '-s',
              target,
              'pull',
              remote,
              '$out/screen.mp4',
            ],
          ],
          'requiredFiles': ['$out/screen.mp4'],
        });
        await command([
          executable('ffprobe'),
          '-v',
          'error',
          '-show_streams',
          '$out/screen.mp4',
        ]);
      } finally {
        await a.run(['shell', 'rm', '-f', remote]);
      }
    } finally {
      await a.key('3');
    }
  }
  stdout.writeln(
    'PASS: $mode shared capture/input; no historical feature acceptance claimed',
  );
});
