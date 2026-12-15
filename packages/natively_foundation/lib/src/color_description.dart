part of 'color.dart';

/// Internal package-boundary description of a color, shared by all transports.
/// Not re-exported by the canonical application library.
extension ColorDescription on Color {
  bool get isAdaptiveColor => _adaptive;

  /// UIKit can inherit its tint or apply its native alpha operation to it.
  /// Other transformations cannot become the tint they themselves resolve.
  bool get canBeIOSViewTint {
    bool referencesTint(Object? record) {
      if (record is! List || record.length < 2) return false;
      if (record[1] == 1) return record[2] == 'tintColor';
      return record.skip(2).any(referencesTint);
    }

    final record = toColorRecord();
    if (!referencesTint(record)) return true;
    if (_role == IOSSystemColor.tintColor) return true;
    final operation = _operation;
    return operation is _ColorValues &&
        operation.red == null &&
        operation.green == null &&
        operation.blue == null &&
        operation.space == null &&
        operation.source.canBeIOSViewTint;
  }

  /// Whether the original value can be transported without any precision loss
  /// using the legacy ARGB record.
  bool get isLegacyColor {
    if (_adaptive || _space != ColorSpace.sRGB) return false;
    _requireNumeric();
    bool exact(double v) => v >= 0 && v <= 1 && (v * 255).round() / 255 == v;
    return exact(_a) && exact(_r) && exact(_g) && exact(_b);
  }

  /// Canonical ADR-0078 data. The returned lists cannot be mutated.
  Object toColorRecord() {
    final color = this;
    if (color is _AndroidColor) {
      return List<Object?>.unmodifiable([
        1,
        color.kind,
        color.name.name,
        if (color.variant != null) color.variant!.name,
        color.fallback.toColorRecord(),
      ]);
    }
    if (_role != null) {
      return List<Object?>.unmodifiable([
        1,
        1,
        _role.name,
        _fallback!.toColorRecord(),
      ]);
    }
    if (_operation != null) return _operation.toRecord();
    _requireNumeric();
    if (isLegacyColor) return toARGB32();
    return List<Object>.unmodifiable([1, 0, _space.index, _a, _r, _g, _b]);
  }

  /// Removes only the other platform's declarations. Matching native sources
  /// and all transformations remain immutable/adaptive until native painting.
  Color forColorPlatform({required bool android}) {
    if (!_adaptive) return this;
    Object project(Object? value) {
      if (value is! List) return value!;
      if (value.length >= 2 && value[0] == 1) {
        final kind = value[1];
        if (android && kind == 1) return project(value[3]);
        if (!android && (kind == 6 || kind == 7 || kind == 8)) {
          return project(value.last);
        }
      }
      return [for (final child in value) child == null ? null : project(child)];
    }

    return decodeColorRecord(project(toColorRecord()));
  }

  /// Whether this declaration needs the Android-native color capability.
  bool get requiresAndroidColorHost {
    bool contains(Object? value) =>
        value is List &&
        ((value.length >= 2 &&
                value[0] == 1 &&
                (value[1] == 6 || value[1] == 7 || value[1] == 8)) ||
            value.any(contains));
    return contains(toColorRecord());
  }

  /// Evaluates only the declared Android fallback. No UIKit palette is guessed.
  Color resolveAndroidFallback() => resolveColorDescription(
    (_, fallback) => fallback.resolveAndroidFallback(),
  );

  /// Pure description evaluator used by platform-boundary services/tests. A
  /// native resolver supplies actual role snapshots; this never queries layout.
  Color resolveColorDescription(
    Color Function(IOSSystemColor role, Color fallback) resolveRole,
  ) {
    if (this is _AndroidColor) {
      throw StateError('Android native colors require a native snapshot.');
    }
    if (_role != null) {
      final resolved = resolveRole(_role, _fallback!);
      resolved._requireNumeric();
      return resolved;
    }
    return _operation?.evaluate(
          (color) => color.resolveColorDescription(resolveRole),
        ) ??
        this;
  }
}

sealed class _ColorOperation {
  const _ColorOperation();

  Object get identity;
  Object toRecord();
  Color evaluate(Color Function(Color) resolve);

  @override
  bool operator ==(Object other) =>
      other.runtimeType == runtimeType &&
      other is _ColorOperation &&
      other.identity == identity;

  @override
  int get hashCode => Object.hash(runtimeType, identity);

  @override
  String toString() => identity.toString();
}

final class _ColorValues extends _ColorOperation {
  const _ColorValues(
    this.source,
    this.alpha,
    this.red,
    this.green,
    this.blue,
    this.space,
  );

  final Color source;
  final double? alpha, red, green, blue;
  final ColorSpace? space;

  @override
  Object get identity => (source, alpha, red, green, blue, space);

  @override
  Object toRecord() => List<Object?>.unmodifiable([
    1,
    2,
    source.toColorRecord(),
    alpha,
    red,
    green,
    blue,
    space?.index,
  ]);

  @override
  Color evaluate(Color Function(Color) resolve) => resolve(source).withValues(
    alpha: alpha,
    red: red,
    green: green,
    blue: blue,
    colorSpace: space,
  );
}

final class _ColorLegacy extends _ColorOperation {
  const _ColorLegacy(this.source, this.operation, this.replacement);

  final Color source;
  final String operation;
  final num replacement;

  @override
  Object get identity => (source, operation, replacement);

  @override
  Object toRecord() => List<Object>.unmodifiable([
    1,
    3,
    operation,
    source.toColorRecord(),
    replacement,
  ]);

  @override
  Color evaluate(Color Function(Color) resolve) =>
      resolve(source)._legacy(operation, replacement);
}

final class _ColorLerp extends _ColorOperation {
  const _ColorLerp(this.left, this.right, this.fraction);

  final Color? left, right;
  final double fraction;

  @override
  Object get identity => (left, right, fraction);

  @override
  Object toRecord() => List<Object?>.unmodifiable([
    1,
    4,
    left?.toColorRecord(),
    right?.toColorRecord(),
    fraction,
  ]);

  @override
  Color evaluate(Color Function(Color) resolve) => Color.lerp(
    left == null ? null : resolve(left!),
    right == null ? null : resolve(right!),
    fraction,
  )!;
}

final class _ColorOver extends _ColorOperation {
  const _ColorOver(this.front, this.back);

  final Color front, back;

  @override
  Object get identity => (front, back);

  @override
  Object toRecord() => List<Object>.unmodifiable([
    1,
    5,
    front.toColorRecord(),
    back.toColorRecord(),
  ]);

  @override
  Color evaluate(Color Function(Color) resolve) =>
      Color.alphaBlend(resolve(front), resolve(back));
}

/// Decodes only the bounded canonical ADR-0078 color data, never application code.
/// This internal package-boundary function is hidden by package:natively.
Color decodeColorRecord(Object? record) {
  Never invalid() =>
      throw const FormatException('Invalid canonical color record.');
  double number(Object? value) {
    if (value is! num || !value.isFinite) invalid();
    return (value).toDouble();
  }

  ColorSpace space(Object? value) {
    if (value is! int || value < 0 || value >= ColorSpace.values.length) {
      invalid();
    }
    return ColorSpace.values[value];
  }

  int integer(Object? value) {
    if (value is! int) invalid();
    return value;
  }

  if (record is int) {
    if (record < 0 || record > 0xffffffff) invalid();
    return Color(record);
  }
  if (record is! List<Object?> || record.length < 2 || record[0] != 1) {
    invalid();
  }
  final values = record;
  switch (values[1]) {
    case 0:
      if (values.length != 7) invalid();
      final alpha = number(values[3]);
      if (alpha < 0 || alpha > 1) invalid();
      return Color.from(
        alpha: alpha,
        red: number(values[4]),
        green: number(values[5]),
        blue: number(values[6]),
        colorSpace: space(values[2]),
      );
    case 1:
      if (values.length != 4 || values[2] is! String) invalid();
      final roles = IOSSystemColor.values.where(
        (role) => role.name == values[2],
      );
      if (roles.isEmpty) invalid();
      return Color.iosSystem(
        roles.single,
        fallback: decodeColorRecord(values[3]),
      );
    case 6:
    case 7:
    case 8:
      T named<T extends Enum>(List<T> entries, Object? value) {
        final matches = entries.where((entry) => entry.name == value);
        if (matches.length != 1) invalid();
        return matches.single;
      }
      final kind = values[1];
      if (values.length != (kind == 8 ? 4 : 5)) invalid();
      final fallback = decodeColorRecord(values.last);
      return switch (kind) {
        6 => Color.androidSystem(
          named(AndroidSystemColor.values, values[2]),
          appearance: named(AndroidColorAppearance.values, values[3]),
          fallback: fallback,
        ),
        7 => Color.androidPalette(
          named(AndroidSystemPalette.values, values[2]),
          named(AndroidSystemShade.values, values[3]),
          fallback: fallback,
        ),
        _ => Color.androidTheme(
          named(AndroidThemeColor.values, values[2]),
          fallback: fallback,
        ),
      };
    case 2:
      if (values.length != 8) invalid();
      final alpha = values[3] == null ? null : number(values[3]);
      if (alpha != null && (alpha < 0 || alpha > 1)) invalid();
      return decodeColorRecord(values[2]).withValues(
        alpha: alpha,
        red: values[4] == null ? null : number(values[4]),
        green: values[5] == null ? null : number(values[5]),
        blue: values[6] == null ? null : number(values[6]),
        colorSpace: values[7] == null ? null : space(values[7]),
      );
    case 3:
      if (values.length != 5) invalid();
      final source = decodeColorRecord(values[3]);
      return switch (values[2]) {
        'alpha' => source.withAlpha(integer(values[4])),
        'red' => source.withRed(integer(values[4])),
        'green' => source.withGreen(integer(values[4])),
        'blue' => source.withBlue(integer(values[4])),
        _ => invalid(),
      };
    case 4:
      if (values.length != 5 || (values[2] == null && values[3] == null)) {
        invalid();
      }
      return Color.lerp(
        values[2] == null ? null : decodeColorRecord(values[2]),
        values[3] == null ? null : decodeColorRecord(values[3]),
        number(values[4]),
      )!;
    case 5:
      if (values.length != 4) invalid();
      return Color.alphaBlend(
        decodeColorRecord(values[2]),
        decodeColorRecord(values[3]),
      );
    default:
      invalid();
  }
}
