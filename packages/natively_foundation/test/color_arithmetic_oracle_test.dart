import 'dart:convert';
import 'dart:io';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:test/test.dart';

void main() {
  final fixture =
      jsonDecode(
            (File('test/fixtures/flutter_color_arithmetic.json').existsSync()
                    ? File('test/fixtures/flutter_color_arithmetic.json')
                    : File(
                        'packages/natively_foundation/test/fixtures/flutter_color_arithmetic.json',
                      ))
                .readAsStringSync(),
          )
          as Map<String, Object?>;

  void matches(Color actual, Object? data) {
    final expected = data as List<Object?>;
    for (final pair in [
      (actual.a, expected[0]),
      (actual.r, expected[1]),
      (actual.g, expected[2]),
      (actual.b, expected[3]),
    ]) {
      expect(pair.$1, closeTo((pair.$2 as num).toDouble(), 1e-12));
    }
    expect(actual.colorSpace.index, expected[4]);
    expect(actual.toARGB32(), expected[5]);
  }

  test(
    'constructors, replacement, packing and luminance match pinned source arithmetic',
    () {
      for (final raw in fixture['rows'] as List<Object?>) {
        final row = raw as Map<String, Object?>;
        final color = Color(row['value'] as int);
        matches(color, row['base']);
        matches(color.withAlpha(101), row['alpha']);
        matches(color.withRed(301), row['red']);
        matches(color.withGreen(-1), row['green']);
        matches(color.withBlue(45), row['blue']);
        matches(color.withOpacity(.375), row['opacity']);
        expect(
          color.computeLuminance(),
          closeTo((row['luminance'] as num).toDouble(), 1e-12),
        );
      }
    },
  );

  test('source-over and interpolation match pinned source arithmetic', () {
    const a = Color.from(alpha: .7, red: .11, green: .22, blue: .33);
    const b = Color.from(alpha: .4, red: .9, green: .8, blue: .7);
    final expected = fixture['operations'] as Map<String, Object?>;
    matches(Color.alphaBlend(a, b), expected['blend']);
    matches(a.withValues(alpha: .31, red: .88), expected['values']);
    for (final t in [-.3, 0.0, .2, .5, 1.0, 1.4]) {
      matches(Color.lerp(a, b, t)!, expected['lerp$t']);
    }
    matches(Color.lerp(null, a, .4)!, expected['nullLeft']);
    matches(Color.lerp(a, null, .4)!, expected['nullRight']);
  });
}
