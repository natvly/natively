import 'dart:convert';
import 'dart:io';
import 'common.dart';
import 'measurements.dart';
import 'recipes.dart';

Future<void> main() => entry(() async {
  final tmp = Directory.systemTemp.createTempSync('natively-evidence-test-');
  var checks = 0;
  Future<void> run(List<String> args, {bool fails = false}) async {
    final r = await Process.run(args.first, args.skip(1).toList());
    require(
      fails ? r.exitCode != 0 : r.exitCode == 0,
      '${args.join(' ')}: ${r.stdout} ${r.stderr}',
    );
    checks++;
  }

  final dart = Platform.resolvedExecutable;
  try {
    const base = 'docs/tasks/phase_15_ios_keyboard_motion_evidence';
    await run([
      dart,
      'tool/evidence/measurements.dart',
      'keyboard',
      '$base/public-mounted.log',
      '${tmp.path}/keyboard.json',
    ]);
    final a = File(
      '${tmp.path}/keyboard.json.jsonl',
    ).readAsLinesSync().map(jsonDecode).toList();
    final b = File(
      '$base/trace.jsonl',
    ).readAsLinesSync().map(jsonDecode).toList();
    require(jsonEqual(a, b), 'Archived keyboard trace changed');
    checks++;
    await run([
      dart,
      'tool/evidence/measurements.dart',
      'scaffold',
      'docs/tasks/phase_15_scaffold_keyboard_policy_evidence',
      '${tmp.path}/scaffold.json',
    ]);
    require(
      (readJson('${tmp.path}/scaffold.json')
              as Map<String, dynamic>)['cases'] ==
          8,
      'Missing scaffold cases',
    );
    checks++;
    try {
      validateScaffold({});
      throw StateError('Invalid scaffold accepted');
    } catch (e) {
      require(
        !e.toString().contains('Invalid scaffold accepted'),
        'Validation bypass',
      );
      checks++;
    }
    final contrast = '${tmp.path}/contrast.json';
    writeJson(contrast, {
      'pairs': [
        {
          'foreground': [0, 0, 0],
          'surface': [255, 255, 255],
        },
      ],
    });
    await run([
      'swift',
      'tool/evidence/images.swift',
      'contrast',
      contrast,
      '${tmp.path}/contrast-out.json',
    ]);
    near(
      ((readJson('${tmp.path}/contrast-out.json') as List).first
              as Map<String, dynamic>)['contrast']
          as num,
      21,
    );
    checks++;
    final ppm = File('${tmp.path}/pixels.ppm');
    ppm.writeAsStringSync(
      'P3\n2 2\n255\n255 0 0 0 255 0\n0 0 255 255 255 255\n',
    );
    await run([
      'ffmpeg',
      '-v',
      'error',
      '-y',
      '-i',
      ppm.path,
      '${tmp.path}/pixels.png',
    ]);
    writeJson('${tmp.path}/sheet.json', {
      'width': 40,
      'height': 40,
      'cells': [
        {
          'image': '${tmp.path}/pixels.png',
          'box': [0, 0, 40, 40],
          'label': '',
        },
      ],
    });
    await run([
      'swift',
      'tool/evidence/images.swift',
      'sheet',
      '${tmp.path}/sheet.json',
      '${tmp.path}/sheet.png',
    ]);
    require(File('${tmp.path}/sheet.png').lengthSync() > 0, 'Empty sheet');
    checks++;
    await run([
      dart,
      'tool/evidence/video.dart',
      'spine',
      '${tmp.path}/missing.mp4',
      '${tmp.path}/missing.json',
    ], fails: true);
    for (final code in [0, 3]) {
      final config = '${tmp.path}/capture-$code.json';
      writeJson(config, {
        'output': '${tmp.path}/capture-$code',
        'test': ['/bin/sh', '-c', 'echo READY; exit $code'],
        'requiredPatterns': ['READY'],
      });
      await run([dart, 'tool/evidence/capture.dart', config], fails: code != 0);
    }
    writeJson('${tmp.path}/missing-marker.json', {
      'output': '${tmp.path}/missing-marker',
      'test': ['/bin/echo', 'done'],
      'requiredPatterns': ['SUCCESS'],
    });
    await run([
      dart,
      'tool/evidence/capture.dart',
      '${tmp.path}/missing-marker.json',
    ], fails: true);
    writeJson('${tmp.path}/missing-file.json', {
      'output': '${tmp.path}/missing-file',
      'test': ['/bin/echo', 'done'],
      'requiredFiles': ['${tmp.path}/does-not-exist'],
    });
    await run([
      dart,
      'tool/evidence/capture.dart',
      '${tmp.path}/missing-file.json',
    ], fails: true);
    writeJson('${tmp.path}/failed-background.json', {
      'output': '${tmp.path}/failed-background',
      'background': [
        {
          'command': ['/bin/sh', '-c', 'exit 3'],
          'log': 'background.log',
        },
      ],
      'test': ['/bin/sleep', '1'],
    });
    await run([
      dart,
      'tool/evidence/capture.dart',
      '${tmp.path}/failed-background.json',
    ], fails: true);
    final config = recipe('foreground', {
      'device': 'EXPLICIT-SIM',
      'output': '/tmp/output',
      'project': 'Control.xcodeproj',
      'scheme': 'Control',
      'derivedData': '/tmp/derived',
    });
    require(
      (config['triggers'] as List).length == 3,
      'Foreground marker coverage',
    );
    checks++;
    await run([
      dart,
      'tool/evidence/audit.dart',
      '${tmp.path}/does-not-exist',
      '${tmp.path}/audit.json',
    ], fails: true);
    final packageConfig = '${tmp.path}/package.json';
    final sourceLog = '${tmp.path}/source.log';
    File(sourceLog).writeAsStringSync('noise\nPASS retained\nFAIL expected\n');
    writeJson(packageConfig, {
      'output': '${tmp.path}/packaged',
      'copies': [
        {'source': sourceLog, 'name': 'full.log'},
      ],
      'excerpts': [
        {
          'source': sourceLog,
          'name': 'excerpt.log',
          'patterns': ['PASS|FAIL'],
          'tail': 1,
        },
      ],
    });
    await run([dart, 'tool/evidence/package.dart', packageConfig]);
    require(
      File('${tmp.path}/packaged/excerpt.log').readAsStringSync() ==
          'FAIL expected\n',
      'Log extraction changed',
    );
    checks++;
    await run([dart, 'tool/evidence/package.dart', packageConfig], fails: true);
    stdout.writeln(
      'PASS: $checks checks; archived measurement parity, native images and failure propagation. No device operations.',
    );
  } finally {
    tmp.deleteSync(recursive: true);
  }
});
