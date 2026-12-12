import 'package:natively_foundation/natively_foundation.dart';

/// Uses the foundation's color math, preserving precision and native roles.
/// The historical helper name remains internal; there is no second ARGB math.
Color? interpolateArgb(Color? a, Color? b, double t) {
  if (a == b) return a;
  return Color.lerp(a, b, t);
}

Color scaleArgbAlpha(Color color, double factor) {
  return Color.lerp(null, color, factor)!;
}
