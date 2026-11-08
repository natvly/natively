/// A deterministic strategy mapping each font size to a scaled logical size.
///
/// Text applies this independently to the root font and every attributed run on
/// Android and iOS. It does not reduce nonlinear strategies to an average scale.
abstract class TextScaler {
  const TextScaler();

  const factory TextScaler.linear(double textScaleFactor) = _LinearTextScaler;

  static const TextScaler noScaling = _LinearTextScaler(1);

  double scale(double fontSize);

  @Deprecated('Use scale(fontSize) for nonlinear text scaling.')
  double get textScaleFactor;

  TextScaler clamp({
    double minScaleFactor = 0,
    double maxScaleFactor = double.infinity,
  }) {
    _validateScaleBounds(minScaleFactor, maxScaleFactor);
    if (minScaleFactor == 0 && maxScaleFactor == double.infinity) return this;
    if (minScaleFactor == maxScaleFactor) {
      return TextScaler.linear(minScaleFactor);
    }

    return _ClampedTextScaler(this, minScaleFactor, maxScaleFactor);
  }
}

class _LinearTextScaler extends TextScaler {
  const _LinearTextScaler(this.factor) : assert(factor >= 0);

  final double factor;

  @override
  double get textScaleFactor => factor;

  @override
  double scale(double fontSize) => fontSize * factor;

  @override
  TextScaler clamp({
    double minScaleFactor = 0,
    double maxScaleFactor = double.infinity,
  }) {
    _validateScaleBounds(minScaleFactor, maxScaleFactor);
    final clamped = factor.clamp(minScaleFactor, maxScaleFactor);

    return clamped == factor ? this : TextScaler.linear(clamped);
  }

  @override
  bool operator ==(Object other) =>
      other is _LinearTextScaler && other.factor == factor;

  @override
  int get hashCode => factor.hashCode;
}

class _ClampedTextScaler extends TextScaler {
  const _ClampedTextScaler(this.scaler, this.minimum, this.maximum);

  final TextScaler scaler;
  final double minimum;
  final double maximum;

  @override
  double get textScaleFactor =>
      // The estimate exists for compatibility; Text never uses it for shaping.
      // ignore: deprecated_member_use_from_same_package
      scaler.textScaleFactor.clamp(minimum, maximum);

  @override
  double scale(double fontSize) =>
      scaler.scale(fontSize).clamp(minimum * fontSize, maximum * fontSize);

  @override
  bool operator ==(Object other) =>
      other is _ClampedTextScaler &&
      other.scaler == scaler &&
      other.minimum == minimum &&
      other.maximum == maximum;

  @override
  int get hashCode => Object.hash(scaler, minimum, maximum);
}

/// Shared validation before resolved native sizes enter paint or metric keys.
double validatedScaledFontSize(TextScaler scaler, double size) {
  if (!size.isFinite || size < 0) throw ArgumentError.value(size, 'fontSize');
  final result = scaler.scale(size);
  if (!result.isFinite || result < 0) {
    throw ArgumentError.value(result, 'scaled fontSize');
  }
  return result;
}

void _validateScaleBounds(double minimum, double maximum) {
  if (!minimum.isFinite || minimum < 0 || maximum.isNaN || maximum < minimum) {
    throw ArgumentError('Invalid text scale bounds.');
  }
}
