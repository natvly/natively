// Recorded inputs contain API names, release facts and condition annotations,
// never artwork. --import reads Apple's public app, not an OS-private inventory.
import 'dart:convert';
import 'dart:io';

const snapshotPath = 'tool/icon_catalogues/sf_symbols.json';
const resources =
    '/System/Library/CoreServices/CoreGlyphs.bundle/Contents/Resources';
const appleDownload =
    'https://devimages-cdn.apple.com/design/resources/download/SF-Symbols-27.dmg';
const legacyOnlyReason =
    'legacy-only alias absent from Apple public release inventory; '
    'no published iOS introduction';

const _reserved = {
  'abstract',
  'as',
  'assert',
  'async',
  'augment',
  'await',
  'base',
  'break',
  'case',
  'catch',
  'class',
  'const',
  'continue',
  'covariant',
  'default',
  'deferred',
  'do',
  'dynamic',
  'else',
  'enum',
  'export',
  'extends',
  'extension',
  'external',
  'factory',
  'false',
  'final',
  'finally',
  'for',
  'Function',
  'get',
  'hide',
  'if',
  'implements',
  'import',
  'in',
  'inout',
  'interface',
  'is',
  'late',
  'library',
  'mixin',
  'native',
  'new',
  'null',
  'of',
  'on',
  'operator',
  'out',
  'part',
  'patch',
  'required',
  'rethrow',
  'return',
  'sealed',
  'set',
  'show',
  'source',
  'static',
  'super',
  'switch',
  'sync',
  'this',
  'throw',
  'true',
  'try',
  'type',
  'typedef',
  'var',
  'void',
  'when',
  'while',
  'with',
  'yield',
  'SFSymbols',
};

String command(String executable, List<String> args) {
  final result = Process.runSync(executable, args);
  if (result.exitCode != 0) throw StateError('${result.stderr}');
  return (result.stdout as String).trim();
}

String identifier(String name) {
  final parts = name.split(RegExp(r'[^a-zA-Z0-9]+')).where((p) => p.isNotEmpty);
  if (parts.isEmpty) throw StateError('Empty symbol identifier: $name');
  final value = parts.first + parts.skip(1).map(_capitalized).join();
  return _reserved.contains(value) || RegExp(r'^\d').hasMatch(value)
      ? 'symbol${_capitalized(value)}'
      : value;
}

String _capitalized(String value) =>
    '${value[0].toUpperCase()}${value.substring(1)}';

/// Retained identifiers win. New collisions get an injective UTF-8 name suffix;
/// ordering is explicit, independent of plist/dictionary iteration order.
Map<String, String> assignIdentifiers(
  Iterable<String> names, {
  Map<String, String> retained = const {},
}) {
  final sorted = names.toList()..sort();
  final result = <String, String>{};
  final used = <String>{};
  for (final name in sorted.where(retained.containsKey)) {
    final id = retained[name]!;
    if (!RegExp(r'^[a-zA-Z][a-zA-Z0-9]*$').hasMatch(id) || !used.add(id)) {
      throw StateError('Invalid retained identifier: $name => $id');
    }
    result[name] = id;
  }
  for (final name in sorted.where((name) => !retained.containsKey(name))) {
    var id = identifier(name);
    while (!used.add(id)) {
      id +=
          'Name${utf8.encode(name).map((b) => b.toRadixString(16).padLeft(2, '0')).join()}';
    }
    result[name] = id;
  }
  return result;
}

/// The public app's release inventory establishes eligibility. Alias and usage
/// annotations never remove an eligible name or rewrite its resource identity.
List<Map<String, dynamic>> importEntries(
  Map<String, dynamic> source, {
  List<Map<String, dynamic>> previous = const [],
}) {
  final symbols = source['symbols'] as Map;
  final releases = source['releases'] as Map;
  final aliases = source['aliases'] as Map;
  final legacy = source['legacyAliases'] as Map;
  final restrictions = source['usageRestrictions'] as Map;
  final inventory = {
    ...symbols.keys.cast<String>(),
    ...aliases.keys.cast<String>(),
    ...legacy.keys.cast<String>(),
  };
  final names = inventory.toList()..sort();
  final identifiers = assignIdentifiers(
    symbols.keys.cast<String>(),
    retained: {
      for (final entry in previous)
        if ((entry['excluded'] as List).isEmpty)
          entry['name'] as String:
              entry['identifier'] as String? ??
              identifier(entry['name'] as String),
    },
  );
  final prior = {for (final entry in previous) entry['name']: entry};
  final entries = <Map<String, dynamic>>[];
  for (final name in names) {
    final published = symbols.containsKey(name);
    final version = published ? releases[symbols[name]] : null;
    if (published &&
        (version is! String ||
            !RegExp(r'^\d+\.\d+(\.\d+)?$').hasMatch(version))) {
      throw StateError('$name has no valid public iOS availability.');
    }
    if (published &&
        prior[name] != null &&
        prior[name]!['introducedIn'] != version) {
      throw StateError(
        'Availability changed for $name; investigate before import.',
      );
    }
    final usage = <String>{};
    final visited = <String>{};
    var target = name;
    while (true) {
      if (!visited.add(target)) {
        throw StateError('Alias cycle at $name');
      }
      if (restrictions[target] != null) {
        usage.add(restrictions[target] as String);
      }
      if (!aliases.containsKey(target)) break;
      target = aliases[target] as String;
    }
    if (!symbols.containsKey(target)) {
      throw StateError('Alias target missing: $name => $target');
    }
    entries.add({
      'name': name,
      'introducedIn': version,
      if (published) 'identifier': identifiers[name],
      if (prior[name]?['legacyIdentifier'] == true ||
          (prior[name] != null &&
              !prior[name]!.containsKey('identifier') &&
              (prior[name]!['excluded'] as List).isEmpty))
        'legacyIdentifier': true,
      if (aliases.containsKey(name)) 'aliasOf': aliases[name],
      if (usage.isNotEmpty) 'restrictedTo': usage.toList()..sort(),
      'excluded': published ? <String>[] : [legacyOnlyReason],
    });
  }
  // Import must never silently drop a previously published API.
  for (final entry in previous.where((e) => (e['excluded'] as List).isEmpty)) {
    if (!symbols.containsKey(entry['name'])) {
      throw StateError('Public symbol removed: ${entry['name']}');
    }
  }
  return entries;
}

Map<String, dynamic> readAppleInputs(String app, String diskImage) {
  dynamic plist(String path) =>
      jsonDecode(command('plutil', ['-convert', 'json', '-o', '-', path]));
  String digest(String path) =>
      command('shasum', ['-a', '256', path]).split(' ').first;
  final metadata = '$app/Contents/Resources/Metadata';
  final info = plist('$app/Contents/Info.plist') as Map;
  final availability = plist('$metadata/name_availability.plist') as Map;
  final systemAvailability = plist('$resources/name_availability.plist') as Map;
  final restrictions = plist('$resources/symbol_restrictions.strings') as Map;
  final symbols = availability['symbols'] as Map;
  final systemSymbols = systemAvailability['symbols'] as Map;
  // The supplement may annotate published names, never admit private names.
  if (systemSymbols.length != symbols.length ||
      symbols.keys.any((n) => systemSymbols[n] != symbols[n])) {
    throw StateError(
      'Public app / system restriction baseline differs; investigate the supplement.',
    );
  }
  const prefix =
      'This symbol may not be modified and may only be used to refer to ';
  final usage = <String, String>{};
  for (final name in restrictions.keys.cast<String>().toList()..sort()) {
    final condition = (restrictions[name] as String)
        .replaceAll('\u00a0', ' ')
        .trim();
    if (!symbols.containsKey(name) ||
        !condition.startsWith(prefix) ||
        !condition.endsWith('.')) {
      throw StateError(
        'Unrecognized restriction for $name; preserve and assess before import.',
      );
    }
    usage[name] = condition.substring(prefix.length, condition.length - 1);
  }
  Map<String, dynamic> sorted(Map<dynamic, dynamic> map) => {
    for (final key in map.keys.cast<String>().toList()..sort()) key: map[key],
  };
  final releases = availability['year_to_release'] as Map;
  return {
    'baseline': {
      'publisher': 'Apple Inc.',
      'appVersion': info['CFBundleShortVersionString'],
      'appBuild': info['CFBundleVersion'],
      'download': appleDownload,
      'diskImageSha256': digest(diskImage),
      'copyright': 'Copyright © 2019–2026 Apple Inc. All rights reserved.',
    },
    'sourceBuild': command('sw_vers', ['-buildVersion']),
    'sha256': {
      for (final file in [
        'name_availability.plist',
        'name_aliases.strings',
        'legacy_aliases.strings',
      ])
        'app/$file': digest('$metadata/$file'),
      'CoreGlyphs/symbol_restrictions.strings': digest(
        '$resources/symbol_restrictions.strings',
      ),
      'CoreGlyphs/name_availability.plist': digest(
        '$resources/name_availability.plist',
      ),
    },
    'sourceData': {
      'symbols': sorted(symbols),
      'releases': {
        for (final year in releases.keys.cast<String>().toList()..sort())
          year: (releases[year] as Map)['iOS'],
      },
      'aliases': sorted(plist('$metadata/name_aliases.strings') as Map),
      'legacyAliases': sorted(plist('$metadata/legacy_aliases.strings') as Map),
      'usageRestrictions': usage,
    },
  };
}

Map<String, String> generate(Map<String, dynamic> input) {
  final entries = (input['entries'] as List).cast<Map<String, dynamic>>();
  final baseline = input['baseline'] as Map;
  final admitted = entries
      .where((e) => (e['excluded'] as List).isEmpty)
      .toList();
  final header =
      '// GENERATED by tool/generate_sf_symbols.dart. Do not edit.\n'
      '// Apple SF Symbols ${baseline['appVersion']} (${baseline['appBuild']}); names/availability only.\n'
      '// ${baseline['copyright']} No artwork is bundled.\n'
      '${(input['sha256'] as Map).entries.map((e) => '// ${e.key}: ${e.value}\n').join()}';
  final dart = StringBuffer('''$header// dart format off
part of 'icon.dart';

/// Public Apple SF Symbols, including aliases and localized/directional names.
/// UIKit owns rendering/adaptation except existing explicit fixed pairs.
/// Availability is checked on device; admission does not grant usage rights.
/// See tool/icon_catalogues/README.md for Apple usage conditions and provenance.
abstract final class SFSymbols {
''');
  final swift = StringBuffer('''${header}import Foundation

// Shared by resolution and the catalogue sweep. No symbol artwork is bundled.
enum NativelySymbolCatalogue {
    static let introduced: [String: String] = {
        // Store names as text grouped by version to keep Swift from compiling
        // a dictionary literal with thousands of separate expressions.
        let groups: [(String, String)] = [
''');
  final swiftNamesByVersion = <String, List<String>>{};
  for (final entry in admitted) {
    final name = entry['name'] as String;
    final version = entry['introducedIn'] as String;
    dart.writeln('  /// `$name` — available since iOS $version.');
    if (entry['aliasOf'] != null) {
      dart.writeln(
        '  /// Native alias of `${entry['aliasOf']}`; the selected name is preserved.',
      );
    }
    if (entry['restrictedTo'] != null) {
      dart.writeln(
        '  /// Apple usage condition: unmodified, only to refer to ${(entry['restrictedTo'] as List).join('; ')}.',
      );
      dart.writeln(
        '  /// Apple SF Symbols terms/HIG apply; technical availability is not permission.',
      );
    }
    dart.writeln(
      "  static const ${entry['identifier']} = SFSymbol._('$name', introducedIn: '$version'${name == 'arrow.backward' ? ", leftToRight: 'arrow.left', rightToLeft: 'arrow.right'" : ''});",
    );
    if (name.contains('\n') || name.contains('\r')) {
      throw StateError('SF Symbol names cannot span multiple lines.');
    }
    final swiftName = name.replaceAll(r'\', r'\\').replaceAll('"', r'\"');
    swiftNamesByVersion.putIfAbsent(version, () => []).add(swiftName);
  }
  dart.writeln('}');
  for (final MapEntry(key: version, value: names)
      in swiftNamesByVersion.entries) {
    swift.writeln('            ("$version", """');
    for (final name in names) {
      swift.writeln('            $name');
    }
    swift.writeln('            """),');
  }
  swift.write('''        ]

        var versions: [String: String] = [:]
        versions.reserveCapacity(${admitted.length})
        for (version, names) in groups {
            for name in names.utf8.split(separator: UInt8(ascii: "\\n")) {
                versions[String(decoding: name, as: UTF8.self)] = version
            }
        }
        return versions
    }()
}
''');
  final report = StringBuffer('''# SF Symbol inventory reconciliation

Generated from Apple SF Symbols ${baseline['appVersion']} (${baseline['appBuild']}).
${admitted.length} public release-inventory names admitted; ${entries.length - admitted.length} other metadata candidates excluded.
Aliases, usage conditions, localization and native direction do not exclude public names.
See [catalogue contract and source provenance](README.md).

| Name | iOS introduction | Reason |
| --- | --- | --- |
''');
  for (final entry in entries.where(
    (e) => (e['excluded'] as List).isNotEmpty,
  )) {
    report.writeln(
      '| `${entry['name']}` | ${entry['introducedIn'] ?? 'not published'} | ${(entry['excluded'] as List).join(', ')} |',
    );
  }
  return {
    'packages/natively_widgets/lib/src/sf_symbols.g.dart': dart.toString(),
    'native/ios/Sources/NativelyIos/NativelySymbolCatalogue.generated.swift':
        swift.toString(),
    'tool/icon_catalogues/SF_SYMBOL_EXCLUSIONS.md': report.toString(),
  };
}

void main(List<String> args) {
  var input =
      jsonDecode(File(snapshotPath).readAsStringSync()) as Map<String, dynamic>;
  if (args.length == 3 && args.first == '--import') {
    final previous = (input['entries'] as List).cast<Map<String, dynamic>>();
    input = readAppleInputs(args[1], args[2]);
    input['entries'] = importEntries(
      input['sourceData'] as Map<String, dynamic>,
      previous: previous,
    );
    final snapshot = File(snapshotPath);
    final content = '${const JsonEncoder.withIndent('  ').convert(input)}\n';
    if (snapshot.readAsStringSync() != content) {
      snapshot.writeAsStringSync(content);
    }
  } else if (args.isNotEmpty &&
      !(args.length == 1 && args.single == '--check')) {
    throw ArgumentError(
      'Use --check or --import /path/to/SF\\ Symbols.app /path/to/download.dmg.',
    );
  }
  final entries = (input['entries'] as List).cast<Map<String, dynamic>>();
  final rebuilt = importEntries(
    input['sourceData'] as Map<String, dynamic>,
    previous: entries,
  );
  if (jsonEncode(rebuilt) != jsonEncode(entries)) {
    throw StateError(
      'Admission snapshot differs from recorded source facts. Re-import.',
    );
  }
  for (final output in generate(input).entries) {
    final file = File(output.key);
    if (args.contains('--check')) {
      if (!file.existsSync() || file.readAsStringSync() != output.value) {
        throw StateError(
          '${output.key} is stale. Run dart run tool/generate_sf_symbols.dart.',
        );
      }
    } else if (!file.existsSync() || file.readAsStringSync() != output.value) {
      file.writeAsStringSync(output.value);
    }
  }
  final admitted = entries.where((e) => (e['excluded'] as List).isEmpty).length;
  stdout.writeln(
    '$admitted SF Symbols; ${entries.length - admitted} explicitly excluded.',
  );
}
