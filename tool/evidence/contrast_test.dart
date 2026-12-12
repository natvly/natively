import 'dart:io';

import 'common.dart';

Future<void> main() => entry(() async {
  final tmp = Directory.systemTemp.createTempSync('evidence-contrast-');
  const source =
      'docs/tasks/stage_3_appbar_evidence/expressive_foundation_2026-10-26';
  // Independent expected colors/rounded ratios are recorded in dark-mode-contrast.md.
  const pairs = [
    [
      [73, 69, 79],
      [254, 247, 255],
    ],
    [
      [202, 196, 208],
      [20, 18, 24],
    ],
    [
      [255, 255, 255],
      [103, 80, 164],
    ],
    [
      [56, 30, 114],
      [208, 188, 255],
    ],
    [
      [74, 68, 88],
      [232, 222, 248],
    ],
    [
      [232, 222, 248],
      [74, 68, 88],
    ],
    [
      [232, 222, 248],
      [82, 76, 95],
    ],
  ];
  try {
    writeJson('${tmp.path}/config.json', {
      'pairs': [
        for (final pair in pairs) {'foreground': pair[0], 'surface': pair[1]},
      ],
      'regions': [
        for (final theme in ['light', 'dark'])
          for (final rect in [
            [100, 200, 250, 255],
            [900, 200, 1040, 255],
            [0, 510, 230, 570],
          ])
            {'image': '$source/dark-mode-static-$theme.png', 'rect': rect},
      ],
    });
    await command([
      'swift',
      'tool/evidence/images.swift',
      'contrast',
      '${tmp.path}/config.json',
      '${tmp.path}/result.json',
    ]);
    final result = (readJson('${tmp.path}/result.json') as List)
        .cast<Map<String, dynamic>>();
    require(result.length == 13, 'Contrast inventory');
    for (var i = 0; i < 6; i++) {
      require(
        jsonEqual(result[i]['ink'], i < 3 ? [103, 80, 164] : [208, 188, 255]) &&
            jsonEqual(
              result[i]['surface'],
              i < 3 ? [254, 247, 255] : [20, 18, 24],
            ),
        'Screenshot sample values changed',
      );
      near(result[i]['contrast'] as num, i < 3 ? 6.12 : 10.91, .005);
      final rect = [
        [100, 200, 250, 255],
        [900, 200, 1040, 255],
        [0, 510, 230, 570],
      ][i % 3];
      await command([
        executable('ffmpeg'),
        '-v',
        'error',
        '-i',
        '$source/dark-mode-static-${i < 3 ? "light" : "dark"}.png',
        '-vf',
        'crop=${rect[2] - rect[0]}:${rect[3] - rect[1]}:${rect[0]}:${rect[1]}',
        '-pix_fmt',
        'rgb24',
        '-f',
        'rawvideo',
        '${tmp.path}/region-$i.rgb',
      ]);
      // A separate native decoder and literal RGB tuple count check AppKit's
      // crop/count output without asking the implementation for expectations.
      final pixels = File('${tmp.path}/region-$i.rgb').readAsBytesSync();
      for (final field in ['surface', 'ink']) {
        final color = field == 'ink'
            ? (i < 3 ? [103, 80, 164] : [208, 188, 255])
            : (i < 3 ? [254, 247, 255] : [20, 18, 24]);
        var count = 0;
        for (var p = 0; p < pixels.length; p += 3) {
          if (pixels[p] == color[0] &&
              pixels[p + 1] == color[1] &&
              pixels[p + 2] == color[2]) {
            count++;
          }
        }
        require(
          result[i]['${field}Count'] == count,
          'Independent screenshot pixel count',
        );
      }
    }
    for (var i = 0; i < 7; i++) {
      near(
        result[i + 6]['contrast'] as num,
        [8.88, 10.91, 6.44, 7.71, 7.19, 7.19, 6.35][i],
        .005,
      );
    }
    stdout.writeln(
      'PASS: 6 archived screenshot regions and 7 independently recorded sRGB contrast pairs',
    );
  } finally {
    tmp.deleteSync(recursive: true);
  }
});
