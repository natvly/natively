import 'package:natively/natively.dart';
import 'package:test/test.dart';

void main() {
  test(
    'canonical API exposes the complete color model without transport helpers',
    () {
      const wide = Color.from(
        alpha: .5,
        red: 1,
        green: .2,
        blue: .3,
        colorSpace: ColorSpace.displayP3,
      );
      const adaptive = Color.iosSystem(
        IOSSystemColor.label,
        fallback: Colors.grey,
      );
      final Future<Color> Function(BuildContext, Color) snapshot = resolveColor;
      expect(snapshot, isNotNull);
      expect(wide.colorSpace, ColorSpace.displayP3);
      expect(() => adaptive.toARGB32(), throwsStateError);
      const MaterialColor swatch = Colors.red;
      const MaterialAccentColor accent = Colors.redAccent;
      const ColorSwatch<int> generic = swatch;
      expect(generic[500]!.toARGB32(), 0xfff44336);
      expect(accent.shade200.toARGB32(), 0xffff5252);
    },
  );
}
