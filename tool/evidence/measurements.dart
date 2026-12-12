// JSON evidence preserves the heterogeneous shape of the recorded native probes.
// ignore_for_file: avoid_dynamic_calls
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'common.dart';

/// The public Flutter fixture's independent geometry assertions.
void validateScaffold(Map<String, dynamic> p) {
  final h = p['scaffold'][3] as num;
  final d = p['bar'][3] as num;
  final resize = p['resize'] as bool;
  final safe = p['safeBar'] as bool;
  final media = p['rootMedia'];
  final keyboard = (media['I'][3] as num) > 0;
  final k = resize ? media['I'][3] as num : 0;
  final expectedPad = safe
      ? (!resize && keyboard ? media['V'][3] : media['P'][3]) as num
      : 0;

  near(d - (p['text'][3] as num), expectedPad);
  near((p['bar'][1] as num) + d, h);
  near((p['body'][1] as num) + (p['body'][3] as num), h - math.max(k, d));
  final minPadding = resize && keyboard ? 0 : media['V'][3] as num;
  near(
    (p['action'][1] as num) + (p['action'][3] as num),
    h - math.max(k, d) - math.max(16, minPadding - math.max(k, d) + 16),
  );
  require(
    p['barMedia']['P'][3] ==
        (!resize && keyboard ? media['V'][3] : media['P'][3]),
    'bar padding',
  );
  for (final field in ['V', 'I']) {
    require(p['barMedia'][field][3] == media[field][3], 'bar $field');
  }
  require(p['bodyMedia']['P'][3] == 0, 'body padding');
  require(
    p['bodyMedia']['I'][3] == (resize ? 0 : media['I'][3]),
    'body insets',
  );
  if (keyboard) {
    require(
      (media['I'][3] as num) > h / 4 &&
          (p['bar'][1] as num) >= h - (media['I'][3] as num),
      'keyboard not settled',
    );
  }
}

Map<String, dynamic> compareScaffold(String base) {
  final native =
      readJson('$base/android/resumed/comparison-native-measurements.json')
          as List;
  final flutter =
      readJson('$base/pinned_flutter/public_runtime/measurements.json') as List;
  final lines = File(
    '$base/android/resumed/comparison-dart-bar-media.log',
  ).readAsLinesSync();
  const expected = [
    [19, 933, 917, 23, 929, 912],
    [43, 909, 893, 47, 905, 889],
    [19, 616, 600, 23, 616, 600],
    [19, 616, 600, 23, 616, 600],
    [19, 933, 917, 23, 929, 912],
    [43, 909, 893, 47, 905, 889],
    [43, 909, 893, 47, 905, 889],
    [19, 933, 917, 23, 929, 912],
  ];
  require(
    native.length == 8 && flutter.length == 8 && lines.length == 8,
    'Expected eight states',
  );
  final rows = <Object>[];
  for (var i = 0; i < 8; i++) {
    final a = native[i], b = flutter[i];
    validateScaffold(Map<String, dynamic>.from(b as Map));
    require(
      a['phase'] == b['case'] &&
          a['safeBar'] == b['safeBar'] &&
          a['resize'] == b['resize'],
      'State mismatch $i',
    );
    require(a['root'][3] == 952 && b['scaffold'][3] == 952, 'Fixture height');
    final bar = <String, List<num>>{};
    for (final field in ['P', 'V', 'I']) {
      require(jsonEqual(a[field], b['rootMedia'][field]), 'Root $field');
      final match = RegExp(
        '$field=(EdgeInsets.zero|EdgeInsets.fromLTRB\\(([^)]*)\\))',
      ).firstMatch(lines[i]);
      require(match != null, 'Missing $field');
      bar[field] = match![2] == null
          ? [0, 0, 0, 0]
          : match[2]!.split(',').map(double.parse).toList();
      require(
        jsonEqual(
          bar[field]!.map((v) => v.toDouble()).toList(),
          (b['barMedia'][field] as List)
              .map((v) => (v as num).toDouble())
              .toList(),
        ),
        'Bar $field',
      );
    }
    require(
      a['textHeight'] == 19 &&
          a['independentTextHeight'] == 19 &&
          b['text'][3] == 23,
      'Independent typography',
    );
    final pad =
        a['safeBar'] == true && (a['Ibottom'] == 0 || a['resize'] == false)
        ? 24
        : 0;
    near((a['D'] as num) - (a['textHeight'] as num), pad);
    near((b['bar'][3] as num) - (b['text'][3] as num), pad);
    final ne = a['body'][1] + a['body'][3], fe = b['body'][1] + b['body'][3];
    final na = a['action'][1] + a['action'][3],
        fa = b['action'][1] + b['action'][3];
    final actual = [a['D'], ne, na, b['bar'][3], fe, fa];
    for (var j = 0; j < 6; j++) {
      near(actual[j] as num, expected[i][j]);
    }
    near((a['bottom'][1] as num) + (a['D'] as num), 952);
    require(a['retained'] == true, 'Native identity lost');
    rows.add({
      'case': a['phase'],
      'native': {
        'D': a['D'],
        'bodyEnd': ne,
        'actionBottom': na,
        'barMedia': bar,
      },
      'flutter': {
        'D': b['bar'][3],
        'bodyEnd': fe,
        'actionBottom': fa,
        'barMedia': b['barMedia'],
      },
      'addedSafePadding': pad,
      'result': 'PASS',
    });
  }
  return {'result': 'PASS', 'cases': 8, 'rows': rows};
}

Map<String, dynamic> keyboardTimeline(String log) {
  final rows = <Map<String, dynamic>>[];
  for (final line in const LineSplitter().convert(log)) {
    if (line.contains('MOTION_PROBE ')) {
      final row = Map<String, dynamic>.from(
        jsonDecode(line.split('MOTION_PROBE ').last) as Map,
      );
      row['source'] = 'UIKit';
      row['ticks'] = int.parse('${row['ticks']}');
      rows.add(row);
    } else {
      final match = RegExp(r'MOTION_DART (\d+) (.+)').firstMatch(line);
      if (match != null) {
        rows.add({
          'ticks': int.parse(match[1]!),
          'event': match[2],
          'source': 'Dart',
        });
      }
    }
  }
  rows.sort((a, b) => (a['ticks'] as int).compareTo(b['ticks'] as int));
  final clock = rows.firstWhere((r) => r['event'] == 'clock');
  final factor = (clock['numer'] as num) / (clock['denom'] as num) / 1e6;
  require(factor > 0, 'Invalid clock');
  const interesting = {
    'will-enter',
    'will-return',
    'didHide-enter',
    'didHide-return',
    'root-env-deliver',
    'root-env-return',
    'route-refresh',
    'route-sample',
    'route-env-deliver',
    'route-env-return',
    'sheet-layout-enter',
    'sheet-layout-return',
    'action-setFrame',
    'native-commit-enter',
    'native-commit-return',
    'canonical-commit-enter',
    'canonical-commit-return',
    'materialise-enter',
    'flush-engine-enter',
  };
  final transitions = <Object>[];
  for (final start in rows.where((r) => r['event'] == 'will-enter')) {
    final events = <Object>[], samples = <Object>[];
    for (final row in rows) {
      final ticks = row['ticks'] as int, origin = start['ticks'] as int;
      if (ticks < origin - (50 / factor).truncate() ||
          ticks >= origin + (1000 / factor).truncate()) {
        continue;
      }
      final timed = {...row, 'ms': rounded((ticks - origin) * factor, 3)};
      final event = row['event'] as String;
      if (interesting.contains(event) ||
          [
            'event-enter:',
            'handoff:',
            'runtime-frame-return:',
          ].any(event.startsWith)) {
        events.add(timed);
      }
      if (event == 'sample' && ticks >= origin) samples.add(timed);
    }
    transitions.add({
      'notification': start,
      'events': events,
      'samples': samples,
    });
  }
  require(transitions.isNotEmpty, 'No keyboard transitions');
  return {'clock': clock, 'transitions': transitions, 'trace': rows};
}

/// Retains the archived human-readable timeline format for independent comparison.
String keyboardTimelineText(Map<String, dynamic> timeline) {
  String literal(Object? value) {
    if (value is String) {
      return "'${value.replaceAll('\\', '\\\\').replaceAll("'", "\\'")}'";
    }
    if (value is bool) return value ? 'True' : 'False';
    if (value == null) return 'None';
    if (value is List) return '[${value.map(literal).join(', ')}]';
    if (value is Map) {
      return '{${value.entries.map((e) => '${literal(e.key)}: ${literal(e.value)}').join(', ')}}';
    }
    return '$value';
  }

  final text = StringBuffer();
  final transitions = timeline['transitions'] as List;
  for (var i = 0; i < transitions.length; i++) {
    text.writeln('\nTRANSITION ${i + 1} clock ${literal(timeline['clock'])}');
    for (final row in transitions[i]['events'] as List) {
      final details = Map<String, dynamic>.from(row as Map)
        ..removeWhere(
          (key, _) => ['ticks', 'source', 'event', 'ms'].contains(key),
        );
      text.writeln('${row['ms']} ${row['event']} ${literal(details)}');
    }
  }
  final rows = (timeline['trace'] as List).cast<Map<String, dynamic>>();
  int count(bool Function(Map<String, dynamic>) predicate) =>
      rows.where(predicate).length;
  text.writeln(
    '\nRows ${rows.length} samples ${count((r) => r['event'] == 'sample')} drags ${count((r) => r['drag'] == true)} deceleration ${count((r) => r['decelerating'] == true)}',
  );
  return text.toString();
}

Map<String, dynamic> imageTimings(String root) {
  final result = <String, dynamic>{};
  for (final run in ['before4', 'after', 'after26']) {
    final control = File('$root/control-$run.log').readAsStringSync();
    final lines = File('$root/console-$run.log').readAsLinesSync();
    final windows = <String, dynamic>{};
    for (final mode in ['empty', 'images']) {
      double marker(String tag) => double.parse(
        RegExp(
          'IMAGE_RUN_$tag mode=$mode date=([\\d.]+)',
        ).firstMatch(control)![1]!,
      );
      final start = marker('BEGIN'), end = marker('END');
      final selected = lines.where((line) {
        if (!RegExp(r'^\d{4}-\d\d-\d\d ').hasMatch(line)) return false;
        final time =
            DateTime.parse(
              '${line.substring(0, 23)}+01:00',
            ).millisecondsSinceEpoch /
            1000;
        return time >= start && time <= end;
      }).toList();
      final held =
          selected
              .where((l) => l.contains('IMG_RELEASE'))
              .map(
                (l) =>
                    double.parse(RegExp(r'heldMS=([\d.]+)').firstMatch(l)![1]!),
              )
              .toList()
            ..sort();
      final requested = selected
          .where((l) => l.contains('IMG_PROGRESS'))
          .map(
            (l) =>
                double.parse(RegExp(r'requested=([-\d.]+)').firstMatch(l)![1]!),
          )
          .toList();
      final batches = selected
          .where((l) => l.contains('IMG_BATCH'))
          .map(
            (l) => {
              for (final m in RegExp(
                r'(batches|batchMS|loads|loadMS)=([\d.]+)',
              ).allMatches(l))
                m[1]!: double.parse(m[2]!),
            },
          )
          .toList();
      require(
        held.isNotEmpty && requested.isNotEmpty && batches.isNotEmpty,
        'Incomplete timing evidence $run/$mode',
      );
      windows[mode] = {
        'duration_s': end - start,
        'completed_holds': held.length,
        'hold_median_ms':
            (held[(held.length - 1) ~/ 2] + held[held.length ~/ 2]) / 2,
        'hold_p95_nearest_rank_ms': held[(.95 * held.length).ceil() - 1],
        'hold_max_ms': held.last,
        'max_requested_logical_pt': requested.reduce(math.max),
        'first_batch_snapshot': batches.first,
        'last_batch_snapshot': batches.last,
      };
    }
    result[run] = windows;
  }
  return result;
}

Future<void> main(List<String> args) => entry(() async {
  require(
    args.length == 3,
    'Usage: dart tool/evidence/measurements.dart scaffold|keyboard|image-timings INPUT OUTPUT.json',
  );
  final Object result;
  switch (args[0]) {
    case 'scaffold':
      result = compareScaffold(args[1]);
    case 'keyboard':
      final timeline = keyboardTimeline(File(args[1]).readAsStringSync());
      stdout.write(keyboardTimelineText(timeline));
      final trace = timeline.remove('trace') as List;
      File(args[2]).parent.createSync(recursive: true);
      File(
        '${args[2]}.jsonl',
      ).writeAsStringSync('${trace.map(jsonEncode).join('\n')}\n');
      result = timeline;
    case 'image-timings':
      result = imageTimings(args[1]);
    default:
      throw ArgumentError('Unknown analysis ${args[0]}');
  }
  writeJson(args[2], result);
});
