import 'dart:convert';
import 'dart:io';

void main(List<String> paths) {
  if (paths.isEmpty) {
    throw ArgumentError('Pass one or more probe.json evidence files.');
  }

  var comparisons = 0;
  for (final path in paths) {
    final report =
        jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
    final records = (report['records'] as List).cast<Map<String, dynamic>>();
    final images = records.where((record) => record.containsKey('available'));
    if (images.length != 8 ||
        images.any(
          (record) => record['available'] != true || record['symbol'] != true,
        )) {
      throw StateError('$path: all four names must resolve as live symbols.');
    }

    final samples = <String, String>{
      for (final record in records)
        if (record.containsKey('sample'))
          record['sample'] as String: record['sha256'] as String,
    };
    if (samples.length != 32) {
      throw StateError('$path: expected all 32 label/button combinations.');
    }

    String sample(String name, String trait, String semantic, String kind) =>
        samples['$name-trait-$trait-semantic-$semantic-$kind'] ??
        (throw StateError('$path: missing sample.'));

    void compare(String actual, String expected, bool equal, String reason) {
      if ((actual == expected) != equal) {
        throw StateError('$path: $reason');
      }
      comparisons++;
    }

    for (final base in ['checkmark.bubble', 'checkmark.bubble.fill']) {
      for (final kind in ['label', 'button']) {
        for (final name in [base, '$base.rtl']) {
          for (final trait in ['ltr', 'rtl']) {
            compare(
              sample(name, trait, 'ltr', kind),
              sample(name, trait, 'rtl', kind),
              true,
              '$name: semantic attribute alone changed $kind image.',
            );
          }
          compare(
            sample(name, 'ltr', 'ltr', kind),
            sample(name, 'rtl', 'ltr', kind),
            kind == 'label' || name.endsWith('.rtl'),
            '$name: unexpected trait response in $kind.',
          );
        }
      }

      compare(
        sample(base, 'rtl', 'ltr', 'button'),
        sample('$base.rtl', 'ltr', 'ltr', 'button'),
        true,
        '$base: RTL button must match the explicit native RTL image.',
      );
      compare(
        sample(base, 'ltr', 'ltr', 'label'),
        sample('$base.rtl', 'ltr', 'ltr', 'label'),
        report['windowTrait'] == 1,
        '$base: attachment must reflect the initial native window direction.',
      );
    }
    stdout.writeln(
      '$path: ${report['os']}; '
      'window trait ${report['windowTrait']}; native comparisons passed.',
    );
  }
  stdout.writeln(
    '$comparisons native image comparisons passed. '
    'Navigation bar direction is separate screenshot evidence.',
  );
}
