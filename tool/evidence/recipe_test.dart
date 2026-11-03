// Recipe JSON is heterogeneous; expected timings below come from retained sources.
// ignore_for_file: avoid_dynamic_calls
import 'dart:io';

import 'common.dart';
import 'historical_recipes.dart';
import 'media.dart';

Future<void> main() => entry(() async {
  final tmp = Directory.systemTemp.createTempSync('evidence-recipes-');
  final root = tmp.path;
  var checks = 0;
  try {
    await command([
      executable('ffmpeg'),
      '-v',
      'error',
      '-f',
      'lavfi',
      '-i',
      'testsrc2=s=64x64:r=20:d=2',
      '-c:v',
      'libx264',
      '-crf',
      '0',
      '$root/input.mov',
    ]);
    for (final rt in ['264', '270']) {
      File('$root/input.mov').copySync('$root/remedies$rt.mov');
      File('$root/video$rt-start.txt').writeAsStringSync('1000');
      File('$root/run$rt.log').writeAsStringSync(
        [
          for (final mode in ['attributed-light', 'hard-edge-light'])
            for (final event in {
              'launch': 1001,
              'push': 1002,
              'cancel': 1004,
              'commit': 1008,
              'done': 1012,
            }.entries)
              'REMEDY ios${rt.substring(0, 2)}-$mode ${event.key} ${event.value}',
        ].join('\n'),
      );
    }
    final recipes = await historicalMedia(
      'remedy',
      root,
      '$root/remedy-output',
    );
    require(recipes.length == 6, 'Remedy inventory');
    for (final rt in ['264', '270']) {
      final summary = recipes['remedies$rt']!['frames'] as List;
      final detail = recipes['detail-$rt-attributed-light']!['frames'] as List;
      require(
        summary.length == 6 &&
            summary[0]['time'] == 3.75 &&
            summary[1]['time'] == 5.8 &&
            summary[2]['time'] == 9.6,
        'Summary offsets',
      );
      require(
        detail.length == 18 &&
            detail[0]['time'] == 2.5 &&
            detail[11]['time'] == 7 &&
            detail[17]['time'] == 10,
        'Detailed offsets',
      );
      checks++;
    }
    await media({
      'output': '$root/motion',
      'motions': [
        {
          'name': 'pair',
          'duration': 2,
          'inputs': [
            {
              'video': '$root/input.mov',
              'start': 0,
              'duration': .5,
              'filter': 'scale=64:64',
            },
            {
              'video': '$root/input.mov',
              'start': 0,
              'duration': 2,
              'filter': 'scale=64:64',
            },
          ],
        },
      ],
    });
    final result = await command([
      executable('ffprobe'),
      '-v',
      'error',
      '-select_streams',
      'v:0',
      '-show_entries',
      'stream=width,height,r_frame_rate,nb_frames,duration',
      '-of',
      'json',
      '$root/motion/pair.mp4',
    ]);
    final probePath = '$root/probe.json';
    File(probePath).writeAsStringSync(result.stdout.toString());
    final stream =
        ((readJson(probePath) as Map)['streams'] as List).single as Map;
    require(
      stream['width'] == 128 &&
          stream['height'] == 64 &&
          stream['r_frame_rate'] == '20/1' &&
          stream['nb_frames'] == '40' &&
          double.parse(stream['duration'] as String) == 2,
      'Paired motion timing/geometry',
    );
    checks++;
    final frames = '$root/pixels.raw';
    await command([
      executable('ffmpeg'),
      '-v',
      'error',
      '-i',
      '$root/motion/pair.mp4',
      '-vf',
      'crop=64:64:0:0',
      '-pix_fmt',
      'rgb24',
      '-f',
      'rawvideo',
      frames,
    ]);
    final pixels = File(frames).readAsBytesSync(), stride = 64 * 64 * 3;
    // The short input must hold, rather than loop, accelerate or disappear.
    for (var f = 25; f < 40; f++) {
      var difference = 0;
      for (var p = 0; p < stride; p++) {
        difference += (pixels[f * stride + p] - pixels[24 * stride + p]).abs();
      }
      require(
        difference / stride < 1,
        'Shorter input did not hold final frame',
      );
    }
    require(
      File('$root/motion/pair-contact.png').lengthSync() > 0,
      'Missing motion contact sheet',
    );
    checks++;
    stdout.writeln(
      'PASS: $checks remedy sampling, paired playback, held-frame and contact-sheet checks',
    );
  } finally {
    tmp.deleteSync(recursive: true);
  }
});
