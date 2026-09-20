// SliverGridDelegate and implementations for Natively.
//
// Conforms to docs/MODULE_BOUNDARIES.md, docs/API_FIDELITY.md, and ADR-0018.

import 'dart:math';

import 'package:natively_layout/natively_layout.dart';

/// An abstract delegate that controls the layout of tiles in a [GridView].
abstract class SliverGridDelegate {
  /// Abstract const constructor.
  const SliverGridDelegate();

  /// Computes the tiling geometry for this grid configuration given [crossAxisExtent].
  GridTileGeometry getGeometry({
    required double crossAxisExtent,
    required Axis scrollDirection,
    required EdgeInsets padding,
  });

  /// Returns whether this delegate has changed in a way that requires relayout.
  bool shouldRelayout(covariant SliverGridDelegate oldDelegate);
}

/// A [SliverGridDelegate] that creates grid layouts with a fixed number of tiles in the cross axis.
class SliverGridDelegateWithFixedCrossAxisCount extends SliverGridDelegate {
  /// Creates a grid delegate with a fixed cross-axis count.
  const SliverGridDelegateWithFixedCrossAxisCount({
    required this.crossAxisCount,
    this.mainAxisSpacing = 0.0,
    this.crossAxisSpacing = 0.0,
    this.childAspectRatio = 1.0,
    this.mainAxisExtent,
  }) : assert(crossAxisCount > 0, 'crossAxisCount must be greater than zero'),
       assert(mainAxisSpacing >= 0, 'mainAxisSpacing must be non-negative'),
       assert(crossAxisSpacing >= 0, 'crossAxisSpacing must be non-negative'),
       assert(
         childAspectRatio > 0,
         'childAspectRatio must be greater than zero',
       ),
       assert(
         mainAxisExtent == null || mainAxisExtent > 0,
         'mainAxisExtent must be greater than zero if specified',
       );

  /// The number of children in the cross axis.
  final int crossAxisCount;

  /// The number of logical pixels between each child along the main axis.
  final double mainAxisSpacing;

  /// The number of logical pixels between each child along the cross axis.
  final double crossAxisSpacing;

  /// The ratio of the cross-axis to the main-axis extent of each child.
  final double childAspectRatio;

  /// The extent of each tile along the main axis, overriding [childAspectRatio] if non-null.
  final double? mainAxisExtent;

  @override
  GridTileGeometry getGeometry({
    required double crossAxisExtent,
    required Axis scrollDirection,
    required EdgeInsets padding,
  }) {
    if (crossAxisCount <= 0) {
      throw ArgumentError.value(
        crossAxisCount,
        'crossAxisCount',
        'crossAxisCount must be greater than zero',
      );
    }
    if (mainAxisSpacing < 0) {
      throw ArgumentError.value(
        mainAxisSpacing,
        'mainAxisSpacing',
        'mainAxisSpacing must be non-negative',
      );
    }
    if (crossAxisSpacing < 0) {
      throw ArgumentError.value(
        crossAxisSpacing,
        'crossAxisSpacing',
        'crossAxisSpacing must be non-negative',
      );
    }
    if (childAspectRatio <= 0) {
      throw ArgumentError.value(
        childAspectRatio,
        'childAspectRatio',
        'childAspectRatio must be greater than zero',
      );
    }
    if (mainAxisExtent != null && mainAxisExtent! <= 0) {
      throw ArgumentError.value(
        mainAxisExtent,
        'mainAxisExtent',
        'mainAxisExtent must be greater than zero',
      );
    }

    final usableCrossAxis = max(
      0.0,
      crossAxisExtent -
          (scrollDirection == Axis.vertical
              ? padding.horizontal
              : padding.vertical),
    );

    final totalCrossSpacing = (crossAxisCount - 1) * crossAxisSpacing;
    final crossAxisSize = max(
      0.0,
      (usableCrossAxis - totalCrossSpacing) / crossAxisCount,
    );
    final mainAxisSize = mainAxisExtent ?? (crossAxisSize / childAspectRatio);

    return GridTileGeometry(
      crossAxisCount: crossAxisCount,
      crossAxisSize: crossAxisSize,
      mainAxisSize: mainAxisSize,
      crossAxisSpacing: crossAxisSpacing,
      mainAxisSpacing: mainAxisSpacing,
    );
  }

  @override
  bool shouldRelayout(
    covariant SliverGridDelegateWithFixedCrossAxisCount oldDelegate,
  ) {
    return oldDelegate.crossAxisCount != crossAxisCount ||
        oldDelegate.mainAxisSpacing != mainAxisSpacing ||
        oldDelegate.crossAxisSpacing != crossAxisSpacing ||
        oldDelegate.childAspectRatio != childAspectRatio ||
        oldDelegate.mainAxisExtent != mainAxisExtent;
  }
}

/// A [SliverGridDelegate] that creates grid layouts with tiles that have a maximum cross-axis extent.
class SliverGridDelegateWithMaxCrossAxisExtent extends SliverGridDelegate {
  /// Creates a grid delegate with a maximum cross-axis extent.
  const SliverGridDelegateWithMaxCrossAxisExtent({
    required this.maxCrossAxisExtent,
    this.mainAxisSpacing = 0.0,
    this.crossAxisSpacing = 0.0,
    this.childAspectRatio = 1.0,
    this.mainAxisExtent,
  }) : assert(
         maxCrossAxisExtent > 0,
         'maxCrossAxisExtent must be greater than zero',
       ),
       assert(mainAxisSpacing >= 0, 'mainAxisSpacing must be non-negative'),
       assert(crossAxisSpacing >= 0, 'crossAxisSpacing must be non-negative'),
       assert(
         childAspectRatio > 0,
         'childAspectRatio must be greater than zero',
       ),
       assert(
         mainAxisExtent == null || mainAxisExtent > 0,
         'mainAxisExtent must be greater than zero if specified',
       );

  /// The maximum extent of children in the cross axis.
  final double maxCrossAxisExtent;

  /// The number of logical pixels between each child along the main axis.
  final double mainAxisSpacing;

  /// The number of logical pixels between each child along the cross axis.
  final double crossAxisSpacing;

  /// The ratio of the cross-axis to the main-axis extent of each child.
  final double childAspectRatio;

  /// The extent of each tile along the main axis, overriding [childAspectRatio] if non-null.
  final double? mainAxisExtent;

  @override
  GridTileGeometry getGeometry({
    required double crossAxisExtent,
    required Axis scrollDirection,
    required EdgeInsets padding,
  }) {
    if (maxCrossAxisExtent <= 0) {
      throw ArgumentError.value(
        maxCrossAxisExtent,
        'maxCrossAxisExtent',
        'maxCrossAxisExtent must be greater than zero',
      );
    }
    if (mainAxisSpacing < 0) {
      throw ArgumentError.value(
        mainAxisSpacing,
        'mainAxisSpacing',
        'mainAxisSpacing must be non-negative',
      );
    }
    if (crossAxisSpacing < 0) {
      throw ArgumentError.value(
        crossAxisSpacing,
        'crossAxisSpacing',
        'crossAxisSpacing must be non-negative',
      );
    }
    if (childAspectRatio <= 0) {
      throw ArgumentError.value(
        childAspectRatio,
        'childAspectRatio',
        'childAspectRatio must be greater than zero',
      );
    }
    if (mainAxisExtent != null && mainAxisExtent! <= 0) {
      throw ArgumentError.value(
        mainAxisExtent,
        'mainAxisExtent',
        'mainAxisExtent must be greater than zero',
      );
    }

    final usableCrossAxis = max(
      0.0,
      crossAxisExtent -
          (scrollDirection == Axis.vertical
              ? padding.horizontal
              : padding.vertical),
    );

    final crossAxisCount = max(
      1,
      ((usableCrossAxis + crossAxisSpacing) /
              (maxCrossAxisExtent + crossAxisSpacing))
          .ceil(),
    );

    final totalCrossSpacing = (crossAxisCount - 1) * crossAxisSpacing;
    final crossAxisSize = max(
      0.0,
      (usableCrossAxis - totalCrossSpacing) / crossAxisCount,
    );
    final mainAxisSize = mainAxisExtent ?? (crossAxisSize / childAspectRatio);

    return GridTileGeometry(
      crossAxisCount: crossAxisCount,
      crossAxisSize: crossAxisSize,
      mainAxisSize: mainAxisSize,
      crossAxisSpacing: crossAxisSpacing,
      mainAxisSpacing: mainAxisSpacing,
    );
  }

  @override
  bool shouldRelayout(
    covariant SliverGridDelegateWithMaxCrossAxisExtent oldDelegate,
  ) {
    return oldDelegate.maxCrossAxisExtent != maxCrossAxisExtent ||
        oldDelegate.mainAxisSpacing != mainAxisSpacing ||
        oldDelegate.crossAxisSpacing != crossAxisSpacing ||
        oldDelegate.childAspectRatio != childAspectRatio ||
        oldDelegate.mainAxisExtent != mainAxisExtent;
  }
}
