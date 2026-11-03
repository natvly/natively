import 'common.dart';
import 'video.dart';

List<Map<String, num>> activitySpans(List<double> values) {
  require(values.isNotEmpty, 'No button frames');
  final sorted = [...values]..sort();
  final baseline =
      (sorted[(sorted.length - 1) ~/ 2] + sorted[sorted.length ~/ 2]) / 2;
  final result = <Map<String, num>>[];
  int? start;
  for (var i = 0; i <= values.length; i++) {
    if (i < values.length && values[i] > baseline + 8) {
      start ??= i;
    } else if (start != null) {
      if (i - start > 2) {
        result.add({
          'start': rounded(start / 60, 2),
          'duration': rounded((i - start) / 60, 2),
          'max_delta': rounded(
            values.sublist(start, i).reduce((a, b) => a > b ? a : b) - baseline,
            1,
          ),
        });
      }
      start = null;
    }
  }
  return result;
}

Future<void> main(List<String> args) => entry(() async {
  require(
    args.length == 2,
    'Usage: dart run tool/evidence/button_video.dart VIDEO OUTPUT.json',
  );
  final result = <String, Object>{};
  for (final point in {
    'Swift': [388, 1860],
    'UIKit': [501, 2166],
    'Natively': [460, 636],
  }.entries) {
    final values = <double>[];
    await frames(
      args[0],
      'crop=180:180:${point.value[0] - 90}:${point.value[1] - 90},fps=60,scale=60:60,format=gray',
      60,
      60,
      (_, rgb) {
        values.add(rgb.fold<int>(0, (a, b) => a + b) / rgb.length);
      },
    );
    result[point.key] = activitySpans(values);
  }
  writeJson(args[1], result);
});
