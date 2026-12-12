import 'dart:convert';
import 'dart:io';

import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

import '../../tool/generate_sf_symbols.dart' as sf;

void main() {
  test('both catalogues reproduce exactly from recorded inputs', () {
    for (final tool in ['generate_material_icons', 'generate_sf_symbols']) {
      final result = Process.runSync(Platform.resolvedExecutable, [
        'run',
        'tool/$tool.dart',
        '--check',
      ]);
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    }
  });

  test('SF public entries match admission and availability facts exactly', () {
    final input =
        jsonDecode(
              File('tool/icon_catalogues/sf_symbols.json').readAsStringSync(),
            )
            as Map;
    final records = (input['entries'] as List).cast<Map<String, dynamic>>();
    final source = File(
      'packages/natively_widgets/lib/src/sf_symbols.g.dart',
    ).readAsStringSync();
    final declarations = RegExp(
      r"static const (\w+) = SFSymbol\._\('([^']+)', introducedIn: '([^']+)'(.*?)\);",
    ).allMatches(source).toList();
    final actual = {for (final match in declarations) match[2]!: match[3]!};
    expect(
      actual.length,
      declarations.length,
      reason: 'No duplicate symbol identities',
    );
    expect(declarations.map((m) => m[1]).toSet().length, declarations.length);
    final expected = {
      for (final record in records)
        if ((record['excluded'] as List).isEmpty)
          record['name']: record['introducedIn'],
    };
    expect(actual, expected);

    final swiftSource = File(
      'native/ios/Sources/NativelyIos/NativelySymbolCatalogue.generated.swift',
    ).readAsStringSync();
    final swiftGroups = RegExp(
      r'\("([^"]+)", """\n(.*?)\n\s*"""\),',
      dotAll: true,
    ).allMatches(swiftSource);
    final swiftEntries = [
      for (final group in swiftGroups)
        for (final line in group[2]!.split('\n'))
          MapEntry(jsonDecode('"${line.trimLeft()}"') as String, group[1]!),
    ];
    final swiftVersions = Map.fromEntries(swiftEntries);
    expect(swiftEntries.length, swiftVersions.length);
    expect(swiftVersions, expected);

    expect(actual.length, 9524);
    expect(actual.values, contains('27.0'));
    for (final name in [
      'icloud',
      'chevron.backward',
      'arrow.left',
      '0.circle.ar',
      'checkmark.bubble',
      'checkmark.bubble.fill',
      'checkmark.bubble.rtl',
      'checkmark.bubble.fill.rtl',
      'person.crop.circle.fill.badge.questionmark',
    ]) {
      expect(actual, contains(name));
    }
    expect(SFSymbols.checkmarkBubble.introducedIn, '15.0');
    expect(SFSymbols.checkmarkBubbleFill.introducedIn, '15.0');
    expect(SFSymbols.checkmarkBubbleRtl.introducedIn, '17.0');
    expect(SFSymbols.checkmarkBubbleFillRtl.introducedIn, '17.0');
    expect(SFSymbols.squareAndArrowDown.introducedIn, '13.0');
    expect(SFSymbols.symbol2h.introducedIn, '17.0');
    expect(SFSymbols.arrowBackward.directional, isTrue);
  });

  test(
    'public Apple inventory reconciles independently of admission filters',
    () {
      final input = jsonDecode(File(sf.snapshotPath).readAsStringSync()) as Map;
      final source = input['sourceData'] as Map;
      final entries = (input['entries'] as List).cast<Map<String, dynamic>>();
      final inventory = (source['symbols'] as Map).keys.toSet();
      final candidates = {
        ...inventory,
        ...(source['aliases'] as Map).keys,
        ...(source['legacyAliases'] as Map).keys,
      };
      expect(inventory.length, 9524);
      expect(entries.map((e) => e['name']).toSet(), candidates);
      expect(
        entries
            .where((e) => (e['excluded'] as List).isEmpty)
            .map((e) => e['name'])
            .toSet(),
        inventory,
      );
      final exclusions = entries
          .where((e) => (e['excluded'] as List).isNotEmpty)
          .toList();
      expect(exclusions.length, 53);
      for (final entry in exclusions) {
        expect(entry['introducedIn'], isNull);
        expect(entry['aliasOf'], isNotNull);
        expect(entry['excluded'], [sf.legacyOnlyReason]);
        expect(inventory, isNot(contains(entry['name'])));
      }
      final publicAliases = entries.where(
        (e) => e['aliasOf'] != null && (e['excluded'] as List).isEmpty,
      );
      expect(publicAliases.length, 998);
      expect(
        entries.singleWhere((e) => e['name'] == 'icloud')['restrictedTo'],
        ["Apple’s iCloud service"],
      );
      expect(
        entries.singleWhere(
          (e) => e['name'] == 'person.crop.circle.fill.badge.questionmark',
        )['aliasOf'],
        'person.crop.circle.badge.questionmark.fill',
      );
    },
  );

  test(
    'import round trip and generation are deterministic from recorded Apple facts',
    () {
      final input =
          jsonDecode(File(sf.snapshotPath).readAsStringSync())
              as Map<String, dynamic>;
      final entries = (input['entries'] as List).cast<Map<String, dynamic>>();
      final source = input['sourceData'] as Map<String, dynamic>;
      expect(sf.importEntries(source, previous: entries), entries);
      final shuffled = {
        ...source,
        'symbols': Map.fromEntries(
          (source['symbols'] as Map).entries.toList().reversed,
        ),
        'aliases': Map.fromEntries(
          (source['aliases'] as Map).entries.toList().reversed,
        ),
      };
      expect(
        sf.importEntries(shuffled, previous: entries.reversed.toList()),
        entries,
      );
      for (final output in sf.generate(input).entries) {
        expect(File(output.key).readAsStringSync(), output.value);
      }
      // Frozen from the 6,171 pre-amendment declarations (identifier/name/version).
      final legacy = entries
          .where((e) => e['legacyIdentifier'] == true)
          .toList();
      expect(legacy.length, 6171);
      var digest = 0xcbf29ce484222325;
      for (final entry in legacy) {
        for (final byte in utf8.encode(
          '${entry['identifier']}\t${entry['name']}\t${entry['introducedIn']}\n',
        )) {
          digest = ((digest ^ byte) * 0x100000001b3).toUnsigned(64);
        }
      }
      expect(digest.toRadixString(16), '-6272449368f828df');
    },
  );

  test(
    'names, reserved words and collisions preserve resources deterministically',
    () {
      expect(sf.identifier('0.circle.ar'), 'symbol0CircleAr');
      expect(sf.identifier('case'), 'symbolCase');
      expect(sf.identifier('return'), 'symbolReturn');
      expect(sf.identifier('switch'), 'symbolSwitch');
      expect(sf.identifier('augment'), 'symbolAugment');
      expect(sf.identifier('inout'), 'symbolInout');
      final names = ['a.b', 'aB', '0.circle', 'class', 'a-b'];
      final retained = {'aB': 'aB'};
      final ids = sf.assignIdentifiers(names, retained: retained);
      expect(ids['aB'], 'aB');
      expect(ids.values.toSet().length, names.length);
      expect(ids, sf.assignIdentifiers(names.reversed, retained: retained));
      expect(ids['a.b'], startsWith('aBName'));
      final source = <String, dynamic>{
        'symbols': {
          'arrow.backward': '2020',
          'example.rtl': '2023',
          'case': '2019',
          '0.circle.ar': '2020',
        },
        'releases': {'2019': '13.0', '2020': '14.0', '2023': '17.0'},
        'aliases': {'case': 'example.rtl', 'legacy': 'case'},
        'legacyAliases': {'legacy': 'case'},
        'usageRestrictions': {'example.rtl': 'Apple’s example service'},
      };
      final records = sf.importEntries(source);
      expect(records.where((e) => (e['excluded'] as List).isEmpty).length, 4);
      expect(records.singleWhere((e) => e['name'] == 'case')['restrictedTo'], [
        'Apple’s example service',
      ]);
      expect(
        records.singleWhere((e) => e['name'] == 'case')['introducedIn'],
        '13.0',
        reason: 'Alias keeps its own availability, not the target introduction',
      );
      expect(
        () => sf.importEntries({
          ...source,
          'aliases': {'case': 'case'},
        }),
        throwsStateError,
      );
      expect(
        () => sf.importEntries({...source, 'releases': <String, dynamic>{}}),
        throwsStateError,
      );
      expect(
        () => sf.importEntries(
          source,
          previous: [
            {
              'name': 'removed',
              'introducedIn': '13.0',
              'identifier': 'removed',
              'excluded': <String>[],
            },
          ],
        ),
        throwsStateError,
      );
    },
  );

  test('UIKit-owned names preserve identity for both Dart directions', () {
    for (final symbol in [
      SFSymbols.checkmarkBubble,
      SFSymbols.checkmarkBubbleFill,
      SFSymbols.checkmarkBubbleRtl,
      SFSymbols.symbol0CircleAr,
      SFSymbols.chevronBackward,
      SFSymbols.arrowLeft,
    ]) {
      expect(symbol.directional, isFalse);
      expect(symbol.resolve(TextDirection.ltr), symbol.name);
      expect(symbol.resolve(TextDirection.rtl), symbol.name);
    }
    expect(SFSymbols.arrowBackward.resolve(TextDirection.ltr), 'arrow.left');
    expect(SFSymbols.arrowBackward.resolve(TextDirection.rtl), 'arrow.right');
  });

  test('Material catalogue preserves all pinned identities and mirror flags', () {
    final input =
        jsonDecode(
              File('tool/icon_catalogues/material.json').readAsStringSync(),
            )
            as Map;
    final expected = (input['entries'] as List).cast<List<dynamic>>();
    final source = File(
      'packages/natively_widgets/lib/src/icons.g.dart',
    ).readAsStringSync();
    final declarations = RegExp(
      r"static const (\w+) = IconData\((0x[0-9a-f]+), fontFamily: 'MaterialIcons', fontPackage: 'natively_widgets'(, matchTextDirection: true)?\);",
    ).allMatches(source).toList();
    expect(declarations.length, 8825);
    expect([
      for (final match in declarations)
        [match[1], int.parse(match[2]!), match[3] != null],
    ], expected);
    expect(Icons.home.codePoint, 0xe318);
    expect(Icons.arrow_back.matchTextDirection, isTrue);
    expect(Icons.save.matchTextDirection, isFalse);
  });

  test('every Material code point has a nonzero glyph in the shipped font', () {
    final bytes = File(
      'packages/natively_widgets/assets/MaterialIcons-Regular.otf',
    ).readAsBytesSync();
    final data = bytes.buffer.asByteData(
      bytes.offsetInBytes,
      bytes.lengthInBytes,
    );
    var cmap = -1;
    for (var i = 0; i < data.getUint16(4); i++) {
      final table = 12 + i * 16;
      if (String.fromCharCodes(bytes.sublist(table, table + 4)) == 'cmap') {
        cmap = data.getUint32(table + 8);
      }
    }
    expect(cmap, greaterThan(0));
    final covered = <int>{};
    for (var i = 0; i < data.getUint16(cmap + 2); i++) {
      final record = cmap + 4 + i * 8;
      final platform = data.getUint16(record);
      if (platform != 0 && platform != 3) continue;
      final sub = cmap + data.getUint32(record + 4);
      final format = data.getUint16(sub);
      if (format == 12) {
        for (var g = 0; g < data.getUint32(sub + 12); g++) {
          final group = sub + 16 + g * 12;
          final start = data.getUint32(group);
          final end = data.getUint32(group + 4);
          final glyph = data.getUint32(group + 8);
          for (var code = start; code <= end; code++) {
            if (glyph + code - start != 0) covered.add(code);
          }
        }
      } else if (format == 4) {
        final count = data.getUint16(sub + 6) ~/ 2;
        final ends = sub + 14;
        final starts = ends + 2 * count + 2;
        final deltas = starts + 2 * count;
        final offsets = deltas + 2 * count;
        for (var segment = 0; segment < count; segment++) {
          final delta = data.getInt16(deltas + 2 * segment);
          final offsetAddress = offsets + 2 * segment;
          final offset = data.getUint16(offsetAddress);
          final start = data.getUint16(starts + 2 * segment);
          for (
            var code = start;
            code <= data.getUint16(ends + 2 * segment);
            code++
          ) {
            var glyph = offset == 0
                ? code
                : data.getUint16(offsetAddress + offset + 2 * (code - start));
            if (offset == 0 || glyph != 0) glyph = (glyph + delta) & 0xffff;
            if (glyph != 0) covered.add(code);
          }
        }
      }
    }
    final input =
        jsonDecode(
              File('tool/icon_catalogues/material.json').readAsStringSync(),
            )
            as Map;
    for (final entry in (input['entries'] as List).cast<List<dynamic>>()) {
      expect(
        covered,
        contains(entry[1]),
        reason: '${entry[0]} has no font glyph',
      );
    }
  });
}
