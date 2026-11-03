import 'dart:io';
import 'common.dart';

/// Emits reviewable capture commands; generation never operates a device.
Map<String, Object?> recipe(String kind, Map<String, dynamic> p) {
  String get(String key) {
    final value = p[key];
    require(value is String && value.isNotEmpty, 'Missing $key');
    return value as String;
  }

  final out = get('output'), device = get('device');
  if (kind == 'android') {
    require(device.startsWith('emulator-'), 'Android recipe requires emulator');
    final theme = get('theme');
    require(theme == 'light' || theme == 'dark', 'Invalid theme');
    final adb = [executable('adb'), '-s', device];
    final remote =
        '/sdcard/natively-evidence-${DateTime.now().microsecondsSinceEpoch}.mp4';
    return {
      'output': out,
      'before': [
        [
          ...adb,
          'shell',
          'cmd',
          'uimode',
          'night',
          theme == 'dark' ? 'yes' : 'no',
        ],
        [
          ...adb,
          'shell',
          'am',
          'start',
          '-n',
          'com.natively.acceptance.searchacceptance/.SearchOptionsActivity',
          '--es',
          'mode',
          'field',
        ],
      ],
      'background': [
        {
          'command': [
            Platform.resolvedExecutable,
            'tool/evidence/android_record.dart',
            device,
            remote,
          ],
          'log': 'video.log',
        },
      ],
      'test': [
        ...adb,
        'shell',
        'am',
        'instrument',
        '-w',
        '-e',
        'class',
        'com.natively.android.SearchOptionsProbeTest',
        'com.natively.acceptance.searchacceptance.test/androidx.test.runner.AndroidJUnitRunner',
      ],
      'requiredPatterns': [r'OK \(\d+ tests?\)'],
      'forbiddenPatterns': ['FAILURES!!!', 'INSTRUMENTATION_FAILED'],
      'after': [
        [...adb, 'pull', remote, '$out/screen.mp4'],
        [
          ...adb,
          'pull',
          '/sdcard/Android/data/com.natively.acceptance.searchacceptance/files/.',
          '$out/captures',
        ],
        [...adb, 'shell', 'rm', '-f', remote],
      ],
      'requiredFiles': ['$out/screen.mp4'],
    };
  }
  final project = get('project'), scheme = get('scheme');

  final test = <String>[
    'xcodebuild',
    p['buildAction'] as String? ?? 'test',
    '-project',
    project,
    '-scheme',
    scheme,
    if (p['configuration'] != null) ...['-configuration', get('configuration')],
    '-destination',
    p['physical'] == true ? 'id=$device' : 'platform=iOS Simulator,id=$device',
    '-derivedDataPath',
    get('derivedData'),
    '-parallel-testing-enabled',
    'NO',
    '-resultBundlePath',
    '$out/test.xcresult',
    if (p['test'] != null) '-only-testing:${get('test')}',
    if (p['probeModes'] != null) 'PROBE_MODES=${p['probeModes']}',
  ];
  final config = <String, Object?>{'output': out, 'test': test};
  final record = [
    'xcrun',
    'simctl',
    'io',
    device,
    'recordVideo',
    '--codec=h264',
    '$out/screen.mp4',
  ];
  switch (kind) {
    case 'foreground':
      config['before'] = [
        ['xcrun', 'simctl', 'ui', device, 'appearance', 'light'],
      ];
      config['triggers'] = [
        {
          'pattern': r'FG_THEME (light|dark)',
          'command': ['xcrun', 'simctl', 'ui', device, 'appearance', '{1}'],
          'required': true,
        },
        {
          'pattern': r'FG_CAPTURE (\S+)',
          'command': [
            'xcrun',
            'simctl',
            'io',
            device,
            'screenshot',
            '$out/{1}.png',
          ],
          'required': true,
        },
        {
          'pattern': r'FG_PRESS (\S+)',
          'delayMs': 1200,
          'command': [
            'xcrun',
            'simctl',
            'io',
            device,
            'screenshot',
            '$out/{1}-pressed.png',
          ],
        },
      ];
    case 'range':
    case 'button':
      config['triggers'] = [
        {
          'pattern': kind == 'button'
              ? 'BUTTON_COMPARISON_READY'
              : 'RANGE_READY',
          'command': record,
          'background': true,
          'log': 'video.log',
          'once': true,
          'required': true,
          'timestamp': 'video_command_epoch',
        },
      ];
      config['requiredFiles'] = ['$out/screen.mp4'];
      if (kind == 'button') {
        (config['triggers'] as List).add({
          'pattern': 'BUTTON_COMPARISON_READY',
          'command': p['driver'] as List,
          'once': true,
          'required': true,
        });
      }
      if (p['collectionConfig'] != null) {
        config['after'] = [
          [
            Platform.resolvedExecutable,
            'tool/evidence/native_capture.dart',
            'collect',
            get('collectionConfig'),
          ],
        ];
      }
      if (p['physical'] == true) {
        require(kind == 'range', 'Physical recipe is range only');
        config['triggers'] = [
          {
            'pattern': 'RANGE_READY',
            'command': [
              Platform.resolvedExecutable,
              'tool/evidence/native_capture.dart',
              'trace',
              get('collectionConfig'),
            ],
            'required': true,
            'once': true,
          },
        ];
        config['requiredFiles'] = [
          '$out/attach.json',
          '$out/display-probe.csv',
        ];
      }

    case 'search':
      config['before'] = [
        ['xcrun', 'simctl', 'install', device, get('app')],
      ];
      config['background'] = [
        {
          'command': [
            'xcrun',
            'simctl',
            'spawn',
            device,
            'log',
            'stream',
            '--level',
            'debug',
            '--style',
            'compact',
            '--predicate',
            'process == "Runner"',
          ],
          'log': 'runtime.log',
        },
        {'command': record, 'log': 'video.log'},
      ];
      config['requiredFiles'] = ['$out/screen.mp4'];
    case 'record':
      config['background'] = [
        {'command': record, 'log': 'video.log'},
      ];
      config['requiredFiles'] = ['$out/screen.mp4'];
    default:
      throw ArgumentError('Unknown recipe $kind');
  }
  return config;
}

Future<void> main(List<String> args) => entry(() async {
  require(
    args.length == 3,
    'Usage: dart tool/evidence/recipes.dart foreground|range|button|search|record|android PARAMETERS.json CONFIG.json',
  );
  require(
    !File(args[2]).existsSync(),
    'Refusing to overwrite capture configuration',
  );
  writeJson(
    args[2],
    recipe(args[0], readJson(args[1]) as Map<String, dynamic>),
  );
});
