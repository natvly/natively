import 'dart:convert';
import 'dart:io';

import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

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
    expect(actual, {
      for (final record in records)
        if ((record['excluded'] as List).isEmpty)
          record['name']: record['introducedIn'],
    });
    expect(actual.length, greaterThan(6000));
    expect(
      actual.values,
      contains('27.0'),
      reason: 'Newer symbols are exposed, not silently excluded',
    );
    expect(
      actual,
      isNot(contains('icloud')),
      reason: 'Restricted symbols are not general-purpose entries',
    );
    expect(
      actual,
      isNot(contains('chevron.backward')),
      reason: 'Unverified directional symbols stay deferred',
    );
    expect(
      actual,
      isNot(contains('arrow.left')),
      reason: 'Legacy flippable variants are transport-only',
    );
    expect(
      actual,
      isNot(contains('0.circle.ar')),
      reason: 'Locale variants are not public selections',
    );
    expect(SFSymbols.squareAndArrowDown.introducedIn, '13.0');
    expect(SFSymbols.symbol2h.introducedIn, '17.0');
    expect(SFSymbols.arrowBackward.directional, isTrue);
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
