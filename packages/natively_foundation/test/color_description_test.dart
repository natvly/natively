import 'dart:convert';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:test/test.dart';

void main() {
  test('view tint admission rejects only self-referential transformations', () {
    const tint = Color.iosSystem(
      IOSSystemColor.tintColor,
      fallback: Colors.blue,
    );
    expect(tint.canBeIOSViewTint, isTrue);
    expect(tint.withValues(alpha: .5).canBeIOSViewTint, isTrue);
    expect(tint.withValues(red: .3).canBeIOSViewTint, isFalse);
    expect(Color.lerp(tint, Colors.white, .5)!.canBeIOSViewTint, isFalse);
    expect(
      const Color.iosSystem(
        IOSSystemColor.label,
        fallback: tint,
      ).withRed(20).canBeIOSViewTint,
      isTrue,
    );
  });

  const label = Color.iosSystem(
    IOSSystemColor.label,
    fallback: Color(0xff102030),
  );

  test(
    'legacy records remain exact integers; precise values retain doubles',
    () {
      expect(const Color(0xff102030).toColorRecord(), 0xff102030);
      const precise = Color.from(
        alpha: .123456789,
        red: .2,
        green: .3,
        blue: .4,
        colorSpace: ColorSpace.displayP3,
      );
      expect(jsonDecode(jsonEncode(precise.toColorRecord())), [
        1,
        0,
        2,
        .123456789,
        .2,
        .3,
        .4,
      ]);
      expect(
        decodeColorRecord(jsonDecode(jsonEncode(precise.toColorRecord()))),
        precise,
      );
    },
  );

  test('every adaptive operation round trips without reading components', () {
    final operations = [
      label,
      label.withValues(alpha: .5, colorSpace: ColorSpace.displayP3),
      label.withAlpha(128),
      label.withRed(20),
      label.withGreen(30),
      label.withBlue(40),
      label.withOpacity(.7),
      Color.lerp(null, label, .3)!,
      Color.lerp(label, Colors.white, .4)!,
      Color.alphaBlend(label.withValues(alpha: .4), Colors.white),
    ];
    for (final color in operations) {
      final decoded = decodeColorRecord(
        jsonDecode(jsonEncode(color.toColorRecord())),
      );
      expect(decoded, color);
      expect(decoded.resolveAndroidFallback(), color.resolveAndroidFallback());
      expect(() => decoded.a, throwsStateError);
    }
  });

  test('fallback arithmetic uses the authored value, not an iOS table', () {
    expect(
      label.withValues(alpha: .5).resolveAndroidFallback().toARGB32(),
      0x80102030,
    );
    expect(label.withRed(255).resolveAndroidFallback().toARGB32(), 0xffff2030);
    expect(
      label.resolveColorDescription(
        (role, fallback) => const Color(0xffffffff),
      ),
      const Color(0xffffffff),
    );
  });

  test(
    'malformed records reject unknown versions, roles and nonfinite values',
    () {
      for (final record in <Object?>[
        -1,
        0x100000000,
        true,
        [],
        [2, 0, 0, 1, 0, 0, 0],
        [1, 0, 3, 1, 0, 0, 0],
        [1, 0, 0, 1, double.nan, 0, 0],
        [1, 0, 0, 2, 0, 0, 0],
        [1, 1, 'invented', 0],
        [1, 4, null, null, .5],
        [1, 3, 'red', 0, 1.2],
      ]) {
        expect(
          () => decodeColorRecord(record),
          throwsFormatException,
          reason: '$record',
        );
      }
    },
  );
}
