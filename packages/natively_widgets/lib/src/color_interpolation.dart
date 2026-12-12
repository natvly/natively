import 'package:natively_foundation/natively_foundation.dart';

/// Samples Natively's 8-bit ARGB components. Missing colors fade in place.
Color? interpolateArgb(Color? a, Color? b, double t) {
  if (a == b) return a;
  if (a == null) return scaleArgbAlpha(b!, t);
  if (b == null) return scaleArgbAlpha(a, 1 - t);

  int channel(int from, int to) =>
      (from + (to - from) * t).round().clamp(0, 255);

  return Color(
    (channel(a.alpha, b.alpha) << 24) |
        (channel(a.red, b.red) << 16) |
        (channel(a.green, b.green) << 8) |
        channel(a.blue, b.blue),
  );
}

Color scaleArgbAlpha(Color color, double factor) {
  final alpha = (color.alpha * factor).round().clamp(0, 255);
  return Color((alpha << 24) | (color.value & 0xffffff));
}
