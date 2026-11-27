/// A deterministic strategy mapping each font size to a scaled logical size.
///
/// Text applies this independently to the root font and every attributed run on
/// Android and iOS. It does not reduce nonlinear strategies to an average scale.
abstract class TextScaler {
  const TextScaler();

  /// Multiplies each font size by the supplied nonnegative factor.
  /// Text validates that resolved sizes are finite/nonnegative before native use.
  const factory TextScaler.linear(double textScaleFactor) = _LinearTextScaler;

  /// Identity scaling: each font size is unchanged.
  static const TextScaler noScaling = _LinearTextScaler(1);

  /// Returns the scaled logical size for this font size. Custom strategies must
  /// be deterministic; Text resolves rich runs independently with this method.
  double scale(double fontSize);

  /// Compatibility estimate; not authoritative for nonlinear strategies.
  /// Use scale for actual native measurement and rendering inputs.
  @Deprecated('Use scale(fontSize) for nonlinear text scaling.')
  double get textScaleFactor;

  /// Bounds each scaled result relative to its input font size.
  /// Defaults to 0 through infinity (no restriction). Invalid/negative bounds
  /// throw ArgumentError; equal bounds produce a linear scaler.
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
