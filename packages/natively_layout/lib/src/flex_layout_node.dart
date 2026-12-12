// ignore_for_file: prefer_initializing_formals

// FlexLayoutNode implementation for Natively layout.
//
// Conforms to docs/LAYOUT.md, docs/NODE_MODEL.md, and Flutter 3.47.2 compatibility baseline.

import 'dart:math' as math;

import 'package:natively_geometry/natively_geometry.dart';

import 'box_constraints.dart';
import 'flex_enums.dart';
import 'layout_node.dart';
import 'multi_child_layout_node.dart';
import 'parent_data.dart';

/// Describes a finite-main-axis Flex overflow.
///
/// Overflow is a valid layout result, not a structural contract failure. In
/// debug builds Natively reports this diagnostic while preserving deterministic
/// geometry, matching Flutter's distinction between overflow and invalid
/// ParentData/layout contracts.
class FlexOverflowDiagnostic {
  const FlexOverflowDiagnostic({
    required this.axis,
    required this.edge,
    required this.overflow,
    required this.availableMainAxisExtent,
    required this.requiredMainAxisExtent,
  });

  final Axis axis;
  final FlexOverflowEdge edge;
  final double overflow;
  final double availableMainAxisExtent;
  final double requiredMainAxisExtent;

  String get message {
    final guidance = switch (axis) {
      Axis.horizontal =>
        'For a Row, wrap children that can shrink in Flexible or Expanded '
            'to share the available width.',
      Axis.vertical =>
        'For a Column, wrap children that can shrink in Flexible or Expanded '
            'to share the available height. Use a scrollable when the content '
            'needs its full height.',
    };
    return 'A Natively Flex overflowed by ${overflow.toStringAsFixed(1)} logical '
        'pixels on the ${edge.name}. direction=${axis.name}, '
        'available=${availableMainAxisExtent.toStringAsFixed(1)}, '
        'required=${requiredMainAxisExtent.toStringAsFixed(1)}. $guidance';
  }

  @override
  String toString() => message;
}

/// A [LayoutNode] that implements the Flexbox layout algorithm for Row and Column.
///
/// Lays out its children along a given [direction] (main axis), allocating remaining
/// space proportionally to [FlexParentData.flex] factors, and aligning children
/// according to [mainAxisAlignment] and [crossAxisAlignment].
class FlexLayoutNode extends MultiChildLayoutNode {
  /// Creates a [FlexLayoutNode].
  FlexLayoutNode({
    Axis direction = Axis.horizontal,
    MainAxisAlignment mainAxisAlignment = MainAxisAlignment.start,
    MainAxisSize mainAxisSize = MainAxisSize.max,
    CrossAxisAlignment crossAxisAlignment = CrossAxisAlignment.center,
    TextDirection? textDirection,
    VerticalDirection verticalDirection = VerticalDirection.down,
    double spacing = 0.0,
  }) : assert(spacing >= 0.0, 'spacing must be non-negative: $spacing'),
       _direction = direction,
       _mainAxisAlignment = mainAxisAlignment,
       _mainAxisSize = mainAxisSize,
       _crossAxisAlignment = crossAxisAlignment,
       _textDirection = textDirection,
       _verticalDirection = verticalDirection,
       _spacing = spacing {
    if (crossAxisAlignment == CrossAxisAlignment.baseline) {
      throw UnsupportedError(
        'CrossAxisAlignment.baseline is unsupported in Phase 7 because text '
        'baseline measurement is not available in the layout engine.',
      );
    }
  }

  FlexOverflowDiagnostic? _overflowDiagnostic;
  String? _debugLastReportedMessage;
  bool _reportsOverflow = true;

  /// Reuses the structural algorithm without reporting tentative geometry.
  FlexLayoutNode copyIsolatedFlex() => FlexLayoutNode(
    direction: direction,
    mainAxisAlignment: mainAxisAlignment,
    mainAxisSize: mainAxisSize,
    crossAxisAlignment: crossAxisAlignment,
    textDirection: textDirection,
    verticalDirection: verticalDirection,
    spacing: spacing,
  ).._reportsOverflow = false;

  /// The most recent main-axis overflow, or `null` when the Flex fits.
  FlexOverflowDiagnostic? get overflowDiagnostic => _overflowDiagnostic;

  /// Whether the most recent layout exceeded a finite main-axis extent.
  bool get hasOverflow => _overflowDiagnostic != null;

  Axis _direction;
  Axis get direction => _direction;
  set direction(Axis value) {
    if (_direction == value) return;
    _direction = value;
    markNeedsLayout();
  }

  MainAxisAlignment _mainAxisAlignment;
  MainAxisAlignment get mainAxisAlignment => _mainAxisAlignment;
  set mainAxisAlignment(MainAxisAlignment value) {
    if (_mainAxisAlignment == value) return;
    _mainAxisAlignment = value;
    markNeedsLayout();
  }

  MainAxisSize _mainAxisSize;
  MainAxisSize get mainAxisSize => _mainAxisSize;
  set mainAxisSize(MainAxisSize value) {
    if (_mainAxisSize == value) return;
    _mainAxisSize = value;
    markNeedsLayout();
  }

  CrossAxisAlignment _crossAxisAlignment;
  CrossAxisAlignment get crossAxisAlignment => _crossAxisAlignment;
  set crossAxisAlignment(CrossAxisAlignment value) {
    if (value == CrossAxisAlignment.baseline) {
      throw UnsupportedError(
        'CrossAxisAlignment.baseline is unsupported in Phase 7 because text '
        'baseline measurement is not available in the layout engine.',
      );
    }
    if (_crossAxisAlignment == value) return;
    _crossAxisAlignment = value;
    markNeedsLayout();
  }

  TextDirection? _textDirection;
  TextDirection? get textDirection => _textDirection;
  set textDirection(TextDirection? value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsLayout();
  }

  VerticalDirection _verticalDirection;
  VerticalDirection get verticalDirection => _verticalDirection;
  set verticalDirection(VerticalDirection value) {
    if (_verticalDirection == value) return;
    _verticalDirection = value;
    markNeedsLayout();
  }

  double _spacing;
  double get spacing => _spacing;
  set spacing(double value) {
    assert(value >= 0.0, 'spacing must be non-negative: $value');
    if (_spacing == value) return;
    _spacing = value;
    markNeedsLayout();
  }

  @override
  double? get alphabeticBaseline {
    if (direction != Axis.horizontal) return null;
    for (final child in children) {
      final baseline = child.alphabeticBaseline;
      if (baseline != null) {
        return baseline + (child.parentData as BoxParentData).offset.dy;
      }
    }
    return null;
  }

  @override
  void setupParentData(LayoutNode child) {
    if (child.parentData is! FlexParentData) {
      child.parentData = FlexParentData();
    }
  }

  @override
  void performLayout() {
    final constraints = this.constraints!;
    assert(
      constraints.isNormalized,
      'Invalid BoxConstraints passed to FlexLayoutNode: $constraints',
    );

    if (_crossAxisAlignment == CrossAxisAlignment.baseline) {
      throw UnsupportedError(
        'CrossAxisAlignment.baseline is unsupported in Phase 7.',
      );
    }

    final isHorizontal = _direction == Axis.horizontal;
    final needsTextDirection = isHorizontal
        ? childCount > 1 ||
              _mainAxisAlignment == MainAxisAlignment.start ||
              _mainAxisAlignment == MainAxisAlignment.end
        : _crossAxisAlignment == CrossAxisAlignment.start ||
              _crossAxisAlignment == CrossAxisAlignment.end;
    if (_textDirection == null && needsTextDirection) {
      throw StateError(
        'Flex (${_direction.name}) requires an explicit textDirection for '
        'its child order or start/end alignment when no ambient Directionality '
        'has been resolved before layout.',
      );
    }
    final maxMainAxis = isHorizontal
        ? constraints.maxWidth
        : constraints.maxHeight;
    final minMainAxis = isHorizontal
        ? constraints.minWidth
        : constraints.minHeight;
    final maxCrossAxis = isHorizontal
        ? constraints.maxHeight
        : constraints.maxWidth;
    final minCrossAxis = isHorizontal
        ? constraints.minHeight
        : constraints.minWidth;

    final totalSpacing = childCount > 1 ? (childCount - 1) * _spacing : 0.0;

    // 1. Partition children and compute total flex factor.
    var totalFlex = 0;
    final canAllocateFlex = maxMainAxis.isFinite;
    for (var i = 0; i < childCount; i++) {
      final child = children[i];
      final data = child.parentData;
      if (data is FlexParentData && data.flex > 0) {
        if (!canAllocateFlex &&
            (_mainAxisSize == MainAxisSize.max || data.fit == FlexFit.tight)) {
          throw StateError(
            'A flex child (Flexible or Expanded with flex > 0) at index $i '
            'was placed inside a Flex (${_direction.name}) with an unbounded '
            'main-axis constraint ($constraints). ${_mainAxisSize.name} main-axis '
            'sizing with ${data.fit.name} fit requires expansion. Provide a '
            'bounded main axis or use MainAxisSize.min with only loose Flexible children.',
          );
        }
        if (canAllocateFlex) totalFlex += data.flex;
      }
    }

    // 3. Determine cross-axis constraint template for children.
    final bool stretch = _crossAxisAlignment == CrossAxisAlignment.stretch;
    if (stretch && childCount > 0 && !maxCrossAxis.isFinite) {
      throw StateError(
        'Flex (${_direction.name}) with CrossAxisAlignment.stretch requires '
        'a bounded cross axis to give its children a finite tight constraint '
        '($constraints).',
      );
    }

    var allocatedMainAxisExtent = 0.0;
    var maxChildCrossAxisExtent = 0.0;

    // Unbounded shrink-wrap also measures loose flex children intrinsically;
    // there is no finite remaining extent to divide among their flex factors.
    for (var i = 0; i < childCount; i++) {
      final child = children[i];
      final data = child.parentData;
      final flex = (data is FlexParentData) ? data.flex : 0;
      if (canAllocateFlex && flex > 0) continue;

      final BoxConstraints childConstraints;
      if (isHorizontal) {
        childConstraints = BoxConstraints(
          minWidth: 0.0,
          maxWidth: double.infinity,
          minHeight: stretch && maxCrossAxis.isFinite ? maxCrossAxis : 0.0,
          maxHeight: maxCrossAxis,
        );
      } else {
        childConstraints = BoxConstraints(
          minWidth: stretch && maxCrossAxis.isFinite ? maxCrossAxis : 0.0,
          maxWidth: maxCrossAxis,
          minHeight: 0.0,
          maxHeight: double.infinity,
        );
      }

      child.layout(childConstraints, parentUsesSize: true);
      final childSize = child.size;
      final childMain = isHorizontal ? childSize.width : childSize.height;
      final childCross = isHorizontal ? childSize.height : childSize.width;

      allocatedMainAxisExtent += childMain;
      maxChildCrossAxisExtent = math.max(maxChildCrossAxisExtent, childCross);
    }

    // 5. Lay out flex children (flex > 0).
    if (totalFlex > 0) {
      final freeMainAxisSpace = math.max(
        0.0,
        maxMainAxis - allocatedMainAxisExtent - totalSpacing,
      );
      final spacePerFlex = freeMainAxisSpace / totalFlex;

      for (var i = 0; i < childCount; i++) {
        final child = children[i];
        final data = child.parentData;
        final flex = (data is FlexParentData) ? data.flex : 0;
        if (flex == 0) continue;

        final fit = (data is FlexParentData) ? data.fit : FlexFit.loose;
        final allocatedChildExtent = spacePerFlex * flex;

        final BoxConstraints childConstraints;
        if (isHorizontal) {
          childConstraints = BoxConstraints(
            minWidth: fit == FlexFit.tight ? allocatedChildExtent : 0.0,
            maxWidth: allocatedChildExtent,
            minHeight: stretch && maxCrossAxis.isFinite ? maxCrossAxis : 0.0,
            maxHeight: maxCrossAxis,
          );
        } else {
          childConstraints = BoxConstraints(
            minWidth: stretch && maxCrossAxis.isFinite ? maxCrossAxis : 0.0,
            maxWidth: maxCrossAxis,
            minHeight: fit == FlexFit.tight ? allocatedChildExtent : 0.0,
            maxHeight: allocatedChildExtent,
          );
        }

        child.layout(childConstraints, parentUsesSize: true);
        final childSize = child.size;
        final childMain = isHorizontal ? childSize.width : childSize.height;
        final childCross = isHorizontal ? childSize.height : childSize.width;

        allocatedMainAxisExtent += childMain;
        maxChildCrossAxisExtent = math.max(maxChildCrossAxisExtent, childCross);
      }
    }

    // 6. Compute container size.
    final double containerMainAxisExtent;
    if (_mainAxisSize == MainAxisSize.max) {
      if (maxMainAxis.isFinite) {
        containerMainAxisExtent = maxMainAxis;
      } else {
        containerMainAxisExtent = math.max(
          minMainAxis,
          allocatedMainAxisExtent + totalSpacing,
        );
      }
    } else {
      containerMainAxisExtent = math.min(
        maxMainAxis,
        math.max(minMainAxis, allocatedMainAxisExtent + totalSpacing),
      );
    }

    final double containerCrossAxisExtent;
    if (minCrossAxis == maxCrossAxis && maxCrossAxis.isFinite) {
      containerCrossAxisExtent = maxCrossAxis;
    } else if (stretch && maxCrossAxis.isFinite) {
      containerCrossAxisExtent = maxCrossAxis;
    } else {
      containerCrossAxisExtent = math.min(
        maxCrossAxis,
        math.max(minCrossAxis, maxChildCrossAxisExtent),
      );
    }

    size = isHorizontal
        ? Size(containerMainAxisExtent, containerCrossAxisExtent)
        : Size(containerCrossAxisExtent, containerMainAxisExtent);

    final requiredMainAxisExtent = allocatedMainAxisExtent + totalSpacing;
    final overflowAmount = maxMainAxis.isFinite
        ? math.max(0.0, requiredMainAxisExtent - containerMainAxisExtent)
        : 0.0;
    if (overflowAmount > 0.0) {
      final FlexOverflowEdge edge;
      if (isHorizontal) {
        edge = _textDirection == TextDirection.rtl
            ? FlexOverflowEdge.left
            : FlexOverflowEdge.right;
      } else {
        edge = _verticalDirection == VerticalDirection.up
            ? FlexOverflowEdge.top
            : FlexOverflowEdge.bottom;
      }
      _overflowDiagnostic = FlexOverflowDiagnostic(
        axis: _direction,
        edge: edge,
        overflow: overflowAmount,
        availableMainAxisExtent: containerMainAxisExtent,
        requiredMainAxisExtent: requiredMainAxisExtent,
      );
    } else {
      _overflowDiagnostic = null;
    }
    if (_reportsOverflow) _debugReportOverflow();

    // 7. Position children according to MainAxisAlignment and CrossAxisAlignment.
    final actualRemainingSpace = math.max(
      0.0,
      containerMainAxisExtent - allocatedMainAxisExtent - totalSpacing,
    );

    double leadingSpace;
    double betweenSpace;
    switch (_mainAxisAlignment) {
      case MainAxisAlignment.start:
        leadingSpace = 0.0;
        betweenSpace = 0.0;
      case MainAxisAlignment.end:
        leadingSpace = actualRemainingSpace;
        betweenSpace = 0.0;
      case MainAxisAlignment.center:
        leadingSpace = actualRemainingSpace / 2.0;
        betweenSpace = 0.0;
      case MainAxisAlignment.spaceBetween:
        leadingSpace = 0.0;
        betweenSpace = childCount > 1
            ? actualRemainingSpace / (childCount - 1)
            : 0.0;
      case MainAxisAlignment.spaceAround:
        betweenSpace = childCount > 0 ? actualRemainingSpace / childCount : 0.0;
        leadingSpace = betweenSpace / 2.0;
      case MainAxisAlignment.spaceEvenly:
        betweenSpace = actualRemainingSpace / (childCount + 1);
        leadingSpace = betweenSpace;
    }

    final flipMainAxis = isHorizontal
        ? _textDirection == TextDirection.rtl
        : _verticalDirection == VerticalDirection.up;

    var accumulatedOffset = leadingSpace;

    for (var i = 0; i < childCount; i++) {
      final child = children[i];
      final childSize = child.size;
      final childMain = isHorizontal ? childSize.width : childSize.height;
      final childCross = isHorizontal ? childSize.height : childSize.width;

      final double childMainPosition;
      if (flipMainAxis) {
        childMainPosition =
            containerMainAxisExtent - accumulatedOffset - childMain;
      } else {
        childMainPosition = accumulatedOffset;
      }
      accumulatedOffset += childMain + betweenSpace + _spacing;

      final double childCrossPosition;
      switch (_crossAxisAlignment) {
        case CrossAxisAlignment.start:
          if (isHorizontal) {
            childCrossPosition = _verticalDirection == VerticalDirection.down
                ? 0.0
                : containerCrossAxisExtent - childCross;
          } else {
            childCrossPosition = _textDirection == TextDirection.ltr
                ? 0.0
                : containerCrossAxisExtent - childCross;
          }
        case CrossAxisAlignment.end:
          if (isHorizontal) {
            childCrossPosition = _verticalDirection == VerticalDirection.down
                ? containerCrossAxisExtent - childCross
                : 0.0;
          } else {
            childCrossPosition = _textDirection == TextDirection.ltr
                ? containerCrossAxisExtent - childCross
                : 0.0;
          }
        case CrossAxisAlignment.center:
          childCrossPosition = (containerCrossAxisExtent - childCross) / 2.0;
        case CrossAxisAlignment.stretch:
          childCrossPosition = 0.0;
        case CrossAxisAlignment.baseline:
          throw UnsupportedError(
            'CrossAxisAlignment.baseline is unsupported in Phase 7.',
          );
      }

      final offset = isHorizontal
          ? Offset(childMainPosition, childCrossPosition)
          : Offset(childCrossPosition, childMainPosition);

      final data = child.parentData;
      if (data is BoxParentData) {
        data.offset = offset;
      }
    }
  }

  void _debugReportOverflow() {
    assert(() {
      final diagnostic = _overflowDiagnostic;
      if (diagnostic == null) {
        _debugLastReportedMessage = null;
        return true;
      }

      final message = diagnostic.message;
      if (_debugLastReportedMessage != message) {
        // `dart:developer.log` is not guaranteed to surface in the terminal
        // stream used by the Flutter Zero/Natively runner. `print` writes to
        // the isolate's stdout stream and is therefore the reliable debug
        // console path. The surrounding assert keeps this debug-only.
        print('[Natively.Layout] $message');
        _debugLastReportedMessage = message;
      }
      return true;
    }());
  }

  @override
  String toString() =>
      'FlexLayoutNode(direction: $_direction, size: ${hasSize ? size : null})';
}
