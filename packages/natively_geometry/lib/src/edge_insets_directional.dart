// EdgeInsetsDirectional value type for Natively geometry.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'package:natively_foundation/natively_foundation.dart';

import 'edge_insets.dart';
import 'edge_insets_geometry.dart';

/// An immutable set of insets where the horizontal bounds depend on the [TextDirection].
class EdgeInsetsDirectional extends EdgeInsetsGeometry {
  /// Creates insets from offsets from the [start], [top], [end], and [bottom].
  const EdgeInsetsDirectional.fromSTEB(
    this.start,
    this.top,
    this.end,
    this.bottom,
  );

  /// Creates insets where all the offsets are [value].
  const EdgeInsetsDirectional.all(double value)
    : this.fromSTEB(value, value, value, value);

  /// Creates insets with symmetrical vertical and horizontal offsets.
  const EdgeInsetsDirectional.symmetric({
    double vertical = 0.0,
    double horizontal = 0.0,
  }) : this.fromSTEB(horizontal, vertical, horizontal, vertical);

  /// Creates insets with only the given values.
  const EdgeInsetsDirectional.only({
    this.start = 0.0,
    this.top = 0.0,
    this.end = 0.0,
    this.bottom = 0.0,
  });

  /// An [EdgeInsetsDirectional] with zero offsets on all four sides.
  static const EdgeInsetsDirectional zero = EdgeInsetsDirectional.only();

  /// The offset from the start edge.
  final double start;

  /// The offset from the top.
  final double top;

  /// The offset from the end edge.
  final double end;

  /// The offset from the bottom.
  final double bottom;

  @override
  double get horizontal => start + end;

  @override
  double get vertical => top + bottom;

  @override
  bool get isNonNegative =>
      start >= 0.0 && top >= 0.0 && end >= 0.0 && bottom >= 0.0;

  @override
  EdgeInsets resolve(TextDirection? direction) {
    assert(
      direction != null,
      'Cannot resolve $EdgeInsetsDirectional without a TextDirection.',
    );
    if (direction == null) {
      throw AssertionError(
        'Cannot resolve $EdgeInsetsDirectional without a TextDirection.',
      );
    }
    if (direction == TextDirection.rtl) {
      return EdgeInsets.fromLTRB(end, top, start, bottom);
    }
    return EdgeInsets.fromLTRB(start, top, end, bottom);
  }

  /// Returns a copy of this [EdgeInsetsDirectional] with the given fields replaced.
  EdgeInsetsDirectional copyWith({
    double? start,
    double? top,
    double? end,
    double? bottom,
  }) {
    return EdgeInsetsDirectional.fromSTEB(
      start ?? this.start,
      top ?? this.top,
      end ?? this.end,
      bottom ?? this.bottom,
    );
  }

  @override
  EdgeInsetsDirectional operator -() =>
      EdgeInsetsDirectional.fromSTEB(-start, -top, -end, -bottom);

  @override
  EdgeInsetsGeometry operator +(EdgeInsetsGeometry other) {
    if (other is EdgeInsetsDirectional) {
      return EdgeInsetsDirectional.fromSTEB(
        start + other.start,
        top + other.top,
        end + other.end,
        bottom + other.bottom,
      );
    }
    return MixedEdgeInsets(this, other);
  }

  @override
  EdgeInsetsGeometry operator -(EdgeInsetsGeometry other) {
    if (other is EdgeInsetsDirectional) {
      return EdgeInsetsDirectional.fromSTEB(
        start - other.start,
        top - other.top,
        end - other.end,
        bottom - other.bottom,
      );
    }
    return MixedEdgeInsets(this, -other);
  }

  @override
  EdgeInsetsDirectional operator *(double other) =>
      EdgeInsetsDirectional.fromSTEB(
        start * other,
        top * other,
        end * other,
        bottom * other,
      );

  @override
  EdgeInsetsDirectional operator /(double other) =>
      EdgeInsetsDirectional.fromSTEB(
        start / other,
        top / other,
        end / other,
        bottom / other,
      );

  @override
  EdgeInsetsDirectional operator ~/(double other) =>
      EdgeInsetsDirectional.fromSTEB(
        (start ~/ other).toDouble(),
        (top ~/ other).toDouble(),
        (end ~/ other).toDouble(),
        (bottom ~/ other).toDouble(),
      );

  @override
  EdgeInsetsDirectional operator %(double other) =>
      EdgeInsetsDirectional.fromSTEB(
        start % other,
        top % other,
        end % other,
        bottom % other,
      );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is EdgeInsetsDirectional &&
        other.start == start &&
        other.top == top &&
        other.end == end &&
        other.bottom == bottom;
  }

  @override
  int get hashCode => Object.hash(start, top, end, bottom);

  @override
  String toString() =>
      'EdgeInsetsDirectional.fromSTEB($start, $top, $end, $bottom)';
}
