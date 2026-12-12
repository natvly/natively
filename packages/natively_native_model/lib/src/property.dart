// Platform-neutral native property representation for Natively.
//
// Conforms to docs/NODE_MODEL.md, docs/FFI_ABI.md, and ARCHITECTURE.md.

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_geometry/natively_geometry.dart';

/// Sealed base class for platform-neutral typed property values.
///
/// Ensures strong typing across the native boundary without relying on
/// untyped dynamic values, JSON dictionaries, or platform-specific objects.
sealed class NativeValue {
  const NativeValue();

  /// Creates a boolean property value.
  const factory NativeValue.bool(bool value) = NativeBoolValue;

  /// Creates an integer property value.
  const factory NativeValue.int(int value) = NativeIntValue;

  /// Creates a floating-point property value.
  const factory NativeValue.double(double value) = NativeDoubleValue;

  /// Creates a string property value.
  const factory NativeValue.string(String value) = NativeStringValue;

  /// Creates a [Rect] property value.
  const factory NativeValue.rect(Rect value) = NativeRectValue;

  /// Creates a [Size] property value.
  const factory NativeValue.size(Size value) = NativeSizeValue;

  /// Creates an ARGB color property value stored as a 32-bit unsigned integer.
  const factory NativeValue.color(int argb) = NativeColorValue;

  /// Preserves a floating-point or adaptive color through the native boundary.
  const factory NativeValue.colorValue(Color value) =
      NativeColorDescriptionValue;

  /// Chooses the existing scalar record only when it is lossless.
  factory NativeValue.fromColor(Color value) => value.isLegacyColor
      ? NativeValue.color(value.toARGB32())
      : NativeValue.colorValue(value);

  /// Creates an attributed text property value.

  const factory NativeValue.attributedText(NativeAttributedText value) =
      NativeAttributedTextValue;

  /// Creates the mutation-only sentinel used to clear a host property.
  ///
  /// This value must not appear in desired [NativeNode] property state; omit the
  /// property key there instead.
  const factory NativeValue.nullValue() = NativeNullValue;

  /// Whether this value represents the explicit host-property clear sentinel.
  bool get isNull => this is NativeNullValue;
}

/// A boolean property value.
final class NativeBoolValue extends NativeValue {
  const NativeBoolValue(this.value);

  final bool value;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NativeBoolValue && other.value == value);

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'NativeBoolValue($value)';
}

/// An integer property value.
final class NativeIntValue extends NativeValue {
  const NativeIntValue(this.value);

  final int value;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NativeIntValue && other.value == value);

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'NativeIntValue($value)';
}

/// A double-precision floating-point property value.
final class NativeDoubleValue extends NativeValue {
  const NativeDoubleValue(this.value);

  final double value;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NativeDoubleValue && other.value == value);

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'NativeDoubleValue($value)';
}

/// A string property value.
final class NativeStringValue extends NativeValue {
  const NativeStringValue(this.value);

  final String value;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NativeStringValue && other.value == value);

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'NativeStringValue("$value")';
}

/// A [Rect] property value.
final class NativeRectValue extends NativeValue {
  const NativeRectValue(this.value);

  final Rect value;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NativeRectValue && other.value == value);

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'NativeRectValue($value)';
}

/// A [Size] property value.
final class NativeSizeValue extends NativeValue {
  const NativeSizeValue(this.value);

  final Size value;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NativeSizeValue && other.value == value);

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'NativeSizeValue($value)';
}

/// An ARGB color property value stored as an integer.
final class NativeColorValue extends NativeValue {
  const NativeColorValue(this.argb);

  final int argb;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NativeColorValue && other.argb == argb);

  @override
  int get hashCode => argb.hashCode;

  @override
  String toString() =>
      'NativeColorValue(0x${argb.toRadixString(16).padLeft(8, '0').toUpperCase()})';
}

/// Lossless color value; legacy colors may still use [NativeColorValue].
final class NativeColorDescriptionValue extends NativeValue {
  const NativeColorDescriptionValue(this.value);

  final Color value;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NativeColorDescriptionValue &&
          (other.value == value ||
              _sameColorRecord(
                value.toColorRecord(),
                other.value.toColorRecord(),
              ));

  @override
  int get hashCode => _colorRecordHash(value.toColorRecord());
}

// Native paint identity excludes Dart swatch subclasses and unused shade maps.
// Both transports carry the same canonical color record, including its source
// role and fallback. Ordinary Color equality keeps its public runtime-type rule.
bool _sameColorRecord(Object? left, Object? right) {
  if (identical(left, right) || left == right) return true;
  if (left is! List<Object?> ||
      right is! List<Object?> ||
      left.length != right.length) {
    return false;
  }
  for (var index = 0; index < left.length; index++) {
    if (!_sameColorRecord(left[index], right[index])) return false;
  }
  return true;
}

int _colorRecordHash(Object? record) => record is List<Object?>
    ? Object.hashAll(record.map(_colorRecordHash))
    : record.hashCode;

/// A styled run of characters within a [NativeAttributedText].
class NativeTextRun {
  /// Creates a native text run.
  const NativeTextRun({
    required this.start,
    required this.end,
    this.fontSize = 14.0,
    this.fontWeight = 400,
    this.fontStyle = 0,
    this.fontFamily,
    this.color,
    this.colorValue,
  });

  /// The UTF-16 code unit offset at which this run begins (inclusive).
  final int start;

  /// The UTF-16 code unit offset at which this run ends (exclusive).
  final int end;

  /// Font size in logical points.
  final double fontSize;

  /// Numeric font weight (100..900, 400 normal, 700 bold).
  final int fontWeight;

  /// Numeric font style (0 normal, 1 italic).
  final int fontStyle;

  /// Font family name, or null for the platform default.
  final String? fontFamily;

  /// 32-bit ARGB color integer, or null if unset.
  final int? color;

  /// Lossless alternative to the legacy integer. Do not supply both fields.
  final Color? colorValue;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NativeTextRun &&
          other.start == start &&
          other.end == end &&
          other.fontSize == fontSize &&
          other.fontWeight == fontWeight &&
          other.fontStyle == fontStyle &&
          other.fontFamily == fontFamily &&
          ((other.color == color && other.colorValue == colorValue) ||
              _sameColorRecord(
                other.colorValue?.toColorRecord() ?? other.color,
                colorValue?.toColorRecord() ?? color,
              )));

  @override
  int get hashCode => Object.hash(
    start,
    end,
    fontSize,
    fontWeight,
    fontStyle,
    fontFamily,
    _colorRecordHash(colorValue?.toColorRecord() ?? color),
  );

  @override
  String toString() =>
      'NativeTextRun(range: $start..$end, fontSize: $fontSize, '
      'fontWeight: $fontWeight, fontStyle: $fontStyle, '
      'fontFamily: $fontFamily, color: $color)';
}

/// An immutable string of text with styled [runs].
class NativeAttributedText {
  /// Creates an attributed text payload.
  const NativeAttributedText({required this.text, this.runs = const []});

  /// The full plain text.
  final String text;

  /// The styled runs over [text].
  final List<NativeTextRun> runs;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! NativeAttributedText ||
        other.text != text ||
        other.runs.length != runs.length) {
      return false;
    }
    for (var i = 0; i < runs.length; i++) {
      if (runs[i] != other.runs[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(text, Object.hashAll(runs));

  @override
  String toString() => 'NativeAttributedText(text: $text, runs: $runs)';
}

/// An attributed text property value.
final class NativeAttributedTextValue extends NativeValue {
  const NativeAttributedTextValue(this.value);

  final NativeAttributedText value;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NativeAttributedTextValue && other.value == value);

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'NativeAttributedTextValue($value)';
}

/// The explicit mutation-only sentinel for clearing a host property.
///
/// Desired `NativeNode.properties` state represents an unset property by
/// omitting its key. The diff engine emits this value only in a
/// `SetPropertyMutation` when a previously committed property is removed.
final class NativeNullValue extends NativeValue {
  const NativeNullValue();

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is NativeNullValue;

  @override
  int get hashCode => 0;

  @override
  String toString() => 'NativeNullValue()';
}

/// A named platform-neutral native property.
class NativeProperty implements Comparable<NativeProperty> {
  /// Creates a property with [name] and [value].
  const NativeProperty(this.name, this.value);

  /// The semantic property identifier.
  final String name;

  /// The strongly typed property value.
  final NativeValue value;

  @override
  int compareTo(NativeProperty other) => name.compareTo(other.name);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NativeProperty && other.name == name && other.value == value);

  @override
  int get hashCode => Object.hash(name, value);

  @override
  String toString() => 'NativeProperty($name: $value)';
}
