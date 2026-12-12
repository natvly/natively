import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart' show BorderRadius;

import 'color_interpolation.dart';
import 'divider.dart';
import 'native_theme.dart';

/// Default presentation for [Divider] and [VerticalDivider].
final class DividerThemeData {
  const DividerThemeData({
    this.color,
    this.space,
    this.thickness,
    this.indent,
    this.endIndent,
    this.radius,
  });

  /// The line's paint color.
  final Color? color;

  /// The space reserved across the line.
  final double? space;

  /// The line's painted thickness. Zero requests one physical pixel.
  final double? thickness;

  /// Empty space at the leading edge or at the top of a vertical divider.
  final double? indent;

  /// Empty space at the trailing edge or at the bottom of a vertical divider.
  final double? endIndent;

  /// Physical radii of the painted line.
  final BorderRadius? radius;

  /// Copies this data, retaining fields whose arguments are null.
  DividerThemeData copyWith({
    Color? color,
    double? space,
    double? thickness,
    double? indent,
    double? endIndent,
    BorderRadius? radius,
  }) => DividerThemeData(
    color: color ?? this.color,
    space: space ?? this.space,
    thickness: thickness ?? this.thickness,
    indent: indent ?? this.indent,
    endIndent: endIndent ?? this.endIndent,
    radius: radius ?? this.radius,
  );

  /// Interpolates two sets of values. Missing numeric fields interpolate
  /// against zero, and missing colors fade without changing their RGB.
  static DividerThemeData lerp(
    DividerThemeData? a,
    DividerThemeData? b,
    double t,
  ) {
    if (a != null && a == b) return a;

    double? lerpDouble(double? from, double? to) {
      if (from == to) return from;
      return (from ?? 0) * (1 - t) + (to ?? 0) * t;
    }

    return DividerThemeData(
      color: interpolateArgb(a?.color, b?.color, t),
      space: lerpDouble(a?.space, b?.space),
      thickness: lerpDouble(a?.thickness, b?.thickness),
      indent: lerpDouble(a?.indent, b?.indent),
      endIndent: lerpDouble(a?.endIndent, b?.endIndent),
      radius: BorderRadius.lerp(a?.radius, b?.radius, t),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DividerThemeData &&
          other.color == color &&
          other.space == space &&
          other.thickness == thickness &&
          other.indent == indent &&
          other.endIndent == endIndent &&
          other.radius == radius;

  @override
  int get hashCode =>
      Object.hash(color, space, thickness, indent, endIndent, radius);
}

/// Replaces the application divider defaults in this subtree.
final class DividerTheme extends InheritedWidget {
  const DividerTheme({super.key, required this.data, required super.child});

  final DividerThemeData data;

  /// Returns the nearest local data or the application defaults.
  static DividerThemeData of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DividerTheme>()?.data ??
      dividerThemeOf(context);

  Widget wrap(BuildContext context, Widget child) =>
      DividerTheme(data: data, child: child);

  @override
  bool updateShouldNotify(DividerTheme oldWidget) => data != oldWidget.data;
}
