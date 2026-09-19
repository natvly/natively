// Flex, Row, Column, Flexible, and Expanded widgets for Natively widgets.
//
// Conforms to docs/LAYOUT.md, docs/NODE_MODEL.md, and Flutter 3.47.2 compatibility baseline.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'directionality.dart';
import 'layout_element.dart';
import 'multi_child_layout_widget.dart';
import 'parent_data_widget.dart';

/// A widget that displays its children in a one-dimensional array.
///
/// The [Flex] widget allows you to configure children horizontally or vertically
/// using [direction].
class Flex extends MultiChildLayoutWidget {
  /// Creates a [Flex] widget.
  const Flex({
    super.key,
    required this.direction,
    this.mainAxisAlignment = MainAxisAlignment.start,
    this.mainAxisSize = MainAxisSize.max,
    this.crossAxisAlignment = CrossAxisAlignment.center,
    this.textDirection,
    this.verticalDirection = VerticalDirection.down,
    this.spacing = 0.0,
    super.children,
  }) : assert(spacing >= 0.0, 'spacing must be non-negative: $spacing');

  /// The direction to use as the main axis.
  final Axis direction;

  /// How the children should be placed along the main axis.
  final MainAxisAlignment mainAxisAlignment;

  /// How much space should be occupied along the main axis.
  final MainAxisSize mainAxisSize;

  /// How the children should be placed along the cross axis.
  final CrossAxisAlignment crossAxisAlignment;

  /// Determines the order to lay children out horizontally and how to interpret
  /// `start` and `end` in the horizontal direction.
  ///
  /// When null, the value is resolved from the nearest ambient [Directionality].
  /// An explicit value overrides the ambient direction.
  final TextDirection? textDirection;

  /// Determines the order to lay children out vertically and how to interpret
  /// `start` and `end` in the vertical direction.
  final VerticalDirection verticalDirection;

  /// Fixed gap placed between consecutive children along the main axis.
  final double spacing;

  @override
  LayoutNode createLayoutNode() {
    if (crossAxisAlignment == CrossAxisAlignment.baseline) {
      throw UnsupportedError(
        'CrossAxisAlignment.baseline is unsupported in Phase 7 because text '
        'baseline measurement is not available in the layout engine.',
      );
    }
    return FlexLayoutNode(
      direction: direction,
      mainAxisAlignment: mainAxisAlignment,
      mainAxisSize: mainAxisSize,
      crossAxisAlignment: crossAxisAlignment,
      textDirection: textDirection,
      verticalDirection: verticalDirection,
      spacing: spacing,
    );
  }

  @override
  void updateLayoutNode(
    BuildContext context,
    covariant FlexLayoutNode layoutNode,
  ) {
    if (crossAxisAlignment == CrossAxisAlignment.baseline) {
      throw UnsupportedError(
        'CrossAxisAlignment.baseline is unsupported in Phase 7 because text '
        'baseline measurement is not available in the layout engine.',
      );
    }
    layoutNode.direction = direction;
    layoutNode.mainAxisAlignment = mainAxisAlignment;
    layoutNode.mainAxisSize = mainAxisSize;
    layoutNode.crossAxisAlignment = crossAxisAlignment;
    layoutNode.textDirection = textDirection ?? Directionality.maybeOf(context);
    layoutNode.verticalDirection = verticalDirection;
    layoutNode.spacing = spacing;
  }
}

/// A widget that displays its children in a horizontal array.
class Row extends Flex {
  /// Creates a horizontal array of children.
  const Row({
    super.key,
    super.mainAxisAlignment,
    super.mainAxisSize,
    super.crossAxisAlignment,
    super.textDirection,
    super.verticalDirection,
    super.spacing,
    super.children,
  }) : super(direction: Axis.horizontal);
}

/// A widget that displays its children in a vertical array.
class Column extends Flex {
  /// Creates a vertical array of children.
  const Column({
    super.key,
    super.mainAxisAlignment,
    super.mainAxisSize,
    super.crossAxisAlignment,
    super.textDirection,
    super.verticalDirection,
    super.spacing,
    super.children,
  }) : super(direction: Axis.vertical);
}

/// A widget that controls how a child of a [Row], [Column], or [Flex] flexes.
class Flexible extends ParentDataWidget<FlexParentData> {
  /// Creates a widget that controls how a child of a [Row], [Column], or [Flex] flexes.
  const Flexible({
    super.key,
    this.flex = 1,
    this.fit = FlexFit.loose,
    required super.child,
  }) : assert(flex >= 0, 'flex factor must be non-negative: $flex');

  /// The flex factor to use for this child.
  final int flex;

  /// How a flexible child should size itself along the main axis.
  final FlexFit fit;

  @override
  void validateLayoutParent(LayoutElement? parent) {
    if (parent?.layoutNode is! FlexLayoutNode) {
      throw StateError(
        '$runtimeType requires a Flex ancestor with only component widgets '
        'between them; actual nearest layout ancestor: '
        '${parent?.widget.runtimeType ?? 'none'}.',
      );
    }
  }

  @override
  void applyParentData(LayoutNode layoutNode) {
    if (layoutNode.parentData is! FlexParentData) {
      throw StateError('$runtimeType requires Flex-owned FlexParentData.');
    }
    final parentData = layoutNode.parentData! as FlexParentData;
    var needsLayout = false;

    if (parentData.flex != flex) {
      parentData.flex = flex;
      needsLayout = true;
    }
    if (parentData.fit != fit) {
      parentData.fit = fit;
      needsLayout = true;
    }

    if (needsLayout) {
      final targetParent = layoutNode.parent;
      if (targetParent != null) {
        targetParent.markNeedsLayout();
      }
    }
  }
}

/// A widget that expands a child of a [Row], [Column], or [Flex] so that the
/// child fills the available space along the flex container's main axis.
class Expanded extends Flexible {
  /// Creates a widget that expands a child of a [Row], [Column], or [Flex].
  const Expanded({super.key, super.flex = 1, required super.child})
    : super(fit: FlexFit.tight);
}
