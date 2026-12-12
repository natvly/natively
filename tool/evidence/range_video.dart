import 'dart:io';
import 'dart:math' as math;
import 'common.dart';
import 'video.dart' as video;

List<Map<String, String>> telemetry(String text) {
  final lines = text
      .split('\n')
      .where((l) => l.isNotEmpty && !l.startsWith('PAN'))
      .toList();
  require(lines.length > 1, 'Missing telemetry');
  final keys = lines.first.split(',');
  return lines.skip(1).map((line) {
    final values = line.split(',');
    require(values.length == keys.length, 'Malformed telemetry row');
    return Map.fromIterables(keys, values);
  }).toList();
}

double interpolate(double t, List<double> times, List<double> values) {
  require(times.isNotEmpty && times.length == values.length, 'Invalid samples');
  if (t <= times.first) return values.first;
  for (var i = 1; i < times.length; i++) {
    require(times[i] >= times[i - 1], 'Unordered telemetry');
    if (t <= times[i]) {
      if (times[i] == times[i - 1]) return values[i];
      return values[i - 1] +
          (values[i] - values[i - 1]) *
              (t - times[i - 1]) /
              (times[i] - times[i - 1]);
    }
  }
  return values.last;
}

Future<void> main(List<String> args) => entry(() async {
  require(
    args.length == 2,
    'Usage: dart run tool/evidence/range_video.dart CAPTURE_DIR OUTPUT.json',
  );
  final root = args[0];
  final meta = readJson('$root/run.json') as Map;
  final log = File('$root/test.log').readAsStringSync();
  double marker(String name) =>
      double.parse(RegExp('RANGE_$name time=([\\d.]+)').firstMatch(log)![1]!);
  final begin = marker('BEGIN'), end = marker('END');
  require(end >= begin, 'Reversed workload');
  final epoch = (meta['video_command_epoch'] as num).toDouble();
  final text = File('$root/display-probe.csv').readAsStringSync();
  final samples = telemetry(text);
  final times = samples.map((r) => double.parse(r['epoch']!)).toList();
  final offsets = samples.map((r) => double.parse(r['offset']!)).toList();
  final height = double.parse(samples.first['height']!);
  const width = 220;
  final h = (height * width / double.parse(samples.first['width']!)).round();
  final scale = h / height;
  final pts = await video.timestamps('$root/screen.mp4');
  final rows = <Map<String, Object>>[];
  List<int>? previous;
  int? previousTop;
  final count = await video.frames(
    '$root/screen.mp4',
    'scale=$width:$h',
    width,
    h,
    (n, rgb) {
      require(n < pts.length, 'Missing timestamp');
      final time = epoch + pts[n];
      if (time < begin || time > math.min(end, times.last)) return;
      final offset = interpolate(time, times, offsets);
      final moving =
          (interpolate(time + 1 / 60, times, offsets) - offset).abs() > .5;
      final top = math.max((62 * scale).round(), (-offset * scale).round());
      final bottom = h - (20 * scale).round();
      require(top >= 0 && top < bottom, 'Empty frame region');
      final runs = <List<int>>[], roi = <int>[];
      int? start;
      for (var y = top; y <= bottom; y++) {
        var white = 0;
        if (y < bottom) {
          for (var x = 12; x < width - 12; x++) {
            final i = (y * width + x) * 3;
            roi.addAll(rgb.getRange(i, i + 3));
            if (rgb[i] > 243 && rgb[i + 1] > 243 && rgb[i + 2] > 243) white++;
          }
        }
        if (y < bottom && white / (width - 24) > .95) {
          start ??= y;
        } else if (start != null) {
          if (y - start >= (16 * scale).round()) runs.add([start, y]);
          start = null;
        }
      }
      var same = false;
      if (previousTop == top && previous?.length == roi.length) {
        var difference = 0;
        for (var i = 0; i < roi.length; i++) {
          difference += (roi[i] - previous![i]).abs();
        }
        same = difference / roi.length < .05;
      }
      previous = roi;
      previousTop = top;
      rows.add({
        'frame': n,
        'pts': pts[n],
        'offset': offset,
        'moving': moving,
        'blank': runs.isNotEmpty,
        'behind_bar_blank': runs.any((r) => r.first < (116 * scale).round()),
        'runs': runs,
        'same_as_previous': same,
        'hold_ms': n + 1 < pts.length ? (pts[n + 1] - pts[n]) * 1000 : 0.0,
      });
    },
  );
  require(
    count == pts.length && rows.isNotEmpty,
    'Incomplete capture/workload',
  );
  writeJson(args[1], {
    'frames_analyzed': rows.length,
    'blank_candidate_frames': rows.where((r) => r['blank'] == true).length,
    'behind_bar_blank_candidate_frames': rows
        .where((r) => r['behind_bar_blank'] == true)
        .length,
    'unchanged_encoded_frames_while_offset_moving': rows
        .where((r) => r['moving'] == true && r['same_as_previous'] == true)
        .length,
    'moving_holds_over_33ms': rows
        .where((r) => r['moving'] == true && (r['hold_ms']! as num) > 33.34)
        .length,
    'max_moving_hold_ms': rows
        .where((r) => r['moving'] == true)
        .fold<num>(0, (v, r) => math.max(v, r['hold_ms']! as num)),
    'pan_lines': text.split('\n').where((l) => l.startsWith('PAN')).toList(),
    'offset_start': offsets.first,
    'offset_end': offsets.last,
    'decelerating_samples': samples
        .where((r) => r['decelerating'] == 'true')
        .length,
    'rows': rows,
  });
});
