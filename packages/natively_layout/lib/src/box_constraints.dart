// BoxConstraints implementation for Natively layout.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'dart:math' as math;

import 'package:natively_geometry/natively_geometry.dart';

/// Immutable layout constraints for 2D box layout.
///
/// A [BoxConstraints] represents a range of allowed widths and heights that a parent
/// imposes on its child during layout.
///
/// Invariant:
/// ```text
/// 0.0 <= minWidth <= maxWidth
/// 0.0 <= minHeight <= maxHeight
/// ```
class BoxConstraints {
  /// Creates box constraints with the given boundary values.
  const BoxConstraints({
    this.minWidth = 0.0,
    this.maxWidth = double.infinity,
    this.minHeight = 0.0,
    this.maxHeight = double.infinity,
  }) : assert(minWidth >= 0.0, 'minWidth ($minWidth) must be non-negative.'),
       assert(
         maxWidth >= minWidth,
         'maxWidth ($maxWidth) must be >= minWidth ($minWidth).',
       ),
       assert(minHeight >= 0.0, 'minHeight ($minHeight) must be non-negative.'),
       assert(
         maxHeight >= minHeight,
         'maxHeight ($maxHeight) must be >= minHeight ($minHeight).',
       );

  /// Creates box constraints that require the child to have exactly the given [size].
  BoxConstraints.tight(Size size)
    : minWidth = size.width,
      maxWidth = size.width,
      minHeight = size.height,
      maxHeight = size.height,
      assert(size.width >= 0.0 && !size.width.isNaN),
      assert(size.height >= 0.0 && !size.height.isNaN);

  /// Creates box constraints that require the child to have the specified [width] and/or [height].
  const BoxConstraints.tightFor({double? width, double? height})
    : minWidth = width ?? 0.0,
      maxWidth = width ?? double.infinity,
      minHeight = height ?? 0.0,
      maxHeight = height ?? double.infinity,
      assert(width == null || width >= 0.0),
      assert(height == null || height >= 0.0);

  /// Creates box constraints that forbid sizes larger than the given [size], but allow smaller sizes.
  BoxConstraints.loose(Size size)
    : minWidth = 0.0,
      maxWidth = size.width,
      minHeight = 0.0,
      maxHeight = size.height,
      assert(size.width >= 0.0 && !size.width.isNaN),
      assert(size.height >= 0.0 && !size.height.isNaN);

  /// Creates a tight constraint on each axis. An omitted axis is tight at
  /// infinity. Combine it with a finite parent bound before measuring a child
  /// that needs a finite layout size.
  const BoxConstraints.expand({double? width, double? height})
    : minWidth = width ?? double.infinity,
      maxWidth = width ?? double.infinity,
      minHeight = height ?? double.infinity,
      maxHeight = height ?? double.infinity,
      assert(width == null || width >= 0.0),
      assert(height == null || height >= 0.0);

  /// The minimum allowed width.
  final double minWidth;

  /// The maximum allowed width.
  final double maxWidth;

  /// The minimum allowed height.
  final double minHeight;

  /// The maximum allowed height.
  final double maxHeight;

  /// Whether these constraints satisfy the core normalization invariant.
  bool get isNormalized =>
      minWidth >= 0.0 &&
      maxWidth >= minWidth &&
      minHeight >= 0.0 &&
      maxHeight >= minHeight &&
      !minWidth.isNaN &&
      !maxWidth.isNaN &&
      !minHeight.isNaN &&
      !maxHeight.isNaN;

  /// Whether the width is constrained to a finite upper bound.
  bool get hasBoundedWidth => maxWidth < double.infinity;

  /// Whether the height is constrained to a finite upper bound.
  bool get hasBoundedHeight => maxHeight < double.infinity;

  /// Whether there is exactly one width value that satisfies the constraints.
  bool get hasTightWidth => minWidth >= maxWidth;

  /// Whether there is exactly one height value that satisfies the constraints.
  bool get hasTightHeight => minHeight >= maxHeight;

  /// Whether there is exactly one size that satisfies the constraints.
  bool get isTight => hasTightWidth && hasTightHeight;

  /// Whether both width and height are tightly constrained to zero.
  bool get isZero =>
      minWidth == 0.0 &&
      maxWidth == 0.0 &&
      minHeight == 0.0 &&
      maxHeight == 0.0;

  /// The upper bounds as a size. An unbounded axis is infinite here, so
  /// check the bounds before using this as a child's actual layout size.
  Size get biggest => Size(constrainWidth(), constrainHeight());

  /// The smallest size that satisfies the constraints.
  Size get smallest => Size(constrainWidth(0.0), constrainHeight(0.0));

  /// Clamps each supplied dimension to this object's bounds, then uses it
  /// as both the minimum and maximum of that axis. Null leaves the axis alone.
  BoxConstraints tighten({double? width, double? height}) {
    return BoxConstraints(
      minWidth: width == null ? minWidth : width.clamp(minWidth, maxWidth),
      maxWidth: width == null ? maxWidth : width.clamp(minWidth, maxWidth),
      minHeight: height == null
          ? minHeight
          : height.clamp(minHeight, maxHeight),
      maxHeight: height == null
          ? maxHeight
          : height.clamp(minHeight, maxHeight),
    );
  }

  /// Returns the width closest to the given [width] that satisfies the constraints.
  double constrainWidth([double width = double.infinity]) {
    assert(!width.isNaN, 'Width cannot be NaN');
    return width.clamp(minWidth, maxWidth);
  }

  /// Returns the height closest to the given [height] that satisfies the constraints.
  double constrainHeight([double height = double.infinity]) {
    assert(!height.isNaN, 'Height cannot be NaN');
    return height.clamp(minHeight, maxHeight);
  }

  /// Returns the size closest to the given [size] that satisfies the constraints.
  Size constrain(Size size) {
    return Size(constrainWidth(size.width), constrainHeight(size.height));
  }

  /// Returns a new box constraints that removes the minimum width and height requirements.
  BoxConstraints loosen() {
    return BoxConstraints(
      minWidth: 0.0,
      maxWidth: maxWidth,
      minHeight: 0.0,
      maxHeight: maxHeight,
    );
  }

  /// Returns a new box constraints with edges deflated by the given [edges].
  BoxConstraints deflate(EdgeInsets edges) {
    assert(edges.isNonNegative, 'EdgeInsets must be non-negative: $edges');
    final horizontal = edges.horizontal;
    final vertical = edges.vertical;
    final deflatedMinWidth = math.max(0.0, minWidth - horizontal);
    final deflatedMaxWidth = math.max(deflatedMinWidth, maxWidth - horizontal);
    final deflatedMinHeight = math.max(0.0, minHeight - vertical);
    final deflatedMaxHeight = math.max(deflatedMinHeight, maxHeight - vertical);
    return BoxConstraints(
      minWidth: deflatedMinWidth,
      maxWidth: deflatedMaxWidth,
      minHeight: deflatedMinHeight,
      maxHeight: deflatedMaxHeight,
    );
  }

  /// Clamps each bound into the corresponding range of [constraints].
  /// If the ranges are disjoint on an axis, both bounds become the nearer
  /// endpoint of that axis in [constraints].
  BoxConstraints enforce(BoxConstraints constraints) {
    return BoxConstraints(
      minWidth: minWidth.clamp(constraints.minWidth, constraints.maxWidth),
      maxWidth: maxWidth.clamp(constraints.minWidth, constraints.maxWidth),
      minHeight: minHeight.clamp(constraints.minHeight, constraints.maxHeight),
      maxHeight: maxHeight.clamp(constraints.minHeight, constraints.maxHeight),
    );
  }

  /// Creates a copy of this [BoxConstraints] but with the given fields replaced.
  BoxConstraints copyWith({
    double? minWidth,
    double? maxWidth,
    double? minHeight,
    double? maxHeight,
  }) {
    return BoxConstraints(
      minWidth: minWidth ?? this.minWidth,
      maxWidth: maxWidth ?? this.maxWidth,
      minHeight: minHeight ?? this.minHeight,
      maxHeight: maxHeight ?? this.maxHeight,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is BoxConstraints &&
            other.minWidth == minWidth &&
            other.maxWidth == maxWidth &&
            other.minHeight == minHeight &&
            other.maxHeight == maxHeight);
  }

  @override
  int get hashCode => Object.hash(minWidth, maxWidth, minHeight, maxHeight);

  @override
  String toString() {
    if (minWidth == 0.0 &&
        maxWidth == double.infinity &&
        minHeight == 0.0 &&
        maxHeight == double.infinity) {
      return 'BoxConstraints()';
    }
    if (minWidth == maxWidth && minHeight == maxHeight) {
      return 'BoxConstraints.tight(Size(${minWidth.toStringAsFixed(1)}, ${minHeight.toStringAsFixed(1)}))';
    }
    final w = minWidth == maxWidth
        ? 'w=${minWidth.toStringAsFixed(1)}'
        : '${minWidth.toStringAsFixed(1)}<=w<=${maxWidth == double.infinity ? "inf" : maxWidth.toStringAsFixed(1)}';
    final h = minHeight == maxHeight
        ? 'h=${minHeight.toStringAsFixed(1)}'
        : '${minHeight.toStringAsFixed(1)}<=h<=${maxHeight == double.infinity ? "inf" : maxHeight.toStringAsFixed(1)}';
    return 'BoxConstraints($w, $h)';
  }
}
