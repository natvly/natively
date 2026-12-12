// Heterogeneous retained recipe fields are checked against literal expectations.
// ignore_for_file: avoid_dynamic_calls
import 'dart:io';

import 'common.dart';
import 'historical_recipes.dart';
import 'media.dart';

/// Uses independently retained sampling recipes and images; never changes them.
Future<void> main(List<String> args) => entry(() async {
  require(
    args.length == 1 && !Directory(args[0]).existsSync(),
    'Usage: media_test.dart NEW_OUTPUT',
  );
  final out = Directory(args[0]).absolute.path;
  Directory(out).createSync(recursive: true);
  var checks = 0;
  final subtitle = (await historicalMedia(
    'subtitle',
    '/input',
    '/output',
  )).values.single;
  final frames = subtitle['frames'] as List;
  require(
    frames.length == 12 &&
        frames[5]['time'] == 22 &&
        frames[6]['time'] == 33 &&
        frames[11]['time'] == 43,
    'Subtitle sample inventory',
  );
  final strips = await historicalMedia('strips', '/input', '/output');
  require(
    strips.length == 5 &&
        (strips['android-light-opening']!['frames'] as List).last['time'] ==
            5.45,
    'Four fps strip timing',
  );
  final motion = await historicalMedia('motion', '/input', '/output');
  require(
    motion.length == 8 &&
        (motion['motion-field-dark']!['motions'] as List)
                .single['inputs'][0]['duration'] ==
            1.4,
    'Motion timing inventory',
  );
  checks += 3;

  for (final name in ['title-viewport', 'review-input']) {
    final path =
        'docs/tasks/app_bar_composition_2026-11-03/evidence/$name-recipe.json';
    final recipe = readJson(path) as Map;
    final items = (recipe['items'] as List).cast<Map<String, dynamic>>();
    final cols = recipe['columns'] as int;
    final width = cols * 440,
        height = ((items.length + cols - 1) ~/ cols) * 254;
    final cells = <Map<String, dynamic>>[];
    final samples = <Map<String, dynamic>>[];
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      require(
        File(item['source'] as String).existsSync(),
        'Retained composition source missing: ${item['source']}',
      );
      final cell = {
        'box': [i % cols * 440, i ~/ cols * 254 + 34, 440, 220],
        'crop': item['crop'],
        'label': item['label'],
      };
      if (name == 'review-input' && i < 3) {
        samples.add({
          ...cell,
          'name': 'sample-$i',
          'video': '/tmp/composition-review-title-motion.mp4',
          'time': [12.5, 13.0, 13.25][i],
          'sampleFps': 4,
          'frameIndex': [50, 52, 53][i],
        });
      } else {
        cells.add({...cell, 'image': item['source']});
      }
    }
    final config = {
      'output': '$out/$name',
      'frames': samples,
      'sheet': {'width': width, 'height': height, 'cells': cells},
      'samplingProvenance': path,
    };
    writeJson('$out/$name.json', config);
    await media(config);
    final dimensions = (await command([
      executable('ffprobe'),
      '-v',
      'error',
      '-show_entries',
      'stream=width,height',
      '-of',
      'csv=p=0',
      '$out/$name/contact-sheet.png',
    ])).stdout.toString().trim();
    require(
      dimensions == '$width,$height',
      'Composition sheet dimensions: $dimensions',
    );
    checks++;
    for (var i = 0; i < samples.length; i++) {
      final difference = await command([
        executable('ffmpeg'),
        '-v',
        'error',
        '-i',
        '$out/$name/sample-$i.png',
        '-i',
        items[i]['source'] as String,
        '-filter_complex',
        '[0:v][1:v]blend=all_mode=difference',
        '-frames:v',
        '1',
        '-f',
        'rawvideo',
        '-pix_fmt',
        'gray',
        '$out/diff-$i.raw',
      ]);
      require(
        difference.exitCode == 0 &&
            File('$out/diff-$i.raw').readAsBytesSync().every((b) => b == 0),
        'Retained extraction differs at ${samples[i]['time']}s',
      );
      File('$out/diff-$i.raw').deleteSync();
      checks++;
    }
  }
  stdout.writeln(
    'PASS: $checks sampling, retained extraction and composition sheet checks; source parity of the two lost scripts remains unknown',
  );
});
