import 'dart:io';

import 'common.dart';

/// Converts retained sampling specifications to reviewable media configurations.
/// Does not generate substitute captures or infer acceptance from image content.
Future<Map<String, Map<String, dynamic>>> historicalMedia(
  String kind,
  String base,
  String output,
) async {
  final result = <String, Map<String, dynamic>>{};
  void add(
    String name,
    List<Map<String, dynamic>> frames,
    int width,
    int height,
  ) {
    result[name] = {
      'output': '$output/$name',
      'frames': frames,
      'sheet': {'width': width, 'height': height},
    };
  }

  if (kind == 'subtitle') {
    const times = [
      [12, 17],
      [15, 20],
      [18, 22],
      [33, 38],
      [35, 40],
      [37, 43],
    ];
    const labels = [
      'Dart settled',
      'Dart held',
      'Dart cancelled',
      'UIKit settled',
      'UIKit held',
      'UIKit cancelled',
    ];
    add(
      'transition-comparison',
      [
        for (var row = 0; row < 6; row++)
          for (var col = 0; col < 2; col++)
            {
              'name': 'comparison-$row-$col',
              'video': '$base/final-transition${col == 0 ? 264 : 270}.mov',
              'time': times[row][col],
              'crop': [0, 150, 1320, 400],
              'box': [col * 620, row * 185 + 25, 610, 155],
              'label':
                  '${labels[row]} iOS ${col == 0 ? "26.4" : "27.0"} t=${times[row][col]}s',
            },
      ],
      1240,
      1120,
    );
  } else if (kind == 'remedy') {
    for (final rt in ['264', '270']) {
      final start = double.parse(
        File('$base/video$rt-start.txt').readAsStringSync(),
      );
      final cases = <String, Map<String, double>>{};
      for (final match in RegExp(
        r'REMEDY (\S+) (launch|push|cancel|commit|done) ([\d.]+)',
      ).allMatches(File('$base/run$rt.log').readAsStringSync())) {
        (cases[match[1]!] ??= {})[match[2]!] = double.parse(match[3]!) - start;
      }
      final dimensions = (await command([
        executable('ffprobe'),
        '-v',
        'error',
        '-select_streams',
        'v:0',
        '-show_entries',
        'stream=width,height',
        '-of',
        'csv=p=0',
        '$base/remedies$rt.mov',
      ])).stdout.toString().trim().split(',').map(int.parse).toList();
      final w = dimensions[0],
          h = dimensions[1],
          top = (dimensions[1] * .055).truncate();
      final complete = cases.entries
          .where((e) => e.value.containsKey('done'))
          .toList();
      require(complete.isNotEmpty, 'No completed remedy cases for $rt');
      add(
        'remedies$rt',
        [
          for (var row = 0; row < complete.length; row++)
            for (var col = 0; col < 3; col++)
              {
                'name': 'summary-$row-$col',
                'video': '$base/remedies$rt.mov',
                'time': switch (col) {
                  0 => complete[row].value['cancel']! - .25,
                  1 => complete[row].value['cancel']! + 1.8,
                  _ => complete[row].value['commit']! + 1.6,
                },
                'crop': [0, top, w, (h * .26).truncate() - top],
                'box': [col * 390, row * 195 + 30, 385, 164],
                'label':
                    '${complete[row].key} ${["before gesture", "held cancel", "complete pop"][col]}',
              },
        ],
        1170,
        complete.length * 195,
      );
      for (final mode in ['attributed-light', 'hard-edge-light']) {
        final name = 'ios${rt.substring(0, 2)}-$mode',
            events = cases['ios${rt.substring(0, 2)}-$mode'];
        require(events != null, 'Missing remedy case $name');
        const intervals = [
          [.5, .7, .9, 1.1, 1.3, 1.5],
          [.3, .6, 1, 1.8, 2.7, 3],
          [.3, .6, .9, 1.2, 1.5, 2],
        ];
        add(
          'detail-$rt-$mode',
          [
            for (var row = 0; row < 3; row++)
              for (var col = 0; col < 6; col++)
                {
                  'name': 'detail-$row-$col',
                  'video': '$base/remedies$rt.mov',
                  'time':
                      events![["push", "cancel", "commit"][row]]! +
                      intervals[row][col],
                  'crop': [0, top, w, (h * .27).truncate() - top],
                  'box': [col * 300, row * 200 + 30, 298, 167],
                  'label':
                      '$name ${["push", "cancel", "complete"][row]} +${intervals[row][col]}',
                },
          ],
          1800,
          600,
        );
      }
    }
  } else if (kind == 'strips') {
    const specs = [
      [
        'ios27-dark-opening',
        'ios27-reference-submit.mp4',
        12.5,
        'ios27-owner-submit.mp4',
        15.3,
      ],
      [
        'ios27-dark-result-close',
        'ios27-reference-submit.mp4',
        20.8,
        'ios27-owner-submit.mp4',
        23.0,
      ],
      [
        'ios26-light-opening',
        'ios26-reference-light-submit.mp4',
        13.8,
        'ios26-owner-light-submit.mp4',
        11.8,
      ],
      [
        'ios26-light-result-close',
        'ios26-reference-light-submit.mp4',
        22.0,
        'ios26-owner-light-submit.mp4',
        19.5,
      ],
      [
        'android-light-opening',
        'android-reference-light.mp4',
        2.0,
        'android-owner-light.mp4',
        2.7,
      ],
    ];
    for (final spec in specs) {
      add(
        spec[0] as String,
        [
          for (var row = 0; row < 2; row++)
            for (var col = 0; col < 12; col++)
              {
                'name': 'sample-$row-$col',
                'video': '$base/${spec[row == 0 ? 1 : 3]}',
                'time': (spec[row == 0 ? 2 : 4] as num) + col / 4,
                'box': [col * 135, row * 330 + 47, 132, 303],
                'label':
                    '${row == 0 ? "reference" : "owner"} ${(spec[row == 0 ? 2 : 4] as num) + col / 4}s',
              },
        ],
        1620,
        685,
      );
    }
  } else if (kind == 'motion') {
    const specs = [
      ['icon', 'light', 1.7, 2.6, 'other26-motion.mov', 8.4, 9],
      ['custom', 'light', 4.4, 2.6, 'other26-motion.mov', 21, 10],
      ['row', 'light', 7.1, 2.2, 'other26-motion.mov', 33, 10],
      ['field', 'light', 9.45, 1.95, 'inline26-motion.mov', 7, 9],
      ['icon', 'dark', 1.4, 2.5, 'other26-dark-motion.mov', 8, 11],
      ['custom', 'dark', 4.1, 1.8, 'other26-dark-motion.mov', 22, 9],
      ['row', 'dark', 6.6, 1.6, 'other26-dark-motion.mov', 34, 8],
      ['field', 'dark', 8.8, 1.4, 'inline26-motion.mov', 25, 9],
    ];
    for (final s in specs) {
      final name = 'motion-${s[0]}-${s[1]}';
      result[name] = {
        'output': '$output/$name',
        'motions': [
          {
            'name': name,
            'duration': s[6],
            'inputs': [
              {
                'video': '$base/android-${s[1]}-committed.mp4',
                'start': s[2],
                'duration': s[3],
                'filter': 'crop=1080:2424:498:0,scale=284:640',
              },
              {
                'video': '$base/${s[4]}',
                'start': s[5],
                'duration': s[6],
                'filter': 'scale=294:640',
              },
            ],
          },
        ],
        'provenance': {
          'left': 'Android API 37 / MDC 1.14',
          'right': 'iOS 26.4 / UIKit',
          'playback':
              '1x; independent input timing; shorter input holds final frame; no synchronized performance claim',
        },
      };
    }
  } else {
    throw ArgumentError('Unknown historical recipe $kind');
  }
  return result;
}

Future<void> main(List<String> args) => entry(() async {
  require(
    args.length == 4,
    'Usage: historical_recipes.dart subtitle|remedy|strips|motion INPUT_DIRECTORY NEW_CONFIG_DIRECTORY NEW_MEDIA_DIRECTORY',
  );
  require(!Directory(args[2]).existsSync(), 'Config directory must not exist');
  final recipes = await historicalMedia(
    args[0],
    Directory(args[1]).absolute.path,
    Directory(args[3]).absolute.path,
  );
  for (final e in recipes.entries) {
    writeJson('${args[2]}/${e.key}.json', e.value);
  }
  stdout.writeln(
    'Generated ${recipes.length} explicit recipes; run media.dart once for each JSON',
  );
});
