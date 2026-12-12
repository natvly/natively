import 'package:natively_foundation/natively_foundation.dart';
import 'package:test/test.dart';

void main() {
  test('swatch diagnostics name the type and primary value', () {
    expect(
      Colors.red.toString(),
      'MaterialColor(primary value: Color(alpha: 1.0000, red: 0.9569, green: 0.2627, blue: 0.2118, colorSpace: ColorSpace.sRGB))',
    );
  });

  test('integer constructors mask independently and preserve const use', () {
    const color = Color.fromARGB(511, 256, -1, 128);
    expect(color.toARGB32(), 0xff00ff80);
    expect(const Color(0x1ff00ff80), color);
    expect(const Color.fromRGBO(255, 0, 0, .5).a, .5);
  });

  test('floating components are not quantized by modern operations', () {
    const color = Color.from(
      alpha: .123456,
      red: .234567,
      green: .345678,
      blue: .456789,
    );
    expect(color.a, .123456);
    expect(color.withValues(red: .111111).r, .111111);
    expect(color.withValues(red: .111111).a, .123456);
    expect(color.toARGB32(), 0x1f3c5874);
  });

  test('P3 red converts to extended sRGB rather than relabeling', () {
    const red = Color.from(
      alpha: 1,
      red: 1,
      green: 0,
      blue: 0,
      colorSpace: ColorSpace.displayP3,
    );
    final extended = red.withValues(colorSpace: ColorSpace.extendedSRGB);
    // CSS Color 4 reference matrices, D65 Display P3 red -> linear sRGB.
    expect(extended.r, closeTo(1.09306636, 1e-7));
    expect(extended.g, closeTo(-.22674197, 1e-7));
    expect(extended.b, closeTo(-.15013458, 1e-7));
    final roundTrip = extended.withValues(colorSpace: ColorSpace.displayP3);
    expect(roundTrip.r, closeTo(1, 1e-7));
    expect(roundTrip.g, closeTo(0, 1e-7));
    expect(roundTrip.b, closeTo(0, 1e-7));
  });

  test(
    'source-over and nullable interpolation use unpremultiplied components',
    () {
      final blend = Color.alphaBlend(
        const Color.from(alpha: .5, red: 1, green: 0, blue: 0),
        const Color(0xff0000ff),
      );
      expect(blend.a, 1);
      expect(blend.r, .5);
      expect(blend.b, .5);
      expect(Color.lerp(null, const Color(0xffff0000), .25)!.a, .25);
      expect(Color.lerp(null, null, .5), isNull);
      expect(
        Color.lerp(const Color(0xff000000), const Color(0xffffffff), .5)!.r,
        .5,
      );
    },
  );

  test('relative luminance follows the declared primaries', () {
    expect(const Color(0xff000000).computeLuminance(), 0);
    expect(const Color(0xffffffff).computeLuminance(), closeTo(1, 1e-12));
    expect(const Color(0xffff0000).computeLuminance(), .2126);
    expect(
      const Color.from(
        alpha: 1,
        red: 1,
        green: 0,
        blue: 0,
        colorSpace: ColorSpace.displayP3,
      ).computeLuminance(),
      closeTo(.2289745640697488, 1e-12),
    );
  });

  test(
    'adaptive transforms retain identity and reject implicit numeric reads',
    () {
      const source = Color.iosSystem(
        IOSSystemColor.label,
        fallback: Color(0xff102030),
      );
      final transformed = source.withValues(alpha: .5);
      expect(transformed, source.withValues(alpha: .5));
      expect(transformed.hashCode, source.withValues(alpha: .5).hashCode);
      expect(() => transformed.a, throwsStateError);
      expect(() => transformed.toARGB32(), throwsStateError);
      expect(() => source.colorSpace, throwsStateError);
      expect(transformed.toString(), contains('label'));
      expect(
        () => Color.lerp(source, const Color(0xffffffff), .5),
        returnsNormally,
      );
    },
  );

  test('Material defaults, shade maps and collection membership', () {
    expect(Colors.red.toARGB32(), 0xfff44336);
    expect(Colors.green.toARGB32(), 0xff4caf50);
    expect(Colors.blue.toARGB32(), 0xff2196f3);
    expect(Colors.red.shade50.toARGB32(), 0xffffebee);
    expect(Colors.grey[350]!.toARGB32(), 0xffd6d6d6);
    expect(Colors.grey[850]!.toARGB32(), 0xff303030);
    expect(Colors.primaries.length, 18);
    expect(Colors.accents.length, 16);
    expect(Colors.primaries.contains(Colors.grey), isFalse);
    expect(Colors.redAccent.shade700.toARGB32(), 0xffd50000);
  });

  test('swatch equality and hashing do not depend on insertion order', () {
    const first = ColorSwatch<int>(0xff000000, {
      1: Color(0xff000001),
      2: Color(0xff000002),
    });
    const second = ColorSwatch<int>(0xff000000, {
      2: Color(0xff000002),
      1: Color(0xff000001),
    });
    expect(first, second);
    expect(first.hashCode, second.hashCode);
    expect(first[3], isNull);
    expect(ColorSwatch.lerp(first, second, .5)![1], const Color(0xff000001));
  });
}
