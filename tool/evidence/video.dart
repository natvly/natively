import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'common.dart';

Future<List<double>> timestamps(String path) async {
  final result = await command([
    executable('ffprobe'),
    '-v',
    'error',
    '-select_streams',
    'v:0',
    '-show_entries',
    'frame=best_effort_timestamp_time',
    '-of',
    'json',
    path,
  ]);
  final document = jsonDecode(result.stdout as String) as Map<String, dynamic>;
  return (document['frames'] as List)
      .cast<Map<String, dynamic>>()
      .map((r) => double.parse(r['best_effort_timestamp_time'] as String))
      .toList();
}

/// Bounded-memory decoding, with explicit process and truncated-frame failures.
Future<int> frames(
  String path,
  String filter,
  int width,
  int height,
  void Function(int, Uint8List) inspect,
) async {
  final process = await Process.start(executable('ffmpeg'), [
    '-v',
    'error',
    '-i',
    path,
    '-vf',
    filter,
    '-fps_mode',
    'passthrough',
    '-f',
    'rawvideo',
    '-pix_fmt',
    'rgb24',
    '-',
  ]);
  final errors = process.stderr.transform(utf8.decoder).join();
  final size = width * height * 3;
  final frame = Uint8List(size);
  var used = 0, count = 0;
  try {
    await for (final chunk in process.stdout) {
      var offset = 0;
      while (offset < chunk.length) {
        final take = math.min(size - used, chunk.length - offset);
        frame.setRange(used, used + take, chunk, offset);
        used += take;
        offset += take;
        if (used == size) {
          inspect(count++, frame);
          used = 0;
        }
      }
    }
    require(await process.exitCode == 0, await errors);
    require(used == 0 && count > 0, 'Empty or truncated decoded video');
    return count;
  } finally {
    process.kill();
  }
}

int whiteRun(
  Uint8List rgb,
  int width,
  int x0,
  int x1,
  int y0,
  int y1,
  int threshold,
  double fraction,
) {
  var run = 0, best = 0;
  for (var y = y0; y < y1; y++) {
    var white = 0;
    for (var x = x0; x < x1; x++) {
      final i = (y * width + x) * 3;
      if (rgb[i] > threshold &&
          rgb[i + 1] > threshold &&
          rgb[i + 2] > threshold) {
        white++;
      }
    }
    run = white / (x1 - x0) > fraction ? run + 1 : 0;
    best = math.max(best, run);
  }
  return best;
}

Map<String, double> spine(Uint8List rgb) {
  var colored = 0, white = 0;
  for (var y = 85; y < 554; y++) {
    final i = (y * 264 + 4) * 3;
    final r = rgb[i], g = rgb[i + 1], b = rgb[i + 2];
    if ((r > g * 1.5 && r > b * 1.3) || (b > r * 1.3 && b > g * 1.15)) {
      colored++;
    }
    if (r > 235 && g > 235 && b > 235) white++;
  }
  return {'colored': colored / 469, 'white': white / 469};
}

Future<void> main(List<String> args) => entry(() async {
  require(
    args.length >= 3,
    'Usage: dart run tool/evidence/video.dart spine|status-return|white-rows VIDEO OUTPUT [START END]',
  );
  final mode = args[0], video = args[1], output = args[2];
  if (mode == 'spine') {
    final bad = <double>[], partial = <Object>[];
    final count = await frames(video, 'fps=10,scale=264:574', 264, 574, (
      n,
      rgb,
    ) {
      final p = spine(rgb), t = rounded(n / 10, 1);
      if (p['colored']! < .05 && p['white']! > .9) {
        bad.add(t);
      } else if (p['white']! > .03) {
        partial.add([t, rounded(p['white']!, 3), rounded(p['colored']!, 3)]);
      }
    });
    writeJson(output, {
      'file': video,
      'frames': count,
      'complete_blank_candidates': bad,
      'partial_white_candidates': partial,
    });
  } else if (mode == 'white-rows') {
    require(args.length == 5, 'white-rows requires START END seconds');
    final start = double.parse(args[3]), end = double.parse(args[4]);
    require(end >= start, 'Invalid time interval');
    final pts = await timestamps(video);
    final lines = [
      'pts_seconds,max_full_width_white_run_points,possible_unprepared',
    ];
    final count = await frames(video, 'scale=440:956', 440, 956, (n, rgb) {
      require(n < pts.length, 'Missing frame timestamp');
      if (pts[n] < start || pts[n] > end) return;
      final best = whiteRun(rgb, 440, 25, 415, 170, 920, 242, .98);
      lines.add('${pts[n].toStringAsFixed(6)},$best,${best > 15 ? 1 : 0}');
    });
    require(
      count == pts.length && lines.length > 1,
      'Frame count mismatch or empty interval',
    );
    File(output).parent.createSync(recursive: true);
    File(output).writeAsStringSync('${lines.join('\n')}\n');
  } else if (mode == 'status-return') {
    final pts = await timestamps(video),
        white = <double>[],
        colored = <double>[];
    final count = await frames(
      video,
      'crop=1100:1800:100:650,scale=110:180',
      110,
      180,
      (n, rgb) {
        var w = 0, c = 0;
        for (var i = 0; i < rgb.length; i += 3) {
          final lo = math.min(rgb[i], math.min(rgb[i + 1], rgb[i + 2]));
          final hi = math.max(rgb[i], math.max(rgb[i + 1], rgb[i + 2]));
          if (lo > 245) w++;
          if (hi - lo > 30) c++;
        }
        white.add(w / (110 * 180));
        colored.add(c / (110 * 180));
      },
    );
    require(pts.length == count, 'Timestamp count mismatch');
    final start = colored.indexWhere((c) => c > .3);
    require(start >= 0, 'No colored body observed');
    final spans = <Map<String, Object>>[];
    int? active;
    for (var i = start; i <= count; i++) {
      final match = i < count && white[i] >= .995;
      if (match) {
        active ??= i;
      } else if (active != null) {
        spans.add({
          'firstFrame': active,
          'lastFrame': i - 1,
          'count': i - active,
          'startPTS': pts[active],
          'endPTS': pts[i - 1],
        });
        active = null;
      }
    }
    writeJson(output, {
      'frames': count,
      'firstColoredFrame': start,
      'whiteInteriorCandidateFrames': spans.fold<int>(
        0,
        (a, b) => a + (b['count'] as int),
      ),
      'spans': spans,
    });
  } else {
    throw ArgumentError('Unknown video analysis: $mode');
  }
});
