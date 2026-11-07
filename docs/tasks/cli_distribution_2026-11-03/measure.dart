import 'dart:convert';
import 'dart:io';

// ZIP entry lengths are logical bytes, not installed allocation or wire size.
void main(List<String> args) {
  if (args.length != 2 || !['zip', 'ipa', 'app'].contains(args.first)) {
    throw ArgumentError('Usage: dart measure.dart <zip|ipa|app> <path>');
  }

  final path = args[1];
  final isArchive = args.first != 'app';
  final entries = <Map<String, Object>>[];
  if (isArchive) {
    final listing = Process.runSync(
      'unzip',
      ['-v', path],
      environment: {'LC_ALL': 'C'},
    );
    if (listing.exitCode != 0) throw StateError('${listing.stderr}');
    final pattern = RegExp(
      r'^\s*(\d+)\s+\S+\s+(\d+)\s+\S+\s+\S+\s+\S+\s+([0-9a-f]{8})\s+(.+)$',
    );
    for (final line in const LineSplitter().convert('${listing.stdout}')) {
      final match = pattern.firstMatch(line);
      if (match == null) continue;
      entries.add({
        'path': match[4]!,
        'bytes': int.parse(match[1]!),
        'zipPayloadBytes': int.parse(match[2]!),
        'crc32': match[3]!,
      });
    }
    if (entries.isEmpty) throw StateError('No ZIP entries parsed.');
  } else {
    final root = Directory(path).absolute;
    for (final entity in root.listSync(recursive: true, followLinks: false)) {
      if (entity is! File) continue;
      entries.add({
        'path': entity.path.substring(root.path.length + 1),
        'bytes': entity.lengthSync(),
      });
    }
    if (entries.isEmpty) throw StateError('No application files found.');
  }

  final groups = <String, Map<String, int>>{};
  final libraries = <String, Map<String, int>>{};
  for (final entry in entries) {
    final name = entry['path']! as String;
    var group = args.first == 'zip' ? androidGroup(name) : iosGroup(name);
    if (args.first == 'ipa') {
      final appEntry = RegExp(r'^Payload/[^/]+\.app/(.*)$').firstMatch(name);
      group = appEntry == null
          ? 'Export support outside application'
          : iosGroup(appEntry[1]!);
    }
    add(groups, group, entry);
    final library = RegExp(r'^(?:base/)?lib/([^/]+)/(.+)$').firstMatch(name);
    if (library != null) add(libraries, '${library[1]}/${library[2]}', entry);
  }

  final duplicateAssets = <List<String>>[];
  if (isArchive) {
    final candidates = <String, List<String>>{};
    for (final entry in entries) {
      final name = entry['path']! as String;
      if (!(name.contains('/assets/') || name.startsWith('assets/')) ||
          entry['bytes'] == 0) {
        continue;
      }
      candidates
          .putIfAbsent('${entry['bytes']}/${entry['crc32']}', () => [])
          .add(name);
    }
    for (final names in candidates.values.where((value) => value.length > 1)) {
      final original = zipBytes(path, names.first);
      final identical = [names.first];
      for (final name in names.skip(1)) {
        final other = zipBytes(path, name);
        if (equalBytes(original, other)) {
          identical.add(name);
        }
      }
      if (identical.length > 1) duplicateAssets.add(identical);
    }
  }

  final total = entries.fold(0, (sum, entry) => sum + (entry['bytes']! as int));
  final payload = isArchive
      ? entries.fold(
          0,
          (sum, entry) => sum + (entry['zipPayloadBytes']! as int),
        )
      : null;
  entries.sort((a, b) => (b['bytes']! as int).compareTo(a['bytes']! as int));
  stdout.writeln(
    const JsonEncoder.withIndent('  ').convert({
      'artifact': File(path).absolute.path,
      'method': isArchive
          ? 'unzip -v; entry logical and ZIP payload byte lengths; duplicates verified byte-for-byte'
          : 'Dart File.lengthSync sum; regular files; no symlink following',
      if (isArchive) 'fileBytes': File(path).lengthSync(),
      'logicalBytes': total,
      if (payload != null) ...{
        'zipPayloadBytes': payload,
        'zipContainerOverheadBytes': File(path).lengthSync() - payload,
      },
      'groups': groups,
      if (libraries.isNotEmpty) 'libraries': libraries,
      'duplicateAssets': duplicateAssets,
      'entryCount': entries.length,
      'largestEntries': entries.take(30).toList(),
      'assetEntries': entries.where((entry) {
        final name = entry['path']! as String;
        return name.contains('/assets/') ||
            name.contains('flutter_assets/') ||
            name.startsWith('NativelyAssets/') ||
            name.startsWith('assets/');
      }).toList(),
    }),
  );
}

void add(
  Map<String, Map<String, int>> groups,
  String key,
  Map<String, Object> entry,
) {
  final group = groups.putIfAbsent(key, () => {'bytes': 0});
  group['bytes'] = group['bytes']! + (entry['bytes']! as int);
  if (entry.containsKey('zipPayloadBytes')) {
    group['zipPayloadBytes'] =
        (group['zipPayloadBytes'] ?? 0) + (entry['zipPayloadBytes']! as int);
  }
}

bool equalBytes(List<int> first, List<int> second) {
  if (first.length != second.length) return false;
  for (var index = 0; index < first.length; index++) {
    if (first[index] != second[index]) return false;
  }
  return true;
}

List<int> zipBytes(String archive, String name) {
  final result = Process.runSync('unzip', [
    '-p',
    archive,
    name,
  ], stdoutEncoding: null);
  if (result.exitCode != 0) throw StateError('${result.stderr}');
  return result.stdout as List<int>;
}

String androidGroup(String path) {
  if (path.startsWith('BUNDLE-METADATA/')) {
    return 'Build metadata (not device payload)';
  }
  if (path.startsWith('base/lib/') || path.startsWith('lib/')) {
    return 'Native libraries';
  }
  if (path.startsWith('base/dex/') ||
      RegExp(r'^classes\d*\.dex$').hasMatch(path)) {
    return 'DEX';
  }
  if (path.startsWith('base/assets/') || path.startsWith('assets/')) {
    return 'Assets';
  }
  if (path.startsWith('base/res/') ||
      path == 'base/resources.pb' ||
      path.startsWith('res/') ||
      path == 'resources.arsc') {
    return 'Resources';
  }
  return 'Other (manifest, signatures, root and bundle configuration)';
}

String iosGroup(String path) {
  if (path.startsWith('Frameworks/Flutter.framework/')) {
    return 'Flutter runtime framework';
  }
  if (path == 'Frameworks/App.framework/App') return 'Dart AOT executable';
  if (path == 'Runner') return 'Runner native executable';
  if (path.startsWith('NativelyAssets/')) return 'Natively assets';
  if (path.startsWith('Frameworks/App.framework/')) {
    return 'App framework resources/assets';
  }
  if (path.startsWith('Frameworks/')) return 'Other frameworks';
  return 'Other application resources/signing';
}
