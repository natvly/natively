import 'dart:io';

import 'common.dart';

/// Checks generated candidates against accepted, independently recorded results.
/// Generation timestamps and diagnostic stack traces are not geometry semantics.
Future<void> main(List<String> args) => entry(() async {
  require(args.length == 2, 'Usage: oracle_check.dart flex|stack CANDIDATES');
  final kind = args[0];
  require(['flex', 'stack'].contains(kind), 'Unknown oracle');
  final accepted = Directory('tool/conformance/fixtures')
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.json'))
      .where((f) {
        final v = readJson(f.path) as Map;
        return kind == 'stack'
            ? v['category'] == 'stack'
            : f.uri.pathSegments.last.startsWith('flex_');
      })
      .toList();
  final candidates = Directory(args[1]).listSync().whereType<File>().toList();
  require(candidates.length == accepted.length, 'Candidate inventory changed');
  var geometry = 0, errors = 0;
  for (final file in accepted) {
    final baseline = readJson(file.path) as Map;
    final generated =
        readJson('${args[1]}/${file.uri.pathSegments.last}') as Map;
    require(
      jsonEqual(baseline['input'], generated['input']),
      'Oracle input changed',
    );
    final provenance = generated['oracle'] as Map;
    require(
      provenance['flutter_version'] == (kind == 'flex' ? '3.47.2' : '3.44.8') &&
          provenance['dart_version'] == (kind == 'flex' ? '3.13.2' : '3.12.2'),
      'SDK provenance',
    );
    require(
      provenance['framework_revision'] ==
              (kind == 'flex'
                  ? 'd3b14c876900e553bc736ca19295fc09e3853e8e'
                  : '058e0af2c2b57e369d905a03ac9748b0ebf543c6') &&
          provenance['engine_revision'] ==
              (kind == 'flex'
                  ? 'a804b261645ef8c13eb3d5c44a5c2fb0340c5539'
                  : '0cd610717bde95fd88343c64f81c11ba4e5c0010'),
      'Revision provenance',
    );
    final expected = Map<String, dynamic>.from(
      baseline['expected_result'] as Map,
    );
    final actual = Map<String, dynamic>.from(
      generated['expected_result'] as Map,
    );
    if (expected['is_error'] == true) {
      require(
        actual['is_error'] == true &&
            actual['error_type'] == expected['error_type'] &&
            (actual['oracle_error'] as String).contains(
              expected['error_message_contains'] as String? ?? '',
            ),
        'Error semantics changed: ${file.path}',
      );
      errors++;
    } else {
      // Compare every recorded size, position and constraint recursively.
      expected.remove('is_error');
      actual.remove('is_error');
      require(jsonEqual(actual, expected), 'Geometry changed: ${file.path}');
      geometry++;
    }
  }
  stdout.writeln(
    'PASS: $kind $geometry geometry and $errors error fixtures; inputs and pinned provenance intact',
  );
});
