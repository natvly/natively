import 'dart:io';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln(
      'Usage: dart run tool/native_navigation_probe/summarize_page_transition_probe.dart LOG_DIRECTORY',
    );
    exitCode = 64;
    return;
  }
  final pattern = RegExp(
    r'(\S+) progress=(\S+) top(?:=none|\[hidden=(\w+) tx=(\S+)dp alpha=(\S+) vis=(\w)\]) under(?:=none|\[hidden=(\w+) tx=(\S+)dp alpha=(\S+) vis=(\w)\])',
  );
  var found = false;
  for (final variant in [
    'legacy',
    'aosp',
    'sharedAxis',
    'sharedAxisTuned',
    'slideFade',
  ]) {
    final file = File('${args[0]}/$variant-samples.log');
    if (!file.existsSync()) continue;
    final rows = <String, RegExpMatch>{};
    for (final line in file.readAsLinesSync()) {
      final match = pattern.firstMatch(line);
      if (match != null) rows[match[1]!] = match;
    }
    found |= rows.isNotEmpty;
    stdout.writeln(
      '### $variant\nlabel progress | top tx alpha | under tx alpha vis',
    );
    final labels = [
      for (final i in [2, 4, 6, 8, 10, 12]) 'commit-hold$i',
      for (final i in [0, 2, 4, 8, 12, 20, 30]) 'commit-settle#$i',
      for (final i in [1, 3, 5, 8, 12, 16, 20, 27]) 'push#$i',
      for (final i in [0, 2, 4, 6, 10, 20, 40, 49]) 'inflight#$i',
    ];
    for (final label in labels) {
      final m = rows[label];
      if (m != null) {
        stdout.writeln(
          '${label.padRight(16)} ${double.parse(m[2]!).toStringAsFixed(2)} | ${m[4] ?? 'None'} ${m[5] ?? 'None'} | ${m[8] ?? 'None'} ${m[9] ?? 'None'} ${m[10] ?? 'None'}',
        );
      }
    }
  }
  if (!found) throw StateError('No navigation samples found');
}
