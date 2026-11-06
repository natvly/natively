import 'dart:convert';
import 'dart:io';

void main(List<String> args) {
  if (args.isEmpty) throw ArgumentError('Pass one or more probe.json files.');
  for (final path in args) {
    final data =
        jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
    final records = (data['records'] as List).cast<Map<String, dynamic>>();
    final sweep = records.singleWhere((r) => r['kind'] == 'catalogue');
    final comparisons = records
        .where((r) => r['kind'] == 'comparison')
        .toList();
    if ((data['failures'] as List).isNotEmpty ||
        (sweep['unexpected'] as List).isNotEmpty ||
        sweep['total'] != 9524 ||
        (sweep['resolved'] as int) + (sweep['unavailableByMetadata'] as int) !=
            9524 ||
        comparisons.length != 192 ||
        comparisons.any(
          (r) => r['equal'] != true || (r['difference'] as num) >= 0.03,
        )) {
      throw StateError(
        '$path: ${data['failures']} / $sweep / '
        '${comparisons.where((r) => r['equal'] != true).map((r) => '${r['sample']}: ${r['difference']}').toList()}',
      );
    }
    stdout.writeln(
      '${data['os']} ${data['language']}: ${sweep['resolved']} resolved, '
      '${sweep['unavailableByMetadata']} unavailable; ${comparisons.length} UIKit comparisons passed.',
    );
  }
}
