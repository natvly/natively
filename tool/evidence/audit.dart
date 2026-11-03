import 'dart:convert';
import 'dart:io';
import 'common.dart';
import 'measurements.dart';

Future<String> digest(String file) async => (await command([
  'shasum',
  '-a',
  '256',
  file,
])).stdout.toString().split(' ').first;

Set<String> anchors(String text) {
  final counts = <String, int>{};
  return RegExp(r'^#{1,6}\s+(.+?)\s*#*$', multiLine: true).allMatches(text).map(
    (m) {
      final title = m[1]!
          .replaceAllMapped(RegExp(r'\[([^\]]+)\]\([^)]*\)'), (m) => m[1]!)
          .replaceAll(RegExp('<[^>]+>'), '')
          .toLowerCase();
      final slug = title
          .replaceAll(RegExp(r'[^\p{L}\p{N}_\- ]', unicode: true), '')
          .replaceAll(' ', '-');
      final n = counts.update(slug, (n) => n + 1, ifAbsent: () => 0);
      return n == 0 ? slug : '$slug-$n';
    },
  ).toSet();
}

Future<Map<String, Object>> audit(Map<String, dynamic> config) async {
  var checks = 0;
  Future<void> hash(String path, String expected) async {
    require(await digest(path) == expected, 'Checksum mismatch: $path');
    checks++;
  }

  for (final field in ['head', 'branch']) {
    if (config[field] != null) {
      final args = field == 'head'
          ? ['rev-parse', 'HEAD']
          : ['branch', '--show-current'];
      require(
        (await command(['git', ...args])).stdout.toString().trim() ==
            config[field],
        '$field differs from required checkpoint',
      );
      checks++;
    }
  }
  if (config['emptyIndex'] == true) {
    await command(['git', 'diff', '--cached', '--quiet']);
    checks++;
  }
  if (config['changedPaths'] != null) {
    final actual =
        (await command(['git', 'diff', '--name-only'])).stdout
            .toString()
            .trim()
            .split('\n')
            .where((p) => p.isNotEmpty)
            .toList()
          ..sort();
    final expected = (config['changedPaths'] as List).cast<String>()..sort();
    require(jsonEqual(actual, expected), 'Tracked diff inventory differs');
    checks++;
  }
  if (config['diffCheck'] == true) {
    await command(['git', 'diff', '--check']);
    checks++;
  }
  for (final item in (config['protected'] as Map? ?? {}).entries) {
    await hash(item.key as String, item.value as String);
  }
  for (final manifest in (config['manifests'] as List? ?? [])) {
    final spec = Map<String, dynamic>.from(manifest as Map);
    final skip = (spec['exclude'] as List? ?? []).cast<String>();
    for (final line in File(spec['path'] as String).readAsLinesSync()) {
      final match = RegExp(r'^([a-f0-9]{64})  (.+)$').firstMatch(line);
      require(match != null, 'Malformed checksum row: $line');
      final path = match![2]!;
      if (skip.contains(path)) continue;
      if (spec['revision'] != null &&
          !(spec['workingPaths'] as List? ?? []).contains(path)) {
        final result = await Process.run('git', [
          'show',
          '${spec['revision']}:$path',
        ], stdoutEncoding: null);
        require(result.exitCode == 0, 'Missing historical blob $path');
        final temp = Directory.systemTemp.createTempSync('evidence-hash-');
        try {
          final file = File('${temp.path}/blob')
            ..writeAsBytesSync(result.stdout as List<int>);
          await hash(file.path, match[1]!);
        } finally {
          temp.deleteSync(recursive: true);
        }
      } else {
        await hash(path, match[1]!);
      }
    }
  }
  var links = 0;
  for (final path in (config['documents'] as List? ?? []).cast<String>()) {
    final file = File(path), text = File(path).readAsStringSync();
    for (final line in const LineSplitter().convert(text)) {
      require(line.trimRight() == line, 'Trailing whitespace in $path');
    }
    for (final m in RegExp(r'\]\((<[^>]+>|[^)\n]+)\)').allMatches(text)) {
      final target = m[1]!.split(' "').first.replaceAll(RegExp(r'^<|>$'), '');
      if (RegExp(r'^[a-zA-Z][\w+.-]*:').hasMatch(target)) continue;
      final parts = target.split('#');
      final destination = parts.first.isEmpty
          ? file
          : File.fromUri(
              file.absolute.uri.resolve(
                Uri.encodeFull(Uri.decodeFull(parts.first)),
              ),
            );
      require(
        FileSystemEntity.typeSync(destination.path) !=
            FileSystemEntityType.notFound,
        'Missing link $path -> $target',
      );
      if (parts.length > 1 && destination.path.endsWith('.md')) {
        require(
          anchors(
            destination.readAsStringSync(),
          ).contains(Uri.decodeComponent(parts[1])),
          'Missing heading $path -> $target',
        );
      }
      links++;
    }
    checks++;
  }
  for (final item in (config['patches'] as List? ?? [])) {
    final spec = Map<String, dynamic>.from(item as Map);
    final patch = File(spec['path'] as String).absolute;
    final paths = RegExp(
      r'^--- a/(.+)$',
      multiLine: true,
    ).allMatches(patch.readAsStringSync()).map((m) => m[1]!).toList();
    require(paths.length == spec['fileCount'], 'Patch file count');
    final temp = Directory.systemTemp.createTempSync('evidence-patch-');
    try {
      for (final path in paths) {
        require(
          !path.startsWith('/') && !path.split('/').contains('..'),
          'Unsafe patch path',
        );
        final result = await Process.run('git', [
          'show',
          '${spec['revision']}:$path',
        ], stdoutEncoding: null);
        require(result.exitCode == 0, 'Missing patch baseline $path');
        final file = File('${temp.path}/$path')
          ..parent.createSync(recursive: true);
        file.writeAsBytesSync(result.stdout as List<int>);
      }
      await command(['git', 'apply', '--check', patch.path], cwd: temp.path);
      await command(['git', 'apply', patch.path], cwd: temp.path);
      for (final path in paths) {
        await hash(
          '${temp.path}/$path',
          await digest('${spec['executedRoot']}/$path'),
        );
      }
      checks++;
    } finally {
      temp.deleteSync(recursive: true);
    }
  }
  if (config['keyboard'] != null) {
    final spec = Map<String, dynamic>.from(config['keyboard'] as Map);
    final result = keyboardTimeline(
      File(spec['log'] as String).readAsStringSync(),
    );
    final rows = result['trace'] as List;
    if (spec['timelineText'] != null) {
      require(
        keyboardTimelineText(result) ==
            File(spec['timelineText'] as String).readAsStringSync(),
        'Regenerated keyboard timeline text differs',
      );
      checks++;
    }
    final archived = File(
      spec['trace'] as String,
    ).readAsLinesSync().map(jsonDecode).toList();
    require(jsonEqual(rows, archived), 'Regenerated keyboard trace differs');
    if (spec['timeline'] != null) {
      final timeline = Map<String, dynamic>.from(result)..remove('trace');
      require(
        jsonEqual(timeline, readJson(spec['timeline'] as String)),
        'Regenerated keyboard timeline differs',
      );
      checks++;
    }
    require(rows.length == spec['records'], 'Trace record count');
    final samples = rows
        .cast<Map<String, dynamic>>()
        .where((r) => r['event'] == 'sample')
        .toList();
    require(
      samples.length == spec['samples'] &&
          samples.every((r) => r['retained'] == true),
      'Retained sample checks',
    );
    require(
      (result['transitions'] as List).length == spec['notifications'],
      'Notification count',
    );
    checks += 4;
  }
  if (config['writeManifest'] != null) {
    final spec = Map<String, dynamic>.from(config['writeManifest'] as Map);
    final output = File(spec['output'] as String);
    require(
      !output.existsSync(),
      'Refusing to overwrite an existing historical manifest',
    );
    final paths = (spec['paths'] as List).cast<String>().toSet().toList()
      ..sort();
    final lines = <String>[];
    for (final path in paths) {
      lines.add('${await digest(path)}  $path');
    }
    output.parent.createSync(recursive: true);
    output.writeAsStringSync('${lines.join('\n')}\n');
    await command(['shasum', '-a', '256', '-c', output.path]);
    checks++;
  }
  require(checks > 0, 'Empty audit');
  return {'result': 'PASS', 'checks': checks, 'links': links};
}

Future<void> main(List<String> args) => entry(() async {
  require(
    args.length == 2,
    'Usage: dart tool/evidence/audit.dart CONFIG.json OUTPUT.json',
  );
  writeJson(args[1], await audit(readJson(args[0]) as Map<String, dynamic>));
});
