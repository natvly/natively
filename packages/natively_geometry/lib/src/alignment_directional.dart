// AlignmentDirectional value type for Natively geometry.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'package:natively_foundation/natively_foundation.dart';

import 'alignment.dart';
import 'alignment_geometry.dart';

/// An offset that depends on the [TextDirection].
class AlignmentDirectional extends AlignmentGeometry {
  /// Creates an alignment point.
  const AlignmentDirectional(this.start, this.y);

  /// The distance fraction in the horizontal direction.
  ///
  /// A value of -1.0 corresponds to the start edge and 1.0 corresponds to the end edge.
  final double start;

  /// The distance fraction in the vertical direction.
  ///
  /// A value of -1.0 corresponds to the top edge and 1.0 corresponds to the bottom edge.
  final double y;

  /// The top-start corner.
  static const AlignmentDirectional topStart = AlignmentDirectional(-1.0, -1.0);

  /// The center point along the top edge.
  static const AlignmentDirectional topCenter = AlignmentDirectional(0.0, -1.0);

  /// The top-end corner.
  static const AlignmentDirectional topEnd = AlignmentDirectional(1.0, -1.0);

  /// The center point along the start edge.
  static const AlignmentDirectional centerStart = AlignmentDirectional(
    -1.0,
    0.0,
  );

  /// The center point, both horizontally and vertically.
  static const AlignmentDirectional center = AlignmentDirectional(0.0, 0.0);

  /// The center point along the end edge.
  static const AlignmentDirectional centerEnd = AlignmentDirectional(1.0, 0.0);

  /// The bottom-start corner.
  static const AlignmentDirectional bottomStart = AlignmentDirectional(
    -1.0,
    1.0,
  );

  /// The center point along the bottom edge.
  static const AlignmentDirectional bottomCenter = AlignmentDirectional(
    0.0,
    1.0,
  );

  /// The bottom-end corner.
  static const AlignmentDirectional bottomEnd = AlignmentDirectional(1.0, 1.0);

  @override
  Alignment resolve(TextDirection? direction) {
    assert(
      direction != null,
      'Cannot resolve $AlignmentDirectional without a TextDirection.',
    );
    if (direction == null) {
      throw AssertionError(
        'Cannot resolve $AlignmentDirectional without a TextDirection.',
      );
    }
    if (direction == TextDirection.rtl) {
      return Alignment(-start, y);
    }
    return Alignment(start, y);
  }

  @override
  AlignmentDirectional operator -() => AlignmentDirectional(-start, -y);

  @override
  AlignmentGeometry operator +(AlignmentGeometry other) {
    if (other is AlignmentDirectional) {
      return AlignmentDirectional(start + other.start, y + other.y);
    }
    return MixedAlignment(this, other);
  }

  @override
  AlignmentGeometry operator -(AlignmentGeometry other) {
    if (other is AlignmentDirectional) {
      return AlignmentDirectional(start - other.start, y - other.y);
    }
    return MixedAlignment(this, -other);
  }

  @override
  AlignmentDirectional operator *(double other) =>
      AlignmentDirectional(start * other, y * other);

  @override
  AlignmentDirectional operator /(double other) =>
      AlignmentDirectional(start / other, y / other);

  @override
  AlignmentDirectional operator ~/(double other) => AlignmentDirectional(
    (start ~/ other).toDouble(),
    (y ~/ other).toDouble(),
  );

  @override
  AlignmentDirectional operator %(double other) =>
      AlignmentDirectional(start % other, y % other);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AlignmentDirectional &&
        other.start == start &&
        other.y == y;
  }

  @override
  int get hashCode => Object.hash(start, y);

  @override
  String toString() => 'AlignmentDirectional($start, $y)';
}
