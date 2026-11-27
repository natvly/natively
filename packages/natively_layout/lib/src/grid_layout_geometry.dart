// Grid layout geometry calculations for Natively.
//
// Conforms to docs/LAYOUT.md, docs/MODULE_BOUNDARIES.md, and ADR-0018.

import 'dart:math';

import 'package:natively_geometry/natively_geometry.dart';

import 'flex_enums.dart';

/// Precomputed tiling geometry for a 2D grid.
class GridTileGeometry {
  const GridTileGeometry({
    required this.crossAxisCount,
    required this.crossAxisSize,
    required this.mainAxisSize,
    required this.crossAxisSpacing,
    required this.mainAxisSpacing,
  });

  /// The number of tiles along the cross axis.
  final int crossAxisCount;

  /// The size of each tile along the cross axis.
  final double crossAxisSize;

  /// The size of each tile along the main axis.
  final double mainAxisSize;

  /// The space between tiles along the cross axis.
  final double crossAxisSpacing;

  /// The space between tiles along the main axis.
  final double mainAxisSpacing;

  /// The stride between consecutive tiles along the cross axis.
  double get crossAxisStride => crossAxisSize + crossAxisSpacing;

  /// The stride between consecutive tiles along the main axis.
  double get mainAxisStride => mainAxisSize + mainAxisSpacing;

  /// Computes the content-space frame for child at [index] given [padding] and [scrollDirection].
  Rect computeChildFrame({
    required int index,
    required EdgeInsets padding,
    required Axis scrollDirection,
    required Size contentSize,
    required bool mainAxisReversed,
    required bool crossAxisReversed,
  }) {
    final row = index ~/ crossAxisCount;
    final col = index % crossAxisCount;

    final logicalCrossOffset = col * crossAxisStride;
    final logicalMainOffset = row * mainAxisStride;

    final crossContentExtent = scrollDirection == Axis.vertical
        ? contentSize.width
        : contentSize.height;
    final mainContentExtent = scrollDirection == Axis.vertical
        ? contentSize.height
        : contentSize.width;

    final crossStartPadding = scrollDirection == Axis.vertical
        ? padding.left
        : padding.top;
    final crossEndPadding = scrollDirection == Axis.vertical
        ? padding.right
        : padding.bottom;
    final mainStartPadding = scrollDirection == Axis.vertical
        ? padding.top
        : padding.left;
    final mainEndPadding = scrollDirection == Axis.vertical
        ? padding.bottom
        : padding.right;

    final crossOffset = crossAxisReversed
        ? crossContentExtent -
              crossEndPadding -
              logicalCrossOffset -
              crossAxisSize
        : crossStartPadding + logicalCrossOffset;
    final mainOffset = mainAxisReversed
        ? mainContentExtent - mainEndPadding - logicalMainOffset - mainAxisSize
        : mainStartPadding + logicalMainOffset;

    if (scrollDirection == Axis.vertical) {
      return Rect.fromLTWH(
        crossOffset,
        mainOffset,
        crossAxisSize,
        mainAxisSize,
      );
    } else {
      return Rect.fromLTWH(
        mainOffset,
        crossOffset,
        mainAxisSize,
        crossAxisSize,
      );
    }
  }

  /// Computes the total scrollable content extent for [itemCount] items.
  Size computeContentSize({
    required int itemCount,
    required EdgeInsets padding,
    required Axis scrollDirection,
    required double crossAxisExtent,
  }) {
    if (itemCount <= 0) {
      if (scrollDirection == Axis.vertical) {
        return Size(crossAxisExtent, padding.vertical);
      } else {
        return Size(padding.horizontal, crossAxisExtent);
      }
    }

    final totalRows = (itemCount + crossAxisCount - 1) ~/ crossAxisCount;
    final mainContent =
        totalRows * mainAxisSize + (totalRows - 1) * mainAxisSpacing;

    if (scrollDirection == Axis.vertical) {
      return Size(crossAxisExtent, mainContent + padding.vertical);
    } else {
      return Size(mainContent + padding.horizontal, crossAxisExtent);
    }
  }

  /// Computes the indices visible from [scrollOffset] through
  /// `scrollOffset + viewportExtent`, plus directional cache extents before
  /// and after the viewport.
  (int start, int end) computeRetainedRange({
    required double scrollOffset,
    required double viewportExtent,
    required double cacheExtentBefore,
    required double cacheExtentAfter,
    required int itemCount,
    required EdgeInsets padding,
    required Axis scrollDirection,
    required bool mainAxisReversed,
  }) {
    if (itemCount <= 0) return (0, -1);

    final totalRows = (itemCount + crossAxisCount - 1) ~/ crossAxisCount;
    final mainPaddingStart = scrollDirection == Axis.vertical
        ? (mainAxisReversed ? padding.bottom : padding.top)
        : (mainAxisReversed ? padding.right : padding.left);

    final minScroll = scrollOffset - cacheExtentBefore - mainPaddingStart;
    final maxScroll =
        scrollOffset + viewportExtent + cacheExtentAfter - mainPaddingStart;

    final stride = mainAxisStride;
    if (stride <= 0.0) return (0, itemCount - 1);

    final firstRow = max(0, min(totalRows - 1, (minScroll / stride).floor()));
    final lastRow = max(
      0,
      min(totalRows - 1, ((maxScroll - 0.0001) / stride).floor()),
    );

    final firstIndex = firstRow * crossAxisCount;
    final lastIndex = min(itemCount - 1, (lastRow + 1) * crossAxisCount - 1);

    return (firstIndex, lastIndex);
  }
}
