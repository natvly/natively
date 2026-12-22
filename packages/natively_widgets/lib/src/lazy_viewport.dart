// LazyViewport abstractions and LazyScrollView implementation for Natively.
//
// Conforms to docs/MODULE_BOUNDARIES.md, docs/LAYOUT.md, docs/API_FIDELITY.md,
// and ADR-0018.

import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:natively_foundation/natively_foundation.dart'
    show FrameworkError;
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'curves.dart';
import 'directionality.dart';
import 'layout_element.dart';
import 'native_control.dart';
import 'native_theme.dart';
import 'primary_scroll.dart';
import 'scroll_controller.dart';
import 'scroll_view.dart';
import 'scroll_visibility.dart';
import 'scrollbar_scope.dart';
import 'section.dart' show drawsGroupedSections;
import 'sized_box.dart';
import 'sliver_child_delegate.dart';
import 'sliver_grid_delegate.dart';

part 'plain_uikit_lazy_list.dart';

/// Whether [element] or any descendant is a [StatefulElement]. Lazy rows that
/// hold State are never reused for another index (ADR-0052).
bool _holdsState(Element element) {
  if (element is StatefulElement) return true;

  var found = false;
  element.visitChildren((child) {
    if (!found && _holdsState(child)) found = true;
  });
  return found;
}

/// Abstract strategy defining how a lazy viewport positions and sizes children.
abstract class LazyViewportStrategy {
  const LazyViewportStrategy();

  /// Computes the total scrollable content extent given constraints and child count.
  Size computeContentSize({
    required BoxConstraints constraints,
    required int itemCount,
    required EdgeInsets padding,
    required Axis scrollDirection,
  });

  /// Computes the range of indices that should be retained for the current scroll metrics.
  (int start, int end) computeRetainedRange({
    required double scrollOffset,
    required double viewportExtent,
    required double cacheExtentBefore,
    required double cacheExtentAfter,
    required int itemCount,
    required EdgeInsets padding,
    required Axis scrollDirection,
    required BoxConstraints constraints,
    required bool mainAxisReversed,
  });

  /// Computes the content-space frame for child at [index].
  Rect computeChildFrame({
    required int index,
    required BoxConstraints constraints,
    required EdgeInsets padding,
    required Axis scrollDirection,
    required Size contentSize,
    required bool mainAxisReversed,
    required bool crossAxisReversed,
  });

  /// Computes the layout constraints for child at [index].
  BoxConstraints computeChildConstraints({
    required int index,
    required BoxConstraints constraints,
    required EdgeInsets padding,
    required Axis scrollDirection,
  });

  /// Records the actual measured main-axis extent of a child.
  ///
  /// Returns `true` when the strategy's geometry model changed and content
  /// frames/ranges must be recomputed before layout is considered stable.
  bool recordMeasuredChildExtent(int index, double extent) => false;

  /// Returns the logical content-space offset of [index] when the strategy can
  /// provide one directly.
  ///
  /// Variable-extent lists use this to preserve the visible scroll anchor when
  /// newly measured children replace estimated extents. Strategies whose
  /// geometry never changes after child measurement may leave this unsupported.
  double? logicalOffsetForIndex(int index) => null;

  /// Carries forward strategy-owned measurement state across a compatible
  /// widget update. Stateless geometry strategies leave this as a no-op.
  void adoptStateFrom(covariant LazyViewportStrategy oldStrategy) {}
}

/// Sparse prefix-sum index for variable-extent list geometry.
///
/// Unknown children use one or more repeating estimated extents. Measured
/// children are stored as sparse deltas from those estimates in a Fenwick tree,
/// keeping prefix offsets, total extent, point updates, and offset-to-index
/// lookup logarithmic without allocating storage proportional to [itemCount].
class _SparseExtentIndex {
  _SparseExtentIndex({
    this.estimatePatternLength = 1,
    this.learnPatternFromLeadingCycle = false,
  }) : assert(estimatePatternLength > 0),
       _estimatedExtents = List<double>.filled(estimatePatternLength, 56.0);

  final int estimatePatternLength;
  final bool learnPatternFromLeadingCycle;
  final List<double> _estimatedExtents;
  final Map<int, double> _measuredExtents = <int, double>{};
  final Map<int, double> _fenwickDeltas = <int, double>{};
  int _itemCount = 0;

  /// Whether a child outside the leading cycle has been measured. The estimate
  /// is learned only before then (ADR-0018 §6, 2026-11-17 amendment).
  bool _measuredBeyondLeadingCycle = false;

  double _estimatedExtentAt(int index) =>
      _estimatedExtents[index % estimatePatternLength];

  double _estimatedPrefix(int count) {
    if (count <= 0) return 0.0;
    final clamped = min(count, _itemCount);
    final cycles = clamped ~/ estimatePatternLength;
    final remainder = clamped % estimatePatternLength;
    final cycleExtent = _estimatedExtents.fold<double>(
      0.0,
      (sum, extent) => sum + extent,
    );
    var total = cycles * cycleExtent;
    for (var i = 0; i < remainder; i++) {
      total += _estimatedExtents[i];
    }
    return total;
  }

  double _estimatedRange(int start, int end) =>
      _estimatedPrefix(end) - _estimatedPrefix(start);

  void configure(int itemCount) {
    if (itemCount < 0) {
      throw ArgumentError.value(
        itemCount,
        'itemCount',
        'Must be non-negative.',
      );
    }
    if (itemCount == _itemCount) return;

    if (itemCount < _itemCount) {
      _measuredExtents.removeWhere((index, _) => index >= itemCount);
    }
    _itemCount = itemCount;
    _rebuildFenwick();
  }

  bool record(int index, double extent) {
    if (index < 0 || index >= _itemCount) return false;
    if (!extent.isFinite || extent < 0.0) {
      throw StateError(
        'Lazy list child $index produced invalid main-axis extent $extent.',
      );
    }

    var estimateChanged = false;
    if (index >= estimatePatternLength) {
      _measuredBeyondLeadingCycle = true;
    } else if (learnPatternFromLeadingCycle && !_measuredBeyondLeadingCycle) {
      final slot = index % estimatePatternLength;
      if (_estimatedExtents[slot] != extent) {
        _estimatedExtents[slot] = extent;
        estimateChanged = true;
        // Changing the estimate changes every measured delta for this slot.
        // Learning stops once any later child is measured: a list that opens
        // away from its start, or a leading child resized later, keeps the
        // estimate stable so unmeasured rows never move.
        _rebuildFenwick();
      }
    }

    final previous = _measuredExtents[index];
    if (previous == extent) return estimateChanged;

    final estimate = _estimatedExtentAt(index);
    final previousDelta = (previous ?? estimate) - estimate;
    final nextDelta = extent - estimate;
    _measuredExtents[index] = extent;
    _addDelta(index, nextDelta - previousDelta);
    return true;
  }

  double extentAt(int index) =>
      _measuredExtents[index] ?? _estimatedExtentAt(index);

  double offsetOf(int index) {
    if (index <= 0) return 0.0;
    final clamped = min(index, _itemCount);
    return _estimatedPrefix(clamped) + _prefixDelta(clamped);
  }

  double get totalExtent =>
      _estimatedPrefix(_itemCount) + _prefixDelta(_itemCount);

  /// Returns the item intersecting [offset] in O(log n).
  int indexForOffset(double offset) {
    if (_itemCount <= 0) return 0;
    if (offset <= 0.0) return 0;

    var index = 0;
    var accumulated = 0.0;
    var bit = 1;
    while ((bit << 1) <= _itemCount) {
      bit <<= 1;
    }

    while (bit != 0) {
      final next = index + bit;
      if (next <= _itemCount) {
        // Fenwick binary lifting guarantees tree[next] covers exactly the
        // candidate block (index, next]. Add that block's repeating estimate
        // plus the sparse corrections for measured children.
        final blockExtent =
            _estimatedRange(index, next) + (_fenwickDeltas[next] ?? 0.0);
        final candidate = accumulated + blockExtent;
        if (candidate <= offset) {
          index = next;
          accumulated = candidate;
        }
      }
      bit >>= 1;
    }

    return min(index, _itemCount - 1);
  }

  void copyFrom(_SparseExtentIndex other) {
    if (identical(this, other)) return;

    if (estimatePatternLength != other.estimatePatternLength ||
        learnPatternFromLeadingCycle != other.learnPatternFromLeadingCycle) {
      return;
    }
    _itemCount = other._itemCount;
    _measuredBeyondLeadingCycle = other._measuredBeyondLeadingCycle;
    for (var i = 0; i < _estimatedExtents.length; i++) {
      _estimatedExtents[i] = other._estimatedExtents[i];
    }
    _measuredExtents
      ..clear()
      ..addAll(other._measuredExtents);
    _fenwickDeltas
      ..clear()
      ..addAll(other._fenwickDeltas);
  }

  void _rebuildFenwick() {
    _fenwickDeltas.clear();
    for (final entry in _measuredExtents.entries) {
      _addDelta(entry.key, entry.value - _estimatedExtentAt(entry.key));
    }
  }

  void _addDelta(int index, double delta) {
    if (delta == 0.0) return;
    var cursor = index + 1;
    while (cursor <= _itemCount) {
      final next = (_fenwickDeltas[cursor] ?? 0.0) + delta;
      if (next.abs() < 1e-9) {
        _fenwickDeltas.remove(cursor);
      } else {
        _fenwickDeltas[cursor] = next;
      }
      cursor += cursor & -cursor;
    }
  }

  double _prefixDelta(int count) {
    var cursor = min(max(count, 0), _itemCount);
    var sum = 0.0;
    while (cursor > 0) {
      sum += _fenwickDeltas[cursor] ?? 0.0;
      cursor -= cursor & -cursor;
    }
    return sum;
  }
}

/// Strategy for linear list viewports (fixed or variable extent).
class ListViewportStrategy extends LazyViewportStrategy {
  ListViewportStrategy({
    this.itemExtent,
    this.itemExtentBuilder,
    this.estimatePatternLength = 1,
    this.learnPatternFromLeadingCycle = false,
    this.fillsViewport = false,
  }) : _extentIndex = _SparseExtentIndex(
         estimatePatternLength: estimatePatternLength,
         learnPatternFromLeadingCycle: learnPatternFromLeadingCycle,
       );

  /// The fixed extent of each item along the main axis, if known.
  final double? itemExtent;

  final bool fillsViewport;
  double _viewportItemExtent = 0.0;

  double? get _fixedExtent => fillsViewport ? _viewportItemExtent : itemExtent;

  /// Optional function returning the extent for a given item index.
  final double Function(int index)? itemExtentBuilder;

  /// Number of repeating unknown-extent slots used only for estimation.
  final int estimatePatternLength;

  /// Whether the leading pattern cycle may seed those slot estimates.
  final bool learnPatternFromLeadingCycle;

  final _SparseExtentIndex _extentIndex;
  final Map<int, Key> _measuredKeys = {};

  bool _recordKeyedExtent(int index, double extent, Key? key) {
    if (_fixedExtent != null || itemExtentBuilder != null) return false;

    if (key == null) {
      _measuredKeys.remove(index);
    } else {
      _measuredKeys[index] = key;
    }

    return recordMeasuredChildExtent(index, extent);
  }

  void _remapMeasurements(SliverChildDelegate delegate, int itemCount) {
    if (_fixedExtent != null || itemExtentBuilder != null) return;

    final extents = <int, double>{};
    final keys = <int, Key>{};
    for (final entry in _extentIndex._measuredExtents.entries) {
      final key = _measuredKeys[entry.key];
      final index = key == null ? entry.key : delegate.findIndexByKey(key);
      if (index == null || index < 0 || index >= itemCount) continue;

      extents[index] = entry.value;
      if (key != null) keys[index] = key;
    }

    _extentIndex._measuredExtents
      ..clear()
      ..addAll(extents);
    _extentIndex._itemCount = itemCount;
    _extentIndex._rebuildFenwick();
    _measuredKeys
      ..clear()
      ..addAll(keys);
  }

  double _effectiveItemExtent(int index) {
    if (_fixedExtent != null) return _fixedExtent!;
    if (itemExtentBuilder != null) return itemExtentBuilder!(index);
    return _extentIndex.extentAt(index);
  }

  void _configureItemCount(int itemCount) {
    if (_fixedExtent == null && itemExtentBuilder == null) {
      _extentIndex.configure(itemCount);
    }
  }

  @override
  bool recordMeasuredChildExtent(int index, double extent) {
    if (_fixedExtent != null || itemExtentBuilder != null) return false;
    return _extentIndex.record(index, extent);
  }

  @override
  double logicalOffsetForIndex(int index) => _offsetOfItem(index);

  @override
  void adoptStateFrom(covariant ListViewportStrategy oldStrategy) {
    if (identical(this, oldStrategy)) return;
    if (fillsViewport && oldStrategy.fillsViewport) {
      _viewportItemExtent = oldStrategy._viewportItemExtent;
      return;
    }

    if (itemExtent != oldStrategy.itemExtent ||
        !identical(itemExtentBuilder, oldStrategy.itemExtentBuilder) ||
        estimatePatternLength != oldStrategy.estimatePatternLength ||
        learnPatternFromLeadingCycle !=
            oldStrategy.learnPatternFromLeadingCycle) {
      return;
    }
    _extentIndex.copyFrom(oldStrategy._extentIndex);
    _measuredKeys
      ..clear()
      ..addAll(oldStrategy._measuredKeys);
  }

  double _offsetOfItem(int index) {
    if (_fixedExtent != null) return index * _fixedExtent!;
    if (itemExtentBuilder != null) {
      var sum = 0.0;
      for (var i = 0; i < index; i++) {
        sum += itemExtentBuilder!(i);
      }
      return sum;
    }
    return _extentIndex.offsetOf(index);
  }

  @override
  Size computeContentSize({
    required BoxConstraints constraints,
    required int itemCount,
    required EdgeInsets padding,
    required Axis scrollDirection,
  }) {
    final crossSize = scrollDirection == Axis.vertical
        ? constraints.maxWidth
        : constraints.maxHeight;

    if (fillsViewport) {
      _viewportItemExtent = scrollDirection == Axis.vertical
          ? constraints.maxHeight
          : constraints.maxWidth;
    }

    if (itemCount <= 0) {
      _configureItemCount(0);
      return scrollDirection == Axis.vertical
          ? Size(crossSize, padding.vertical)
          : Size(padding.horizontal, crossSize);
    }

    if (_fixedExtent != null) {
      final mainExtent = itemCount * _fixedExtent!;
      return scrollDirection == Axis.vertical
          ? Size(crossSize, mainExtent + padding.vertical)
          : Size(mainExtent + padding.horizontal, crossSize);
    }

    if (itemExtentBuilder != null) {
      var totalMain = 0.0;
      for (var i = 0; i < itemCount; i++) {
        totalMain += itemExtentBuilder!(i);
      }
      return scrollDirection == Axis.vertical
          ? Size(crossSize, totalMain + padding.vertical)
          : Size(totalMain + padding.horizontal, crossSize);
    }

    _configureItemCount(itemCount);
    final totalMain = _extentIndex.totalExtent;
    return scrollDirection == Axis.vertical
        ? Size(crossSize, totalMain + padding.vertical)
        : Size(totalMain + padding.horizontal, crossSize);
  }

  @override
  (int start, int end) computeRetainedRange({
    required double scrollOffset,
    required double viewportExtent,
    required double cacheExtentBefore,
    required double cacheExtentAfter,
    required int itemCount,
    required EdgeInsets padding,
    required Axis scrollDirection,
    required BoxConstraints constraints,
    required bool mainAxisReversed,
  }) {
    if (itemCount <= 0) return (0, -1);
    _configureItemCount(itemCount);

    final mainPaddingStart = scrollDirection == Axis.vertical
        ? (mainAxisReversed ? padding.bottom : padding.top)
        : (mainAxisReversed ? padding.right : padding.left);

    final minScroll = scrollOffset - cacheExtentBefore - mainPaddingStart;
    final maxScroll =
        scrollOffset + viewportExtent + cacheExtentAfter - mainPaddingStart;

    if (_fixedExtent != null) {
      final extent = _fixedExtent!;
      if (extent <= 0.0) return fillsViewport ? (0, -1) : (0, itemCount - 1);
      final first = max(0, min(itemCount - 1, (minScroll / extent).floor()));
      final last = max(
        0,
        min(itemCount - 1, ((maxScroll - 0.0001) / extent).floor()),
      );
      return (first, last);
    }

    if (itemExtentBuilder == null) {
      final first = _extentIndex.indexForOffset(max(0.0, minScroll));
      final last = _extentIndex.indexForOffset(max(0.0, maxScroll - 0.0001));
      return (first, max(first, last));
    }

    // itemExtentBuilder fallback. This path is retained for the internal
    // strategy API; the public ListView surface does not currently expose an
    // itemExtentBuilder parameter.
    var currentOffset = 0.0;
    var first = -1;
    var last = itemCount - 1;
    for (var i = 0; i < itemCount; i++) {
      final ext = _effectiveItemExtent(i);
      final itemEnd = currentOffset + ext;
      if (first == -1 && itemEnd >= minScroll) {
        first = i;
      }
      if (itemEnd >= maxScroll) {
        last = i;
        break;
      }
      currentOffset = itemEnd;
    }
    if (first == -1) first = 0;
    return (first, last);
  }

  @override
  Rect computeChildFrame({
    required int index,
    required BoxConstraints constraints,
    required EdgeInsets padding,
    required Axis scrollDirection,
    required Size contentSize,
    required bool mainAxisReversed,
    required bool crossAxisReversed,
  }) {
    final crossSize = scrollDirection == Axis.vertical
        ? (constraints.maxWidth - padding.horizontal).clamp(
            0.0,
            double.infinity,
          )
        : (constraints.maxHeight - padding.vertical).clamp(
            0.0,
            double.infinity,
          );

    final logicalMainOffset = _offsetOfItem(index);
    final extent = _effectiveItemExtent(index);
    final mainContentExtent = scrollDirection == Axis.vertical
        ? contentSize.height
        : contentSize.width;
    final startPadding = scrollDirection == Axis.vertical
        ? padding.top
        : padding.left;
    final endPadding = scrollDirection == Axis.vertical
        ? padding.bottom
        : padding.right;
    final mainOffset = mainAxisReversed
        ? mainContentExtent - endPadding - logicalMainOffset - extent
        : startPadding + logicalMainOffset;

    // Linear lists fill the cross axis, so reversing the cross axis has no
    // observable geometric effect. It is accepted for a uniform strategy API.
    final crossOffset = scrollDirection == Axis.vertical
        ? padding.left
        : padding.top;

    return scrollDirection == Axis.vertical
        ? Rect.fromLTWH(crossOffset, mainOffset, crossSize, extent)
        : Rect.fromLTWH(mainOffset, crossOffset, extent, crossSize);
  }

  @override
  BoxConstraints computeChildConstraints({
    required int index,
    required BoxConstraints constraints,
    required EdgeInsets padding,
    required Axis scrollDirection,
  }) {
    final crossSize = scrollDirection == Axis.vertical
        ? (constraints.maxWidth - padding.horizontal).clamp(
            0.0,
            double.infinity,
          )
        : (constraints.maxHeight - padding.vertical).clamp(
            0.0,
            double.infinity,
          );

    if (_fixedExtent != null) {
      final extent = _fixedExtent!;
      return scrollDirection == Axis.vertical
          ? BoxConstraints.tightFor(width: crossSize, height: extent)
          : BoxConstraints.tightFor(width: extent, height: crossSize);
    }

    return scrollDirection == Axis.vertical
        ? BoxConstraints(
            minWidth: crossSize,
            maxWidth: crossSize,
            minHeight: 0.0,
            maxHeight: double.infinity,
          )
        : BoxConstraints(
            minWidth: 0.0,
            maxWidth: double.infinity,
            minHeight: crossSize,
            maxHeight: crossSize,
          );
  }
}

/// Strategy for 2D grid viewports using [SliverGridDelegate].
class GridViewportStrategy extends LazyViewportStrategy {
  GridViewportStrategy({required this.gridDelegate});

  final SliverGridDelegate gridDelegate;

  GridTileGeometry _geometry(
    BoxConstraints constraints,
    EdgeInsets padding,
    Axis scrollDirection,
  ) {
    final crossAxisExtent = scrollDirection == Axis.vertical
        ? constraints.maxWidth
        : constraints.maxHeight;
    return gridDelegate.getGeometry(
      crossAxisExtent: crossAxisExtent,
      scrollDirection: scrollDirection,
      padding: padding,
    );
  }

  @override
  Size computeContentSize({
    required BoxConstraints constraints,
    required int itemCount,
    required EdgeInsets padding,
    required Axis scrollDirection,
  }) {
    final geom = _geometry(constraints, padding, scrollDirection);
    final crossExtent = scrollDirection == Axis.vertical
        ? constraints.maxWidth
        : constraints.maxHeight;
    return geom.computeContentSize(
      itemCount: itemCount,
      padding: padding,
      scrollDirection: scrollDirection,
      crossAxisExtent: crossExtent,
    );
  }

  @override
  (int start, int end) computeRetainedRange({
    required double scrollOffset,
    required double viewportExtent,
    required double cacheExtentBefore,
    required double cacheExtentAfter,
    required int itemCount,
    required EdgeInsets padding,
    required Axis scrollDirection,
    required BoxConstraints constraints,
    required bool mainAxisReversed,
  }) {
    final geom = _geometry(constraints, padding, scrollDirection);
    return geom.computeRetainedRange(
      scrollOffset: scrollOffset,
      viewportExtent: viewportExtent,
      cacheExtentBefore: cacheExtentBefore,
      cacheExtentAfter: cacheExtentAfter,
      itemCount: itemCount,
      padding: padding,
      scrollDirection: scrollDirection,
      mainAxisReversed: mainAxisReversed,
    );
  }

  @override
  Rect computeChildFrame({
    required int index,
    required BoxConstraints constraints,
    required EdgeInsets padding,
    required Axis scrollDirection,
    required Size contentSize,
    required bool mainAxisReversed,
    required bool crossAxisReversed,
  }) {
    final geom = _geometry(constraints, padding, scrollDirection);
    return geom.computeChildFrame(
      index: index,
      padding: padding,
      scrollDirection: scrollDirection,
      contentSize: contentSize,
      mainAxisReversed: mainAxisReversed,
      crossAxisReversed: crossAxisReversed,
    );
  }

  @override
  BoxConstraints computeChildConstraints({
    required int index,
    required BoxConstraints constraints,
    required EdgeInsets padding,
    required Axis scrollDirection,
  }) {
    final geom = _geometry(constraints, padding, scrollDirection);
    return scrollDirection == Axis.vertical
        ? BoxConstraints.tightFor(
            width: geom.crossAxisSize,
            height: geom.mainAxisSize,
          )
        : BoxConstraints.tightFor(
            width: geom.mainAxisSize,
            height: geom.crossAxisSize,
          );
  }
}

/// A box widget that lazily materialises children in a scrollable viewport.
///
/// Shared foundation for [ListView] and [GridView].
class LazyScrollView extends NativeControl {
  const LazyScrollView({
    super.key,
    this.scrollDirection = Axis.vertical,
    this.reverse = false,
    this.shrinkWrap = false,
    this.keepsEndVisible = false,
    this.contentInsetAdjustmentBehavior,
    this.pageSnapping,
    this.padding,
    this.controller,
    this.cacheExtent = 250.0,
    this.keyboardDismissBehavior = ScrollViewKeyboardDismissBehavior.manual,
    required this.childrenDelegate,
    required this.strategy,
  }) : assert(cacheExtent >= 0.0, 'cacheExtent must be non-negative');

  /// The axis along which the scroll view scrolls.
  final Axis scrollDirection;

  /// Whether the scroll view scrolls in the reading direction.
  final bool reverse;

  /// Whether the viewport sizes its main axis to its content, clamped to the
  /// constraints, instead of filling the maximum main-axis constraint.
  final bool shrinkWrap;

  /// Whether an at-end position follows the end through viewport and content
  /// changes (ADR-0049). The native host performs the move.
  final bool keepsEndVisible;
  final IOSContentInsetAdjustmentBehavior? contentInsetAdjustmentBehavior;

  /// Null denotes an ordinary scroll viewport.
  final bool? pageSnapping;

  /// The amount of space by which to inset the children.
  final EdgeInsetsGeometry? padding;

  /// An object that can be used to control the position of this scroll view.
  final ScrollController? controller;

  /// The extent of the cache area in logical pixels before and after the viewport.
  final double cacheExtent;
  final ScrollViewKeyboardDismissBehavior keyboardDismissBehavior;

  /// The delegate that provides children for this lazy scroll view.
  final SliverChildDelegate childrenDelegate;

  /// The strategy that manages viewport layout calculations.
  final LazyViewportStrategy strategy;

  @override
  NativeViewType get viewType => const NativeViewType('UIScrollView');

  @override
  Map<String, NativeValue> get properties => const {};

  @override
  Map<String, NativeValue> computeProperties(BuildContext? context) {
    final textDirection = context != null
        ? Directionality.maybeOf(context)
        : null;
    final scrollbar = context != null
        ? NativelyScrollbarScope.maybeOf(context)
        : null;
    scrollbar?.validateForController(controller);
    final scrollbarVisible = scrollbar != null;
    final indicatorInset =
        scrollbarVisible &&
            scrollDirection == Axis.vertical &&
            context is NativeControlElement &&
            context.root.supportsOrdinaryScrollIndicatorInset
        ? NativelyPrimaryScrollScope.standaloneBottomPaddingOf(context)
        : 0.0;
    final grouped =
        context is NativeControlElement &&
        context.root.supportsMaterialGroupedList &&
        drawsGroupedSections(childrenDelegate);
    final groupedBackground = grouped ? groupedListBackgroundOf(context) : null;

    return {
      'scrollDirection': NativeValue.int(
        scrollDirection == Axis.vertical ? 0 : 1,
      ),
      'reverse': NativeValue.bool(reverse),
      if (pageSnapping case final snaps?)
        'scrollPageSnapping': NativeValue.bool(snaps),
      if (grouped) 'groupedSectionList': const NativeValue.bool(true),
      if (groupedBackground case final color?)
        'backgroundColor': NativeValue.fromColor(color),
      if (contentInsetAdjustmentBehavior case final mode?)
        if (context is NativeControlElement &&
            context.root.measurementContext?.platform == 1 &&
            context.root.supportsIOSContentInsetAdjustmentBehavior)
          'contentInsetAdjustmentBehavior': NativeValue.int(mode.index),
      'keepsEndVisible': NativeValue.bool(keepsEndVisible),
      if (context != null &&
          NativelyPrimaryScrollScope.contentScrollOf(context))
        'contentScrollView': const NativeValue.bool(true),
      if (indicatorInset > 0)
        'scrollIndicatorBottomInset': NativeValue.double(indicatorInset),
      'scrollbarVisible': NativeValue.bool(scrollbarVisible),
      'keyboardDismissBehavior': NativeValue.int(
        switch (keyboardDismissBehavior) {
          ScrollViewKeyboardDismissBehavior.manual => 0,
          ScrollViewKeyboardDismissBehavior.onDrag => 1,
          ScrollViewKeyboardDismissBehavior.interactive => 2,
        },
      ),
      if (textDirection != null)
        'textDirection': NativeValue.int(
          textDirection == TextDirection.rtl ? 0 : 1,
        ),
    };
  }

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      LazyScrollLayoutNode(
        scrollDirection: scrollDirection,
        shrinkWrap: shrinkWrap,
      );

  @override
  void updateLayoutNode(LayoutNode node, NativeControlRootElement root) {}

  @override
  LazyScrollViewElement createElement() => LazyScrollViewElement(this);
}

/// Element for [LazyScrollView] managing lazy child lifecycle, cache ranges,
/// native event observation, and [ScrollController] attachment.
class LazyScrollViewElement extends NativeControlElement
    implements NativelyPagePosition, ScrollVisibilityHost {
  LazyScrollViewElement(LazyScrollView super.widget);

  LazyScrollView get lazyWidget => widget as LazyScrollView;

  ScrollController? _controller;
  double _pixels = 0.0;
  double _confirmedPixels = 0.0;
  EdgeInsets _resolvedPadding = EdgeInsets.zero;
  double _laidOutLegacyAccessoryPadding = 0.0;
  bool _initialJumpPending = false;
  double? _startupPage;
  double _laidOutPageExtent = 0.0;

  // ADR-0049. The native host moves an at-end position to the new end; Dart
  // only mirrors that end so trailing rows are prepared, and opens at the end.
  bool _openAtEndPending = false;
  ScrollToMutation? _initialEndJump;
  double? _previousEndExtent;
  bool _geometryScrollCorrectionPending = false;

  // ADR-0018: the relative correction that keeps the visible anchor still
  // after measurements before it, sent with this layout's geometry.
  double _pendingScrollCorrection = 0.0;
  Key? _keyedMeasurementAnchor;

  // A Dart-owned SCROLL_TO not yet applied natively: nothing is on screen at
  // its destination yet, so the destination offset, not a row, is the anchor.
  int _uncommittedScrollTos = 0;
  Completer<void>? _activeAnimationCompleter;
  Completer<void>? _pendingAnimationCompleter;

  // Mounted child elements indexed by logical item index
  final Map<int, Element> _childElements = {};
  Element? _reboundRow;

  int _retainedStart = 0;
  int _retainedEnd = -1;

  double _safeWindowStart = 0.0;
  double _safeWindowEnd = 0.0;
  double _preparedWindowStart = 0.0;
  double _preparedWindowEnd = 0.0;

  // Adaptive cache runway. The public cacheExtent remains the guaranteed base
  // cache in both directions; fast native motion may temporarily extend the
  // cache in the direction of travel so the viewport cannot outrun Dart's
  // retained range before the next deferred commit.
  double _cacheExtentBefore = 0.0;
  double _cacheExtentAfter = 0.0;
  final Stopwatch _scrollClock = Stopwatch()..start();
  int _lastScrollSampleMicros = 0;
  bool _spreadPredictiveGrowth = false;
  static const double _predictionHorizonSeconds = 0.18;
  static const double _maxPredictiveViewports = 6.0;

  // Instrumentation counters for tests and benchmarks (Requirement 77)
  int builderCallCount = 0;
  int disposeCallCount = 0;

  /// The number of child elements currently mounted.
  int get mountedElementCount => _childElements.length;

  /// The number of child layout nodes currently attached.
  int get mountedLayoutNodeCount => _lazyLayoutNode.childCount;

  /// The currently visible index range.
  (int start, int end) get visibleRange => _visibleRangeAt(_pixels);

  (int start, int end) _visibleRangeAt(double pixels) {
    final vExtent = _viewportExtent;
    if (vExtent <= 0.0) return (0, -1);
    return lazyWidget.strategy.computeRetainedRange(
      scrollOffset: pixels,
      viewportExtent: vExtent,
      cacheExtentBefore: 0.0,
      cacheExtentAfter: 0.0,
      itemCount: _itemCount,
      padding: _resolvedPadding,
      scrollDirection: lazyWidget.scrollDirection,
      constraints: _lazyLayoutNode.constraints ?? const BoxConstraints(),
      mainAxisReversed: _mainAxisReversed,
    );
  }

  // Borrowed only during an admitted ADR-0043 request, never a retained lease.
  (double, double)? _requiredVisibleInterval;

  bool acceptsVisibleRange(
    double offset,
    double width,
    double height,
    double start,
    double end,
  ) =>
      isActive &&
      _lazyLayoutNode.hasSize &&
      [offset, width, height, start, end].every((v) => v.isFinite) &&
      width > 0 &&
      height > 0 &&
      start >= 0 &&
      end >= start &&
      offset >= 0 &&
      offset <= maxScrollExtent &&
      (_lazyLayoutNode.size.width - width).abs() < 0.01 &&
      (_lazyLayoutNode.size.height - height).abs() < 0.01;

  void prepareVisibleRange(double offset, double start, double end) {
    _requiredVisibleInterval = (start, end);
    _confirmedPixels = _pixels = offset;
    // Controller notifications remain owned by the coalesced native scroll event.
    _lazyLayoutNode.markNeedsLayout();
  }

  void finishVisibleRange() {
    _requiredVisibleInterval = null;
  }

  (int, int) _requiredIndices(double start, double end) =>
      lazyWidget.strategy.computeRetainedRange(
        scrollOffset: start,
        viewportExtent: end - start,
        cacheExtentBefore: 0,
        cacheExtentAfter: 0,
        itemCount: _itemCount,
        padding: _resolvedPadding,
        scrollDirection: lazyWidget.scrollDirection,
        constraints: _lazyLayoutNode.constraints!,
        mainAxisReversed: _mainAxisReversed,
      );

  bool visibleRangeIsReady(double offset, double start, double end) {
    if (_pixels != offset ||
        _lazyLayoutNode.needsLayout ||
        _geometryScrollCorrectionPending) {
      return false;
    }
    final (first, last) = _requiredIndices(start, end);
    for (var index = first; index <= last; index++) {
      final child = _childElements[index];
      if (child == null || !child.isActive) {
        return false;
      }
    }
    return true;
  }

  bool _visibleRangeFallsOutsideRetainedRange(double pixels) {
    if (_retainedStart > _retainedEnd) return true;
    final (visibleStart, visibleEnd) = _visibleRangeAt(pixels);
    if (visibleStart > visibleEnd) return false;
    return visibleEnd < _retainedStart || visibleStart > _retainedEnd;
  }

  /// The currently retained index range (visible + cache).
  (int start, int end) get retainedRange => (_retainedStart, _retainedEnd);

  LazyScrollLayoutNode get _lazyLayoutNode =>
      layoutNode as LazyScrollLayoutNode;

  @override
  Axis get visibilityAxis => lazyWidget.scrollDirection;

  @override
  void ensureDescendantVisible(
    LayoutNode descendant, {
    required EdgeInsets viewInsets,
    required EdgeInsets scrollPadding,
  }) {
    final boundary = visibilityBoundary(this);
    final geometry = ensureVisibleGeometry(
      descendant: descendant,
      scrollNode: _lazyLayoutNode,
      rootNode: boundary.node,
      viewInsets: boundary.insets,
    );
    if (geometry == null) return;
    root.queueMutation(
      EnsureVisibleMutation(
        id: nativeId,
        descendantRect: geometry.descendantRect,
        scrollPadding: scrollPadding,
        viewportInsets: geometry.viewportInsets,
      ),
    );
  }

  int get _itemCount {
    final count = lazyWidget.childrenDelegate.estimatedChildCount;
    if (count == null) {
      throw UnsupportedError(
        'Phase 11B lazy viewports currently require a finite child count. '
        'Provide itemCount/childCount until unknown-count discovery is implemented.',
      );
    }
    return count;
  }

  TextDirection get _textDirection =>
      Directionality.maybeOf(this) ?? TextDirection.ltr;

  bool get _mainAxisReversed {
    if (lazyWidget.scrollDirection == Axis.vertical) {
      return lazyWidget.reverse;
    }
    return lazyWidget.reverse ^ (_textDirection == TextDirection.rtl);
  }

  bool get _crossAxisReversed =>
      lazyWidget.scrollDirection == Axis.vertical &&
      _textDirection == TextDirection.rtl;

  double get _viewportExtent {
    if (!_lazyLayoutNode.hasSize) return 0.0;
    return lazyWidget.scrollDirection == Axis.vertical
        ? _lazyLayoutNode.size.height
        : _lazyLayoutNode.size.width;
  }

  double get _baseCacheExtent =>
      isPageViewport ? _viewportExtent : lazyWidget.cacheExtent;

  void _resetAdaptiveCache() {
    _spreadPredictiveGrowth = false;
    _cacheExtentBefore = _baseCacheExtent;
    _cacheExtentAfter = _baseCacheExtent;
    _lastScrollSampleMicros = _scrollClock.elapsedMicroseconds;
  }

  void _useBaseCacheForRandomAccess(int nowMicros) {
    _spreadPredictiveGrowth = true;
    _lastScrollSampleMicros = nowMicros;
    _cacheExtentBefore = _baseCacheExtent;
    _cacheExtentAfter = _baseCacheExtent;
  }

  void _updateAdaptiveCacheForScroll(double previousPixels, double pixels) {
    final viewportExtent = _viewportExtent;
    final baseCache = _baseCacheExtent;
    if (viewportExtent <= 0.0) {
      _cacheExtentBefore = baseCache;
      _cacheExtentAfter = baseCache;
      return;
    }

    final nowMicros = _scrollClock.elapsedMicroseconds;
    // Extremely small callback intervals are dominated by scheduling jitter and
    // would imply absurd instantaneous velocities. Clamp the sample interval to
    // 4ms (250 Hz) so prediction reacts aggressively without immediately
    // saturating the runway because two callbacks happened in the same turn.
    final elapsedMicros = max(4000, nowMicros - _lastScrollSampleMicros);
    final delta = pixels - previousPixels;
    final distance = delta.abs();
    final seconds = elapsedMicros / Duration.microsecondsPerSecond;
    final velocity = distance / seconds;

    if (seconds > _predictionHorizonSeconds) {
      _spreadPredictiveGrowth = false;
    }

    // A fast fling needs enough runway for the distance likely to be travelled
    // before the next framework commit. A scrollbar scrub behaves more like a
    // sequence of random-access jumps, so the observed delta itself is also a
    // prediction signal. Keep the expansion bounded by viewport count rather
    // than dataset size so memory remains O(viewport), never O(itemCount).
    final projectedTravel = max(
      distance * 1.5,
      velocity * _predictionHorizonSeconds,
    );
    final maxPredictiveExtent = viewportExtent * _maxPredictiveViewports;
    final predictiveExtra = min(projectedTravel, maxPredictiveExtent);

    // Retain some hysteresis while momentum decelerates so the range does not
    // thrash between a large predictive window and the base cache each frame.
    final decayedBefore = max(baseCache, _cacheExtentBefore * 0.72);
    final decayedAfter = max(baseCache, _cacheExtentAfter * 0.72);

    final previousBefore = _cacheExtentBefore;
    final previousAfter = _cacheExtentAfter;

    if (delta > 0.0) {
      _cacheExtentBefore = decayedBefore;
      _cacheExtentAfter = max(baseCache + predictiveExtra, decayedAfter);
    } else if (delta < 0.0) {
      _cacheExtentBefore = max(baseCache + predictiveExtra, decayedBefore);
      _cacheExtentAfter = decayedAfter;
    } else {
      _cacheExtentBefore = decayedBefore;
      _cacheExtentAfter = decayedAfter;
    }

    // A scroll sequence can cross back into predictive range many times as
    // missed frames change the reported distance. Spread its growth after
    // random access so every crossing does not rebuild a full runway at once.
    // Small moves also grow in steps. An isolated relocation can still
    // prepare the full corridor needed by a scrollbar thumb.
    if (distance < viewportExtent || _spreadPredictiveGrowth) {
      final step = viewportExtent * 0.15;
      _cacheExtentBefore = min(
        _cacheExtentBefore,
        max(previousBefore, baseCache) + step,
      );
      _cacheExtentAfter = min(
        _cacheExtentAfter,
        max(previousAfter, baseCache) + step,
      );
    }

    _lastScrollSampleMicros = nowMicros;
  }

  bool get _isAnimating =>
      _activeAnimationCompleter != null || _pendingAnimationCompleter != null;

  double get _legacyAccessoryPadding =>
      supportsLegacyTabAccessoryOverlap(root.measurementContext)
      ? NativelyPrimaryScrollScope.standaloneBottomPaddingOf(this)
      : 0.0;

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    _resolvePadding();
    _resetAdaptiveCache();
    _lazyLayoutNode.scrollDirection = lazyWidget.scrollDirection;
    _lazyLayoutNode.padding = _resolvedPadding;

    _lazyLayoutNode.childConstraintsProvider = (LayoutNode child) {
      for (final entry in _childElements.entries) {
        final layoutRoot = _layoutRootForBranch(entry.value);
        if (layoutRoot != null && identical(layoutRoot.layoutNode, child)) {
          return lazyWidget.strategy.computeChildConstraints(
            index: entry.key,
            constraints: _lazyLayoutNode.constraints!,
            padding: _resolvedPadding,
            scrollDirection: lazyWidget.scrollDirection,
          );
        }
      }
      return const BoxConstraints();
    };

    _lazyLayoutNode.onBeforeChildrenLayout = () {
      // Materialise the initial retained range before the layout node iterates
      // its children so newly-created LayoutNodes are resolved in this pass.
      _updateContentGeometry(forceGeometry: true);
    };

    _lazyLayoutNode.onAfterChildrenLayout = _recordMeasuredExtentsAfterLayout;

    _lazyLayoutNode.onLayout = () {
      _laidOutLegacyAccessoryPadding = _legacyAccessoryPadding;
      _keyedMeasurementAnchor = null;
      root.markNativeGeometryChanged(this);
      if (_initialJumpPending && _lazyLayoutNode.hasSize) {
        _initialJumpPending = false;
        _geometryScrollCorrectionPending = false;
        if (_openAtEndPending) {
          if (_viewportExtent > 0.0) _queueInitialEndJump();
        } else {
          _synchroniseNativeOffset(_pixels);
        }
      } else if (_geometryScrollCorrectionPending && _lazyLayoutNode.hasSize) {
        // Child measurement moved the visible anchor in content space. A
        // relative correction keeps it stationary on screen without replacing
        // native momentum, unlike an absolute SCROLL_TO (ADR-0018).
        _geometryScrollCorrectionPending = false;
        final delta = _pendingScrollCorrection;
        _pendingScrollCorrection = 0.0;
        if (delta != 0.0) {
          root.queueMutation(
            CorrectScrollOffsetMutation(id: nativeId, delta: delta),
          );
        }
      }
    };

    _attachController(lazyWidget.controller);
  }

  @override
  void performRebuild() {
    super.performRebuild();
    _resolvePadding();
    _lazyLayoutNode.scrollDirection = lazyWidget.scrollDirection;
    _lazyLayoutNode.padding = _resolvedPadding;
    _updateContentGeometry(forceGeometry: true);
  }

  bool _resolvePadding() {
    final textDir = Directionality.maybeOf(this);
    final resolved = lazyWidget.padding?.resolve(textDir) ?? EdgeInsets.zero;
    if (_resolvedPadding == resolved) return false;

    _resolvedPadding = resolved;
    _lazyLayoutNode.padding = _resolvedPadding;
    if (_lazyLayoutNode.hasSize) {
      _lazyLayoutNode.markNeedsLayout();
    }
    return true;
  }

  bool _delegateRequiresRebuild(
    SliverChildDelegate next,
    SliverChildDelegate previous,
  ) {
    if (next.runtimeType != previous.runtimeType) return true;
    return next.shouldRebuild(previous);
  }

  @override
  void Function(Element? replacement)? prepareIncompatibleChildReplacement(
    Element? oldChild,
    Widget? newWidget,
  ) {
    final rebound = _reboundRow;
    if (rebound != null && newWidget == null) {
      for (
        var ancestor = oldChild?.parent;
        ancestor != null && ancestor != this;
        ancestor = ancestor.parent
      ) {
        // The exiting slot is already being replaced by the range update.
        // Its descendants have no separate retained slot to publish.
        if (identical(ancestor, rebound)) return null;
      }
    }
    return super.prepareIncompatibleChildReplacement(oldChild, newWidget);
  }

  @override
  void update(NativeControl newWidget) {
    final oldWidget = lazyWidget;
    final incoming = newWidget as LazyScrollView;
    final delegateChanged = _delegateRequiresRebuild(
      incoming.childrenDelegate,
      oldWidget.childrenDelegate,
    );

    final delegate = incoming.childrenDelegate;
    final hasIndexLookup = switch (delegate) {
      SliverChildBuilderDelegate(:final findChildIndexCallback) =>
        findChildIndexCallback != null,
      SliverChildListDelegate() => true,
      _ => false,
    };

    // In an end-following forward history, zero can be an older reader's
    // position. Keep its keyed anchor when history is prepended. A history
    // that fits still follows the end, and ordinary lists keep their top.
    final canAnchorAtStart =
        _pixels == 0.0 &&
        oldWidget.keepsEndVisible &&
        !oldWidget.reverse &&
        maxScrollExtent > 0.5;
    (Key key, int index, double offset)? anchor;
    if (delegateChanged &&
        oldWidget is! PlainUIKitLazyScrollView &&
        hasIndexLookup &&
        oldWidget.strategy is ListViewportStrategy &&
        incoming.strategy is ListViewportStrategy &&
        _lazyLayoutNode.hasSize &&
        (_pixels > 0.0 || canAnchorAtStart) &&
        _uncommittedScrollTos == 0 &&
        !_isAnimating &&
        oldWidget.scrollDirection == incoming.scrollDirection &&
        oldWidget.reverse == incoming.reverse) {
      final oldAnchor = _keyedMeasurementAnchor;
      final (visibleStart, visibleEnd) = visibleRange;
      final retainedAnchor =
          oldAnchor == null || delegate.findIndexByKey(oldAnchor) == null
          ? null
          : oldWidget.childrenDelegate.findIndexByKey(oldAnchor);
      final start = retainedAnchor ?? visibleStart;
      final end = retainedAnchor ?? visibleEnd;
      for (var index = start; index <= end; index++) {
        final row = _childElements[index]?.widget;
        final key = row == null ? null : _rowKey(row);
        if (key == null) continue;

        final nextIndex = delegate.findIndexByKey(key);
        final offset = oldWidget.strategy.logicalOffsetForIndex(index);
        if (nextIndex == null || offset == null) continue;

        anchor = (key, nextIndex, offset);
        break;
      }
    }

    // Child reconciliation and strategy-owned geometry state have independent
    // lifecycles. Builder delegates legitimately report that they should
    // rebuild on hot reload (and on ordinary parent rebuilds), but that alone
    // does not invalidate a compatible strategy's learned extent model.
    //
    // Let the strategy decide whether its state can be adopted. This keeps
    // sparse measurements/estimates stable across rebuilds while the delegate
    // still reconciles the retained child widgets below.
    if (incoming.strategy.runtimeType == oldWidget.strategy.runtimeType) {
      incoming.strategy.adoptStateFrom(oldWidget.strategy);
    }

    final strategy = incoming.strategy;
    if (delegateChanged && hasIndexLookup && strategy is ListViewportStrategy) {
      strategy._remapMeasurements(delegate, delegate.estimatedChildCount!);
    }

    if (anchor != null) {
      final (key, index, previousOffset) = anchor;
      final offset = incoming.strategy.logicalOffsetForIndex(index);
      if (offset != null) {
        // Keyed data edits move content just as leading measurements do.
        // Correct before choosing the retained range, so the same visible
        // elements survive and the native host keeps its live momentum.
        final correction = offset - previousOffset;
        // Rebuilding the sparse prefix index can change floating-point
        // addition order without moving a row. Use the same geometric
        // tolerance as measured extents; a false command would override the
        // native viewport-only reader mapping.
        if (correction.abs() > 1e-9) {
          final corrected = max(0.0, _pixels + correction);
          _pendingScrollCorrection += corrected - _pixels;
          _pixels = corrected;
          _geometryScrollCorrectionPending = true;
          _keyedMeasurementAnchor = key;
        }
      }
    }

    super.update(newWidget);
    final updated = lazyWidget;
    _resolvePadding();
    if (oldWidget.cacheExtent != updated.cacheExtent ||
        oldWidget.scrollDirection != updated.scrollDirection) {
      _resetAdaptiveCache();
    }

    _lazyLayoutNode.scrollDirection = updated.scrollDirection;
    _lazyLayoutNode.shrinkWrap = updated.shrinkWrap;
    _lazyLayoutNode.padding = _resolvedPadding;

    if (oldWidget.controller != updated.controller) {
      _detachControllerInternal(oldWidget.controller);
      _attachController(updated.controller);
    }

    // A new delegate can change widgets/keys without changing the numeric
    // retained range. A new strategy, padding, axis, reverse or Directionality
    // can change child geometry without changing indexes. Reconcile and
    // reposition explicitly rather than using range equality as a shortcut.
    _updateContentGeometry(
      reconcileChildren: delegateChanged,
      forceGeometry: true,
    );
    if (_lazyLayoutNode.hasSize) {
      _lazyLayoutNode.markNeedsLayout();
    }
  }

  bool _updateContentGeometry({
    bool reconcileChildren = false,
    bool forceGeometry = false,
  }) {
    if (!_lazyLayoutNode.hasSize) return false;

    final constraints = _lazyLayoutNode.constraints!;
    final itemCount = _itemCount;

    final natural = lazyWidget.strategy.computeContentSize(
      constraints: constraints,
      itemCount: itemCount,
      padding: _resolvedPadding,
      scrollDirection: lazyWidget.scrollDirection,
    );

    _lazyLayoutNode.naturalMainExtent =
        lazyWidget.scrollDirection == Axis.vertical
        ? natural.height
        : natural.width;
    final contentSize = _anchorReversedContent(natural);

    final contentSizeChanged = _lazyLayoutNode.contentSize != contentSize;
    if (contentSizeChanged) {
      _lazyLayoutNode.contentSize = contentSize;
      root.markPropertyChanged(nativeId);
    }

    if (isPageViewport) _preparePageGeometry();

    // Tab selection transfers clearance between padding and the viewport.
    // The previous viewport can still be resolved during reconciliation,
    // and UIKit may also be changing its automatic insets in this batch.
    // Leave the position to the native geometry owner during that transfer.
    final transfersAccessoryClearance =
        _legacyAccessoryPadding != _laidOutLegacyAccessoryPadding;
    if (!transfersAccessoryClearance) _followEnd();

    // Native keyboard reveal may make an offset beyond the base content extent
    // legal. An offset callback alone must not replay a Dart clamp over that
    // range; only a changed content model requires this geometry correction.
    if (!transfersAccessoryClearance &&
        contentSizeChanged &&
        _pixels > maxScrollExtent &&
        (!isPageViewport || _viewportExtent > 0.0)) {
      _geometryScrollCorrectionPending = false;
      _pendingScrollCorrection = 0.0;
      _completeAnimationWaiters();
      _queueScrollTo(maxScrollExtent, notifyImmediately: true);

      // Keep the caller's reconciliation mode. A delegate update may shift
      // keys while its new extent clamps the offset; jumpTo's range-only pass
      // would retain old indexes and mount a second copy at each new index.
    }

    return _evaluateVirtualisation(
      reconcileChildren: reconcileChildren,
      forceGeometry: forceGeometry || contentSizeChanged,
    );
  }

  void _preparePageGeometry() {
    final extent = _viewportExtent;
    final oldExtent = _laidOutPageExtent;
    final startup = _startupPage;
    if (extent == oldExtent && startup == null) return;

    _laidOutPageExtent = extent;
    if (extent <= 0.0) {
      if (oldExtent > 0.0) _startupPage = _pixels / oldExtent;
      return;
    }

    if (startup != null) {
      _startupPage = null;
      _pixels = _pagePixels(startup);
      _initialJumpPending = true;
    } else if (oldExtent > 0.0) {
      // Prepare the range for the resized viewport. The host maps its live
      // offset in the same geometry batch and confirms the resulting sample.
      _pixels = _pagePixels(_pixels / oldExtent);
    }
    _resetAdaptiveCache();
  }

  double _pagePixels(num page) =>
      page.clamp(0, max(0, _itemCount - 1)) * _viewportExtent;

  /// ADR-0049 end-following on the Dart side. Opening at the end issues the
  /// existing initial native jump once. Afterwards, an at-end position only
  /// mirrors the new end so the retained range prepares trailing rows; the
  /// native host performs the move in its layout pass, and its scroll
  /// observation corrects this value if the platform owned the position.
  void _followEnd() {
    if (!lazyWidget.keepsEndVisible) {
      _cancelInitialEndJump();
      _previousEndExtent = null;
      return;
    }
    if (_viewportExtent <= 0.0) return;

    final end = maxScrollExtent;
    final previous = _previousEndExtent;
    _previousEndExtent = end;

    if (_openAtEndPending) {
      _pixels = end;
      _initialJumpPending = true;
      return;
    }

    final explicit = _uncommittedScrollTos > 0 || _isAnimating;
    final wasAtEnd = previous != null && (_pixels - previous).abs() <= 0.5;
    if (wasAtEnd && !explicit && _pixels != end) {
      _pixels = end;
    }
  }

  /// A reversed main axis (`reverse`, or a horizontal RTL list) places scroll
  /// offset zero at the viewport's trailing edge, so content shorter than the
  /// viewport hugs that edge (pinned Flutter 3.47.2 oracle, ADR-0017).
  /// Extending the main-axis extent to the viewport keeps the scroll range at
  /// zero while reversed child frames, measured from the content end, land on
  /// the trailing edge inside the native content bounds. A shrink-wrapped
  /// viewport is already content-sized unless its constraints force it longer.
  Size _anchorReversedContent(Size natural) {
    final viewport = _viewportExtent;
    if (!_mainAxisReversed || !viewport.isFinite || viewport <= 0.0) {
      return natural;
    }

    return lazyWidget.scrollDirection == Axis.vertical
        ? Size(natural.width, max(natural.height, viewport))
        : Size(max(natural.width, viewport), natural.height);
  }

  bool _evaluateVirtualisation({
    bool reconcileChildren = false,
    bool forceGeometry = false,
  }) {
    if (!_lazyLayoutNode.hasSize) return false;

    final vExtent = _viewportExtent;
    if (vExtent <= 0.0) return false;

    final constraints = _lazyLayoutNode.constraints!;
    final itemCount = _itemCount;

    var (targetStart, targetEnd) = lazyWidget.strategy.computeRetainedRange(
      scrollOffset: _pixels,
      viewportExtent: vExtent,
      cacheExtentBefore: _cacheExtentBefore,
      cacheExtentAfter: _cacheExtentAfter,
      itemCount: itemCount,
      padding: _resolvedPadding,
      scrollDirection: lazyWidget.scrollDirection,
      constraints: constraints,
      mainAxisReversed: _mainAxisReversed,
    );

    final interval = _requiredVisibleInterval;
    if (interval != null) {
      final (first, last) = _requiredIndices(interval.$1, interval.$2);
      targetStart = min(targetStart, first);
      targetEnd = max(targetEnd, last);
    }

    return _syncMountedRange(
      targetStart,
      targetEnd,
      keepAlive: _focusedChildIndex(),
      reconcileExisting: reconcileChildren,
      forceGeometry: forceGeometry,
    );
  }

  /// The index of the mounted child that contains the focused editor.
  ///
  /// UIKit and Android own the first responder: removing the focused native
  /// editor makes the platform end editing and hide the keyboard. Flutter
  /// keeps a focused EditableText alive outside the cache extent, so only that
  /// one child is retained; the contiguous retained range is unchanged.
  ///
  /// A keyed child is kept at the index its key resolves to in the current
  /// delegate, as reconciliation matches it, so a keyed insertion before it
  /// keeps the same Element. Otherwise its mounted index is kept.
  int? _focusedChildIndex() {
    final focused = root.focusedClient;
    if (focused is! Element) return null;

    Element? node = focused as Element;
    while (node != null && !identical(node.parent, this)) {
      node = node.parent;
    }
    if (node == null) return null;

    for (final entry in _childElements.entries) {
      if (!identical(entry.value, node)) continue;

      final key = _rowKey(node.widget);
      final moved = key == null
          ? null
          : lazyWidget.childrenDelegate.findIndexByKey(key);
      return moved != null && moved >= 0 ? moved : entry.key;
    }
    return null;
  }

  bool _recordMeasuredExtentsAfterLayout() {
    // Variable-extent measurement is allowed to refine geometry, but it must
    // never visibly move content that was already under the user's finger.
    // Capture the first visible child's logical content offset before applying
    // new measurements. If measured children before it grow/shrink, compensate
    // the scroll position by exactly the same delta (the equivalent of a sliver
    // scrollOffsetCorrection).
    int? anchorIndex;
    double? anchorOffsetBefore;
    final (visibleStart, visibleEnd) = _visibleRangeAt(_pixels);

    // On first layout, follow the measured end until the initial jump is sent.
    if (!_openAtEndPending && visibleStart <= visibleEnd) {
      // Keyed reconciliation already selected the reader's row. With leading
      // padding, estimated new rows may now intersect the viewport before it.
      // Use the same key until this layout commits the relative correction.
      final key = _keyedMeasurementAnchor;
      final keyedIndex = key == null || _requiredVisibleInterval != null
          ? null
          : lazyWidget.childrenDelegate.findIndexByKey(key);
      anchorIndex = keyedIndex ?? visibleStart;
      anchorOffsetBefore = lazyWidget.strategy.logicalOffsetForIndex(
        anchorIndex,
      );
    }

    var measurementChanged = false;
    for (final entry in _childElements.entries) {
      // Every laid-out child is measured, so no row is drawn in an estimated
      // slot (ADR-0018). Children before the visible anchor move it in content
      // space; the relative correction below keeps it still on screen. ADR-0043
      // scoped preparation keeps its approved shape: it records no leading
      // children, because its batch admits no correction.
      if (_requiredVisibleInterval != null &&
          visibleStart <= visibleEnd &&
          entry.key < visibleStart) {
        continue;
      }
      final layoutRoot = _layoutRootForBranch(entry.value);
      if (layoutRoot == null || !layoutRoot.layoutNode.hasSize) continue;
      final extent = lazyWidget.scrollDirection == Axis.vertical
          ? layoutRoot.layoutNode.size.height
          : layoutRoot.layoutNode.size.width;
      final strategy = lazyWidget.strategy;
      final changed = strategy is ListViewportStrategy
          ? strategy._recordKeyedExtent(
              entry.key,
              extent,
              entry.value.widget.key,
            )
          : strategy.recordMeasuredChildExtent(entry.key, extent);
      measurementChanged = changed || measurementChanged;
    }

    if (!measurementChanged) {
      // Frames may still need to be refreshed after a viewport constraint
      // change even when fixed extents mean no measurement metadata changed.
      _positionMountedChildren(forceGeometry: false);
      return false;
    }

    // Dart owns the offset during its own jumps and animations; the native
    // animator replays absolute positions, so a relative shift would be lost.
    if (anchorIndex != null &&
        anchorOffsetBefore != null &&
        _uncommittedScrollTos == 0 &&
        !_isAnimating) {
      final anchorOffsetAfter = lazyWidget.strategy.logicalOffsetForIndex(
        anchorIndex,
      );
      if (anchorOffsetAfter != null) {
        final correction = anchorOffsetAfter - anchorOffsetBefore;
        if (correction.abs() > 1e-9) {
          // Do not notify ScrollController listeners here. This is a geometry
          // correction performed during layout, not user scroll input. Flutter
          // uses the same distinction for sliver scroll-offset corrections.
          final corrected = max(0.0, _pixels + correction);
          _pendingScrollCorrection += corrected - _pixels;
          _pixels = corrected;
          _geometryScrollCorrectionPending = true;
        }
      }
    }

    // Measurement can change both total extent and the set of children needed
    // to cover the viewport/cache window. Return true only when new layout
    // children were introduced/removed so LazyScrollLayoutNode performs
    // another child-layout pass before native materialisation.
    return _updateContentGeometry(forceGeometry: true);
  }

  bool _syncMountedRange(
    int newStart,
    int newEnd, {
    int? keepAlive,
    Set<int>? indexedWindow,
    bool reconcileExisting = false,
    bool forceGeometry = false,
  }) {
    final oldElements = Map<int, Element>.of(_childElements);
    var structuralChanged = false;
    final indices =
        indexedWindow ??
        Iterable<int>.generate(
          max(0, newEnd - newStart + 1),
          (i) => newStart + i,
        );
    bool contains(int index) =>
        indexedWindow?.contains(index) ??
        (index >= newStart && index <= newEnd);

    // A kept-alive child sits outside the contiguous range only while it holds
    // focus. It is rebuilt and positioned like any other mounted child.
    final keptAlive =
        keepAlive != null && !contains(keepAlive) && keepAlive < _itemCount
        ? keepAlive
        : null;

    if (reconcileExisting) {
      final desiredWidgets = <int, Widget>{};
      final desiredIndices = <int>[...indices, ?keptAlive];
      for (final index in desiredIndices) {
        builderCallCount++;
        final childWidget = _buildRow(index);
        if (childWidget != null) {
          desiredWidgets[index] = childWidget;
        }
      }

      final unusedOld = <Element>{...oldElements.values};
      final oldByKey = <Key, Element>{};
      for (final element in oldElements.values) {
        final key = _rowKey(element.widget);
        if (key != null && oldByKey.containsKey(key)) {
          throw FrameworkError(
            'Duplicate sibling key $key found in mounted lazy children. '
            'Keys must be unique among siblings.',
          );
        }
        if (key != null) {
          oldByKey[key] = element;
        }
      }

      final callbackCandidates = <int, Element>{};
      for (final entry in oldByKey.entries) {
        final newIndex = lazyWidget.childrenDelegate.findIndexByKey(entry.key);
        if (newIndex == null ||
            (newIndex != keptAlive && !contains(newIndex))) {
          continue;
        }
        final existing = callbackCandidates[newIndex];
        if (existing != null && !identical(existing, entry.value)) {
          throw FrameworkError(
            'findChildIndexCallback mapped multiple lazy child keys to index '
            '$newIndex. Each retained logical index must be unique.',
          );
        }
        callbackCandidates[newIndex] = entry.value;
      }

      final desiredKeys = <Key>{};
      final reconciled = <int, Element>{};
      for (final entry in desiredWidgets.entries) {
        final index = entry.key;
        final childWidget = entry.value;
        final key = _rowKey(childWidget);
        if (key != null && !desiredKeys.add(key)) {
          throw FrameworkError(
            'Duplicate sibling key $key found in lazy child delegate output. '
            'Keys must be unique among retained siblings.',
          );
        }

        Element? candidate;
        final callbackCandidate = callbackCandidates[index];
        if (callbackCandidate != null &&
            unusedOld.contains(callbackCandidate) &&
            Widget.canUpdate(callbackCandidate.widget, childWidget)) {
          candidate = callbackCandidate;
        } else {
          final sameIndex = oldElements[index];
          if (sameIndex != null &&
              unusedOld.contains(sameIndex) &&
              Widget.canUpdate(sameIndex.widget, childWidget)) {
            candidate = sameIndex;
          } else {
            final keyed = key == null ? null : oldByKey[key];
            if (keyed != null &&
                unusedOld.contains(keyed) &&
                Widget.canUpdate(keyed.widget, childWidget)) {
              candidate = keyed;
            }
          }
        }

        final updated = updateChild(candidate, childWidget, index);
        if (candidate != null) {
          unusedOld.remove(candidate);
        }
        if (updated != null) {
          reconciled[index] = updated;
          if (!identical(oldElements[index], updated)) {
            structuralChanged = true;
          }
        }
      }

      for (final old in unusedOld) {
        deactivateChild(old);
        disposeCallCount++;
        structuralChanged = true;
      }

      if (oldElements.length != reconciled.length) {
        structuralChanged = true;
      }
      _childElements
        ..clear()
        ..addAll(reconciled);
    } else {
      // Range-only scrolling keeps all overlapping indexes untouched. Only
      // entering indexes invoke the builder; only exiting indexes are disposed.
      final next = <int, Element>{};
      for (final entry in oldElements.entries) {
        if (contains(entry.key) || entry.key == keptAlive) {
          next[entry.key] = entry.value;
        }
      }

      // Row reuse (ADR-0052): an exiting row whose subtree holds no State is
      // updated to an entering index instead of being disposed while the
      // entering row is built from nothing, so its native views stay alive and
      // reconciliation sends only what differs. A row holding State is never
      // reused: State belongs to one row for its whole life.
      final spare = [
        // A page can carry a live native child scroll offset without Dart State.
        if (!isPageViewport && indexedWindow == null)
          for (final entry in oldElements.entries)
            if (!next.containsKey(entry.key) && !_holdsState(entry.value))
              entry.value,
      ];

      for (final index in indices) {
        if (next.containsKey(index)) continue;
        builderCallCount++;
        final childWidget = _buildRow(index);
        if (childWidget == null) continue;

        Element? reused;
        for (var i = 0; i < spare.length; i++) {
          if (Widget.canUpdate(spare[i].widget, childWidget)) {
            reused = spare.removeAt(i);
            break;
          }
        }

        final Element? childElement;
        _reboundRow = reused;
        try {
          childElement = updateChild(reused, childWidget, index);
        } finally {
          _reboundRow = null;
        }
        if (childElement != null) {
          next[index] = childElement;
          structuralChanged = true;
        }
      }

      for (final entry in oldElements.entries) {
        if (!next.containsValue(entry.value)) {
          deactivateChild(entry.value);
          disposeCallCount++;
          structuralChanged = true;
        }
      }

      _childElements
        ..clear()
        ..addAll(next);
    }

    final rangeChanged = newStart != _retainedStart || newEnd != _retainedEnd;
    _retainedStart = newStart;
    _retainedEnd = newEnd;

    _positionMountedChildren(
      forceGeometry: forceGeometry || rangeChanged || structuralChanged,
    );

    if (indexedWindow != null) {
      if (structuralChanged) root.markNativeStructureChanged();
      return structuralChanged;
    }

    // Keep the soft Dart prefetch boundary well inside the hard native
    // prepared-window gate once predictive runway has grown. Scrollbar thumbs
    // on very long lists can translate a visually slow finger movement into
    // more than a viewport of logical travel between two platform frames. If
    // Dart waits until only ~0.35 viewport remains, UIKit can hit the hard gate,
    // get clamped backwards, then be released forwards after the next commit.
    // That produces the visible shake/flicker seen during slow thumb drags.
    //
    // Half of the maximum predictive runway gives the framework multiple
    // viewport widths of warning while preserving bounded O(viewport) work.
    // The 60% cap below keeps ordinary/base caches unchanged, so small in-cache
    // finger movement still remains zero-work.
    final viewportReserve = _viewportExtent * (_maxPredictiveViewports * 0.50);
    final baseReserve = lazyWidget.cacheExtent * 0.60;

    // Keep a guard band inside each prepared side, but never let that guard
    // consume more than 60% of that side's cache. Predictive runway may grow
    // asymmetrically, so calculate the reserve independently per direction.
    double reserveFor(double preparedExtent) {
      if (preparedExtent <= 0.0) return 0.0;
      return min(preparedExtent * 0.60, max(baseReserve, viewportReserve));
    }

    final beforeReserve = reserveFor(_cacheExtentBefore);
    final afterReserve = reserveFor(_cacheExtentAfter);
    _safeWindowStart = max(
      0.0,
      _pixels - max(0.0, _cacheExtentBefore - beforeReserve),
    );
    _safeWindowEnd = min(
      maxScrollExtent,
      _pixels + max(0.0, _cacheExtentAfter - afterReserve),
    );

    // Publish the full materialised runway to the native scroll host. Native
    // physical scrolling may move freely inside this interval. If a scrollbar
    // thumb or an unusually fast fling requests an offset outside it, the host
    // temporarily keeps the viewport on already-backed content while reporting
    // the requested logical offset to Dart. The next platform-frame flush then
    // materialises that destination and expands this window atomically with the
    // entering native views, so an unbacked viewport is never presented.
    final previousPreparedStart = _preparedWindowStart;
    final previousPreparedEnd = _preparedWindowEnd;
    if (lazyWidget.cacheExtent <= 0.0) {
      // cacheExtent == 0 intentionally opts out of runway buffering. Preserve
      // existing semantics rather than turning every pixel into a native gate.
      _preparedWindowStart = 0.0;
      _preparedWindowEnd = maxScrollExtent;
    } else {
      _preparedWindowStart = max(0.0, _pixels - _cacheExtentBefore);
      _preparedWindowEnd = min(maxScrollExtent, _pixels + _cacheExtentAfter);
    }
    if (previousPreparedStart != _preparedWindowStart ||
        previousPreparedEnd != _preparedWindowEnd) {
      root.markPropertyChanged(nativeId);
    }

    if (structuralChanged) {
      root.markNativeStructureChanged();
    }

    return structuralChanged;
  }

  Widget? _buildRow(int index) =>
      lazyWidget.childrenDelegate.build(this, index);

  Key? _rowKey(Widget widget) => widget.key;

  Offset _rowLayoutOffset(Rect frame) => frame.topLeft;

  void _positionMountedChildren({required bool forceGeometry}) {
    if (!_lazyLayoutNode.hasSize) return;
    final constraints = _lazyLayoutNode.constraints!;
    final contentSize = _lazyLayoutNode.contentSize;
    final activeNodes = <LayoutNode>[];
    final sortedIndices = _childElements.keys.toList()..sort();

    for (final index in sortedIndices) {
      final branch = _childElements[index]!;
      final layoutRoot = _layoutRootForBranch(branch);
      if (layoutRoot == null) continue;
      final childNode = layoutRoot.layoutNode;
      activeNodes.add(childNode);

      final frame = lazyWidget.strategy.computeChildFrame(
        index: index,
        constraints: constraints,
        padding: _resolvedPadding,
        scrollDirection: lazyWidget.scrollDirection,
        contentSize: contentSize,
        mainAxisReversed: _mainAxisReversed,
        crossAxisReversed: _crossAxisReversed,
      );

      final parentData = childNode.parentData;
      final offset = _rowLayoutOffset(frame);
      if (parentData is BoxParentData && parentData.offset != offset) {
        parentData.offset = offset;
        forceGeometry = true;
      }
    }

    _lazyLayoutNode.setChildren(activeNodes);
    if (forceGeometry) {
      root.markNativeGeometryChanged(this);
    }
  }

  LayoutElement? _layoutRootForBranch(Element branch) {
    if (branch is LayoutElement) return branch;

    LayoutElement? result;
    branch.visitChildren((child) {
      if (result != null) return;
      result = _layoutRootForBranch(child);
    });
    return result;
  }

  @override
  void attachLayoutChild(LayoutElement child, Element branch) {
    final node = layoutNode;
    if (node is MultiChildLayoutNode) {
      if (!node.children.contains(child.layoutNode)) {
        node.addChild(child.layoutNode);
      }
    } else {
      super.attachLayoutChild(child, branch);
    }
  }

  @override
  void visitChildren(ElementVisitor visitor) {
    final sortedIndices = _childElements.keys.toList()..sort();
    for (final index in sortedIndices) {
      final child = _childElements[index];
      if (child != null) {
        visitor(child);
      }
    }
  }

  @override
  void unmount() {
    _completeAnimationWaiters();
    _detachControllerInternal(
      lazyWidget.controller,
      cancelNativeAnimation: false,
    );

    // Element._unmountSubtree() has already recursively deactivated and
    // unmounted every child before invoking this element's unmount(). Calling
    // deactivateChild() here would try to deactivate those defunct children a
    // second time and breaks hot restart / subtree replacement. The map is
    // only this element's retained-range bookkeeping at this point.
    disposeCallCount += _childElements.length;
    _childElements.clear();

    super.unmount();
  }

  void _attachController(ScrollController? controller) {
    if (controller != null && controller.initialScrollOffset != 0.0) {
      _cancelInitialEndJump();
    }

    // A keepsEndVisible view opens at its end unless the application asked
    // for a nonzero initial offset (owner decision, ADR-0049).
    if (lazyWidget.keepsEndVisible &&
        _previousEndExtent == null &&
        (controller == null || controller.initialScrollOffset == 0.0)) {
      _openAtEndPending = true;
    }

    _controller = controller;
    if (controller != null) {
      _pixels = controller.initialScrollOffset;
      controller.attach(this);
      if (controller is PageController) {
        _startupPage = controller.initialPage.toDouble();
        _lazyLayoutNode.markNeedsLayout();
      } else if (_lazyLayoutNode.hasSize) {
        _synchroniseNativeOffset(controller.initialScrollOffset);
      } else {
        _initialJumpPending = true;
      }
    }
    root.markEventsChanged(nativeId);
  }

  void _detachControllerInternal(
    ScrollController? controller, {
    bool cancelNativeAnimation = true,
  }) {
    if (controller == null || !identical(_controller, controller)) return;

    final hadAnimation = _isAnimating;
    if (cancelNativeAnimation && hadAnimation) {
      final current = _pixels.clamp(0.0, maxScrollExtent);
      _completeAnimationWaiters(markEvents: false);
      _queueScrollTo(current, notifyImmediately: false);
    } else {
      _completeAnimationWaiters(markEvents: false);
    }

    controller.detach(this);
    _controller = null;
    root.markEventsChanged(nativeId);
  }

  @override
  void detachController(ScrollController controller) {
    _detachControllerInternal(controller);
  }

  Map<String, NativeValue> get _plainProperties => super.properties;

  @override
  Map<String, NativeValue> get properties {
    final props = Map<String, NativeValue>.of(super.properties);
    props['contentWidth'] = NativeValue.double(
      _lazyLayoutNode.hasSize ? _lazyLayoutNode.contentSize.width : 0.0,
    );
    props['contentHeight'] = NativeValue.double(
      _lazyLayoutNode.hasSize ? _lazyLayoutNode.contentSize.height : 0.0,
    );
    props['preparedScrollMin'] = NativeValue.double(
      _lazyLayoutNode.hasSize ? _preparedWindowStart : 0.0,
    );
    props['preparedScrollMax'] = NativeValue.double(
      _lazyLayoutNode.hasSize ? _preparedWindowEnd : 0.0,
    );
    return props;
  }

  @override
  Map<String, Function> get callbacks {
    final map = <String, Function>{};
    map['scroll'] = handleScrollEvent;
    if (_isAnimating) {
      map['scrollAnimationEnd'] = handleScrollAnimationEnd;
    }
    return map;
  }

  void handleScrollEvent([Object? payload]) {
    double? offset;
    if (payload is double) {
      offset = payload;
    } else if (payload is num) {
      offset = payload.toDouble();
    } else if (payload is List<int> && payload.length >= 8) {
      final bytes = Uint8List.fromList(payload);
      final byteData = ByteData.sublistView(bytes);
      offset = byteData.getFloat64(0, Endian.little);
    }

    if (offset != null) {
      final previousPixels = _pixels;
      _confirmedPixels = offset;
      _pixels = offset;

      final nowMicros = _scrollClock.elapsedMicroseconds;
      final viewportExtent = _viewportExtent;
      final travel = (offset - previousPixels).abs();
      final destinationIsUncovered = _visibleRangeFallsOutsideRetainedRange(
        offset,
      );
      final maxPredictableTravel = viewportExtent * _maxPredictiveViewports;
      final useRandomAccess =
          !_isAnimating &&
          viewportExtent > 0.0 &&
          destinationIsUncovered &&
          travel > maxPredictableTravel;

      if (useRandomAccess) {
        // Only relocations that outrun the maximum bounded predictive corridor
        // are true random access. Keep those latest-wins and base-cache only so
        // a fast scrollbar scrub never spends work on obsolete intermediate
        // destinations.
        _useBaseCacheForRandomAccess(nowMicros);
      } else {
        // A slow scrollbar drag can still move by more than the ordinary cache
        // on a very long list. Treat any relocation that fits inside the
        // bounded predictive corridor as continuous motion, even if it briefly
        // leaves the old retained range. This lets Dart move the prepared
        // corridor ahead of the thumb instead of repeatedly gating/releasing it.
        _updateAdaptiveCacheForScroll(previousPixels, offset);
      }

      _controller?.notifyListeners();

      if (_viewportExtent > 0.0 &&
          (destinationIsUncovered ||
              _pixels < _safeWindowStart ||
              _pixels > _safeWindowEnd)) {
        _requestVirtualisationLayout();
      }
    }
  }

  void _requestVirtualisationLayout() {
    if (!mounted || !_lazyLayoutNode.hasSize) return;

    // Native scroll callbacks arrive synchronously on the platform UI thread,
    // so never commit framework mutations from inside the callback. Mark the
    // viewport dirty through the canonical LayoutOwner. The native scroll host
    // emits one coalesced internal platform-frame event after this callback
    // unwinds; RuntimeSession consumes the pending flush there. Multiple scroll
    // samples therefore collapse to the latest offset while the prepared-window
    // gate prevents native from presenting content Dart has not committed yet.
    _lazyLayoutNode.markNeedsLayout();
  }

  void handleScrollAnimationEnd([Object? payload]) {
    double? offset;
    if (payload is double) {
      offset = payload;
    } else if (payload is num) {
      offset = payload.toDouble();
    } else if (payload is List<int> && payload.length >= 8) {
      final bytes = Uint8List.fromList(payload);
      final byteData = ByteData.sublistView(bytes);
      offset = byteData.getFloat64(0, Endian.little);
    }

    if (offset != null) {
      _confirmedPixels = offset;
      _pixels = offset;
      _controller?.notifyListeners();
    }

    _requestVirtualisationLayout();

    final completer = _activeAnimationCompleter;
    if (completer != null) {
      final wasAnimating = _isAnimating;
      _activeAnimationCompleter = null;
      if (!completer.isCompleted) {
        completer.complete();
      }
      if (wasAnimating != _isAnimating) {
        root.markEventsChanged(nativeId);
      }
    }
  }

  void _completeAnimationWaiters({bool markEvents = true}) {
    final wasAnimating = _isAnimating;
    final active = _activeAnimationCompleter;
    final pending = _pendingAnimationCompleter;
    _activeAnimationCompleter = null;
    _pendingAnimationCompleter = null;

    if (active != null && !active.isCompleted) {
      active.complete();
    }
    if (pending != null && !pending.isCompleted) {
      pending.complete();
    }
    if (markEvents && wasAnimating != _isAnimating) {
      root.markEventsChanged(nativeId);
    }
  }

  void _synchroniseNativeOffset(double offset) {
    final clamped = offset.clamp(0.0, maxScrollExtent);
    _queueScrollTo(clamped, notifyImmediately: false);
  }

  void _queueInitialEndJump() {
    // UIKit's adjusted insets shrink the visible part of a primary viewport.
    // Request the trailing content edge and let the host clamp to its live
    // maximum. The layout estimate still drives row preparation.
    final content = _lazyLayoutNode.contentSize;
    final target = NativelyPrimaryScrollScope.automaticOf(this)
        ? (lazyWidget.scrollDirection == Axis.vertical
              ? content.height
              : content.width)
        : _pixels;
    if (_initialEndJump?.offset == target) return;

    // Navigation preparation can lay out the list more than once before its
    // first native batch. Keep the destination tied to the latest geometry.
    final command = ScrollToMutation(
      id: nativeId,
      offset: target,
      animated: false,
    );
    _initialEndJump = command;
    root.queueMutation(
      command,
      isCurrent: () => mounted && identical(_initialEndJump, command),
      onSuccess: () {
        if (!identical(_initialEndJump, command)) return;
        _initialEndJump = null;
        _openAtEndPending = false;
        _confirmedPixels = _pixels;
      },
    );
  }

  void _cancelInitialEndJump() {
    if (_openAtEndPending) _initialJumpPending = false;
    _openAtEndPending = false;
    _initialEndJump = null;
  }

  void _queueScrollTo(double clamped, {required bool notifyImmediately}) {
    final previousConfirmed = _confirmedPixels;
    _pixels = clamped;
    _uncommittedScrollTos++;
    root.queueMutation(
      ScrollToMutation(id: nativeId, offset: clamped, animated: false),
      onSuccess: () {
        _uncommittedScrollTos--;
        _confirmedPixels = clamped;
        if (_pixels != clamped) {
          _pixels = clamped;
          _controller?.notifyListeners();
        }
      },
      onFailure: () {
        _uncommittedScrollTos--;
        if (_pixels != previousConfirmed) {
          _pixels = previousConfirmed;
          _controller?.notifyListeners();
        }
      },
    );
    if (notifyImmediately) {
      _controller?.notifyListeners();
    }
  }

  void _queueAnimateTo(
    double clamped, {
    required Duration duration,
    required int curveId,
    required Completer<void> completer,
  }) {
    root.queueMutation(
      ScrollToMutation(
        id: nativeId,
        offset: clamped,
        animated: true,
        duration: duration,
        curveId: curveId,
      ),
      onSuccess: () {
        if (!identical(_pendingAnimationCompleter, completer)) return;
        _pendingAnimationCompleter = null;
        _activeAnimationCompleter = completer;
      },
      onFailure: () {
        // Transaction rollback retains the command and callback for retry.
      },
    );
  }

  @override
  bool get isPageViewport => lazyWidget.pageSnapping != null;

  @override
  double? get page {
    final extent = _viewportExtent;
    return extent > 0.0
        ? (_pixels / extent).clamp(0.0, max(0, _itemCount - 1).toDouble())
        : null;
  }

  @override
  void jumpToPage(int page) {
    if (_viewportExtent > 0.0) {
      jumpTo(_pagePixels(page));
    } else {
      _startupPage = page.toDouble();
    }
  }

  @override
  Future<void> animateToPage(
    int page, {
    required Duration duration,
    required Curve curve,
  }) {
    if (_viewportExtent > 0.0) {
      return animateTo(_pagePixels(page), duration: duration, curve: curve);
    }
    _startupPage = page.toDouble();
    return Future<void>.value();
  }

  // --- ScrollPosition Contract ---

  @override
  double get pixels => _pixels;

  @override
  double get maxScrollExtent {
    if (!_lazyLayoutNode.hasSize) return 0.0;
    final contentExtent = lazyWidget.scrollDirection == Axis.vertical
        ? _lazyLayoutNode.contentSize.height
        : _lazyLayoutNode.contentSize.width;
    final viewportExtent = _viewportExtent;
    return max(0.0, contentExtent - viewportExtent);
  }

  @override
  void jumpTo(double value) {
    if (value.isNaN || value.isInfinite) {
      throw ArgumentError.value(
        value,
        'value',
        'Scroll target offset must be a finite number.',
      );
    }

    _cancelInitialEndJump();
    _completeAnimationWaiters();
    final clamped = value.clamp(0.0, maxScrollExtent);
    _queueScrollTo(clamped, notifyImmediately: true);

    // Programmatic jumps are discrete, imperative position changes rather than
    // a stream of native drag callbacks. Retarget the retained range
    // synchronously so the destination children exist before the queued native
    // ScrollToMutation is committed. This also preserves O(1) large-jump
    // semantics without requiring an external LayoutOwner flush in callers.
    _evaluateVirtualisation();
  }

  @override
  Future<void> animateTo(
    double to, {
    required Duration duration,
    required Curve curve,
  }) {
    if (to.isNaN || to.isInfinite) {
      throw ArgumentError.value(
        to,
        'to',
        'Target scroll offset must be a finite number.',
      );
    }
    if (duration.isNegative) {
      throw ArgumentError.value(
        duration,
        'duration',
        'Animation duration must be non-negative.',
      );
    }
    if (duration.inMicroseconds > maxNativeScrollAnimationDurationMicros) {
      throw ArgumentError.value(
        duration,
        'duration',
        'Animation duration exceeds the native uint32 microsecond limit.',
      );
    }

    final wireCurveId = curveToWireId(curve);

    if (duration == Duration.zero) {
      jumpTo(to);
      return Future<void>.value();
    }

    _cancelInitialEndJump();
    final wasAnimating = _isAnimating;
    _completeAnimationWaiters(markEvents: false);
    final completer = Completer<void>();
    _pendingAnimationCompleter = completer;
    if (wasAnimating != _isAnimating) {
      root.markEventsChanged(nativeId);
    }

    final clamped = to.clamp(0.0, maxScrollExtent);
    _queueAnimateTo(
      clamped,
      duration: duration,
      curveId: wireCurveId,
      completer: completer,
    );
    return completer.future;
  }

  @override
  void notifyListeners() {
    _controller?.notifyListeners();
  }
}
