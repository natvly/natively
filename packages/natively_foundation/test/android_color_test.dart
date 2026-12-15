import 'package:natively_foundation/natively_foundation.dart';
import 'package:test/test.dart';

void main() {
  const fallback = Color(0xFF102030);
  const system = Color.androidSystem(
    AndroidSystemColor.surface,
    fallback: fallback,
  );

  test('Android descriptions round trip every public catalog entry', () {
    final colors = <Color>[
      for (final role in AndroidSystemColor.values)
        for (final appearance in AndroidColorAppearance.values)
          Color.androidSystem(role, appearance: appearance, fallback: fallback),
      for (final palette in AndroidSystemPalette.values)
        for (final shade in AndroidSystemShade.values)
          Color.androidPalette(palette, shade, fallback: fallback),
      for (final role in AndroidThemeColor.values)
        Color.androidTheme(role, fallback: fallback),
    ];
    for (final color in colors) {
      final restored = decodeColorRecord(color.toColorRecord());
      expect(restored, color);
      expect(restored.hashCode, color.hashCode);
      expect(color.requiresAndroidColorHost, isTrue);
    }
  });

  test(
    'native intent is retained while only the opposite side is selected',
    () {
      expect(system.forColorPlatform(android: true), system);
      expect(system.forColorPlatform(android: false), fallback);
      const paired = Color.androidSystem(
        AndroidSystemColor.onSurface,
        fallback: Color.iosSystem(IOSSystemColor.label, fallback: fallback),
      );
      expect(
        paired.forColorPlatform(android: false),
        const Color.iosSystem(IOSSystemColor.label, fallback: fallback),
      );
      expect(
        paired.forColorPlatform(android: true).requiresAndroidColorHost,
        isTrue,
      );
    },
  );

  test('fallback transformations match independent simple arithmetic', () {
    expect(system.withValues(alpha: .5).forColorPlatform(android: false).a, .5);
    final blend = Color.lerp(system, const Color(0xFF304050), .5)!;
    expect(blend.forColorPlatform(android: false).toARGB32(), 0xFF203040);
    expect(
      blend.forColorPlatform(android: true).requiresAndroidColorHost,
      isTrue,
    );
  });

  test('all unresolved numeric reads require an explicit snapshot', () {
    expect(() => system.a, throwsStateError);
    expect(() => system.r, throwsStateError);
    expect(() => system.g, throwsStateError);
    expect(() => system.b, throwsStateError);
    expect(() => system.toARGB32(), throwsStateError);
    expect(() => system.computeLuminance(), throwsStateError);
  });

  test(
    'native identity distinguishes role, appearance, family and fallback',
    () {
      expect(system, isNot(const Color(0)));
      expect(
        system,
        isNot(
          const Color.androidSystem(
            AndroidSystemColor.surface,
            appearance: AndroidColorAppearance.dark,
            fallback: fallback,
          ),
        ),
      );
      expect(
        system,
        isNot(
          const Color.androidTheme(
            AndroidThemeColor.surface,
            fallback: fallback,
          ),
        ),
      );
    },
  );

  test('unrecognized native records fail before platform access', () {
    for (final record in [
      [1, 6, 'madeUp', 'system', 0],
      [1, 6, 'surface', 'automatic', 0],
      [1, 7, 'accent1', 'shade150', 0],
      [1, 8, 'madeUp', 0],
      [1, 8, 'surface', 0, 0],
    ]) {
      expect(() => decodeColorRecord(record), throwsFormatException);
    }
  });
}
