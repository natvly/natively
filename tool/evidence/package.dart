import 'dart:io';
import 'common.dart';

/// Copies selected evidence and extracts log excerpts without operating devices.
Future<void> main(List<String> args) => entry(() async {
  require(
    args.length == 1,
    'Usage: dart tool/evidence/package.dart CONFIG.json',
  );
  final c = readJson(args.single) as Map<String, dynamic>;
  final out = c['output'] as String;
  var count = 0;
  Future<void> copy(String source, String name) async {
    require(
      !name.startsWith('/') && !name.split('/').contains('..'),
      'Unsafe destination',
    );
    final target = File('$out/$name');
    target.parent.createSync(recursive: true);
    require(!target.existsSync(), 'Refusing to overwrite ${target.path}');
    await File(source).copy(target.path);
    count++;
  }

  for (final item
      in (c['copies'] as List? ?? []).cast<Map<String, dynamic>>()) {
    await copy(item['source'] as String, item['name'] as String);
  }
  for (final item in (c['trees'] as List? ?? []).cast<Map<String, dynamic>>()) {
    final source = Directory(item['source'] as String);
    require(source.existsSync(), 'Missing source tree ${source.path}');
    final prefix = source.absolute.path;
    for (final entry in source.absolute.listSync(
      recursive: true,
      followLinks: false,
    )) {
      require(
        entry is! Link,
        'Source tree contains a symbolic link: ${entry.path}',
      );
      if (entry is File) {
        await copy(
          entry.path,
          '${item['name']}/${entry.path.substring(prefix.length + 1)}',
        );
      }
    }
  }
  for (final item
      in (c['attachments'] as List? ?? []).cast<Map<String, dynamic>>()) {
    final manifest = File(item['manifest'] as String);
    final groups = (readJson(manifest.path) as List)
        .cast<Map<String, dynamic>>();
    final selected = (item['names'] as Map).cast<String, String>();
    final found = <String, String>{};
    for (final group in groups) {
      for (final attachment
          in (group['attachments'] as List).cast<Map<String, dynamic>>()) {
        final name = (attachment['suggestedHumanReadableName'] as String)
            .split('_0_')
            .first;
        if (!selected.containsKey(name)) continue;
        require(!found.containsKey(name), 'Ambiguous attachment $name');
        found[name] =
            '${manifest.parent.path}/${attachment['exportedFileName']}';
      }
    }
    for (final name in selected.keys) {
      require(found.containsKey(name), 'Missing attachment $name');
      await copy(found[name]!, selected[name]!);
    }
  }
  for (final item
      in (c['excerpts'] as List? ?? []).cast<Map<String, dynamic>>()) {
    final patterns = (item['patterns'] as List)
        .cast<String>()
        .map(RegExp.new)
        .toList();
    var lines = File(item['source'] as String)
        .readAsLinesSync()
        .where((line) => patterns.any((p) => p.hasMatch(line)))
        .toList();
    require(lines.isNotEmpty, 'Empty excerpt: ${item['source']}');
    final tail = item['tail'] as int?;
    require(tail == null || tail > 0, 'Tail must be positive');
    if (tail != null && lines.length > tail) {
      lines = lines.sublist(lines.length - tail);
    }
    final name = item['name'] as String;
    require(
      !name.startsWith('/') && !name.split('/').contains('..'),
      'Unsafe destination',
    );
    final file = File('$out/$name');
    require(!file.existsSync(), 'Refusing to overwrite ${file.path}');
    file.parent.createSync(recursive: true);
    file.writeAsStringSync('${lines.join('\n')}\n');
    count++;
  }
  require(count > 0, 'Empty packaging recipe');
  writeJson('$out/package-recipe.json', c);
});
