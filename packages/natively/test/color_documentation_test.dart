import 'package:natively/natively.dart';
import 'package:test/test.dart';

void main() {
  test('documented numeric and adaptive declaration examples compile', () {
    const precise = Color.from(
      alpha: .8,
      red: 1,
      green: .2,
      blue: .1,
      colorSpace: ColorSpace.displayP3,
    );
    const label = Color.iosSystem(
      IOSSystemColor.label,
      fallback: Color(0xff102030),
    );
    expect(precise.withValues(alpha: .4).a, .4);
    expect(
      precise.withValues(colorSpace: ColorSpace.sRGB).colorSpace,
      ColorSpace.sRGB,
    );
    final quiet = label.withValues(alpha: .5);
    expect(() => Color.alphaBlend(quiet, Colors.white).a, throwsStateError);
    expect(Colors.red.shade500.toARGB32(), 0xfff44336);
    expect(Colors.blue[100]!.toARGB32(), 0xffbbdefb);
  });
}
