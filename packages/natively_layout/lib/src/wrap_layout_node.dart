import 'dart:math' as math;

import 'package:natively_geometry/natively_geometry.dart';

import 'box_constraints.dart';
import 'flex_enums.dart';
import 'multi_child_layout_node.dart';
import 'parent_data.dart';

/// Distribution along a run or between runs.
enum WrapAlignment {
  start,
  end,
  center,
  spaceBetween,
  spaceAround,
  spaceEvenly,
}

/// Alignment of children across the thickness of their run.
enum WrapCrossAlignment { start, end, center }

/// Packs consecutive children into rows or columns within the main-axis limit.
class WrapLayoutNode extends MultiChildLayoutNode {
  var _configuration = (
    direction: Axis.horizontal,
    alignment: WrapAlignment.start,
    spacing: 0.0,
    runAlignment: WrapAlignment.start,
    runSpacing: 0.0,
    crossAxisAlignment: WrapCrossAlignment.start,
    textDirection: null as TextDirection?,
    verticalDirection: VerticalDirection.down,
  );

  bool _hasOverflow = false;

  /// Notifies a host that the geometry's overflow flag changed.
  void Function()? onOverflowChanged;

  bool get hasOverflow => _hasOverflow;

  void configure({
    required Axis direction,
    required WrapAlignment alignment,
    required double spacing,
    required WrapAlignment runAlignment,
    required double runSpacing,
    required WrapCrossAlignment crossAxisAlignment,
    required TextDirection? textDirection,
    required VerticalDirection verticalDirection,
  }) {
    if (!spacing.isFinite || !runSpacing.isFinite) {
      throw ArgumentError('Wrap spacing and runSpacing must be finite.');
    }
    final configuration = (
      direction: direction,
      alignment: alignment,
      spacing: spacing,
      runAlignment: runAlignment,
      runSpacing: runSpacing,
      crossAxisAlignment: crossAxisAlignment,
      textDirection: textDirection,
      verticalDirection: verticalDirection,
    );
    if (_configuration == configuration) return;
    _configuration = configuration;
    markNeedsLayout();
  }

  bool get _horizontal => _configuration.direction == Axis.horizontal;

  double _main(Size size) => _horizontal ? size.width : size.height;
  double _cross(Size size) => _horizontal ? size.height : size.width;

  @override
  void performLayout() {
    _requireDirections();
    final bounds = constraints!;
    if (childCount == 0) {
      size = bounds.smallest;
      _updateOverflow(false);
      return;
    }

    final runs = _measureRuns(bounds);
    var contentMain = 0.0;
    var contentCross = _configuration.runSpacing * (runs.length - 1);
    for (final run in runs) {
      contentMain = math.max(contentMain, run.mainExtent);
      contentCross += run.crossExtent;
    }
    size = bounds.constrain(
      _horizontal
          ? Size(contentMain, contentCross)
          : Size(contentCross, contentMain),
    );
    if (!size.width.isFinite || !size.height.isFinite) {
      throw StateError('Wrap could not resolve a finite size.');
    }
    _positionRuns(runs, contentCross);
    _updateOverflow(_main(size) < contentMain || _cross(size) < contentCross);
  }

  List<_WrapRun> _measureRuns(BoxConstraints bounds) {
    final limit = _horizontal ? bounds.maxWidth : bounds.maxHeight;
    final childBounds = _horizontal
        ? BoxConstraints(maxWidth: limit)
        : BoxConstraints(maxHeight: limit);
    final spacing = _configuration.spacing;
    final runs = <_WrapRun>[];
    _WrapRun? run;
    for (var i = 0; i < childCount; i++) {
      final child = children[i];
      child.layout(childBounds, parentUsesSize: true);
      if (!child.size.width.isFinite || !child.size.height.isFinite) {
        throw StateError('Wrap child $i did not resolve a finite size.');
      }

      final main = _main(child.size);
      final cross = _cross(child.size);
      // Match the oracle's tolerance for an item which just fits a run.
      if (run == null || run.mainExtent + spacing + main - limit > 1e-10) {
        run = _WrapRun(i, main, cross);
        runs.add(run);
      } else {
        run.mainExtent += spacing + main;
        run.crossExtent = math.max(run.crossExtent, cross);
        run.end = i + 1;
      }
    }
    return runs;
  }

  void _positionRuns(List<_WrapRun> runs, double contentCross) {
    final config = _configuration;
    final rightToLeft = config.textDirection == TextDirection.rtl;
    final upward = config.verticalDirection == VerticalDirection.up;
    final reverseMain = _horizontal ? rightToLeft : upward;
    final reverseCross = _horizontal ? upward : rightToLeft;
    final crossSpace = math.max(0.0, _cross(size) - contentCross);
    final (runStart, runGap) = _distribute(
      config.runAlignment,
      crossSpace,
      config.runSpacing,
      runs.length,
      reverseCross,
    );
    final crossFraction = switch (config.crossAxisAlignment) {
      WrapCrossAlignment.start => reverseCross ? 1.0 : 0.0,
      WrapCrossAlignment.end => reverseCross ? 0.0 : 1.0,
      WrapCrossAlignment.center => 0.5,
    };

    var crossOffset = runStart;
    for (final run in reverseCross ? runs.reversed : runs) {
      final count = run.end - run.start;
      final (childStart, childGap) = _distribute(
        config.alignment,
        math.max(0.0, _main(size) - run.mainExtent),
        config.spacing,
        count,
        reverseMain,
      );
      var mainOffset = childStart;
      for (var i = 0; i < count; i++) {
        final child = children[reverseMain ? run.end - 1 - i : run.start + i];
        final cross =
            crossOffset +
            (run.crossExtent - _cross(child.size)) * crossFraction;
        final data = child.parentData! as BoxParentData;
        data.offset = _horizontal
            ? Offset(mainOffset, cross)
            : Offset(cross, mainOffset);
        mainOffset += _main(child.size) + childGap;
      }
      crossOffset += run.crossExtent + runGap;
    }
  }

  (double, double) _distribute(
    WrapAlignment alignment,
    double free,
    double gap,
    int count,
    bool reversed,
  ) {
    return switch (alignment) {
      WrapAlignment.start => (reversed ? free : 0, gap),
      WrapAlignment.end => (reversed ? 0 : free, gap),
      WrapAlignment.center => (free / 2, gap),
      WrapAlignment.spaceBetween when count == 1 => (reversed ? free : 0, gap),
      WrapAlignment.spaceBetween => (0, gap + free / (count - 1)),
      WrapAlignment.spaceAround => (free / count / 2, gap + free / count),
      WrapAlignment.spaceEvenly => (
        free / (count + 1),
        gap + free / (count + 1),
      ),
    };
  }

  void _requireDirections() {
    final config = _configuration;
    if (config.textDirection != null) return;
    final needsTextDirection = _horizontal
        ? childCount > 1 || _isDirectional(config.alignment)
        : _isDirectional(config.runAlignment) ||
              config.crossAxisAlignment != WrapCrossAlignment.center;
    if (needsTextDirection) {
      throw StateError(
        'Wrap requires textDirection or an ambient Directionality.',
      );
    }
  }

  bool _isDirectional(WrapAlignment alignment) =>
      alignment == WrapAlignment.start || alignment == WrapAlignment.end;

  void _updateOverflow(bool value) {
    if (_hasOverflow == value) return;
    _hasOverflow = value;
    onOverflowChanged?.call();
  }
}

class _WrapRun {
  _WrapRun(this.start, this.mainExtent, this.crossExtent) : end = start + 1;

  final int start;
  int end;
  double mainExtent;
  double crossExtent;
}
