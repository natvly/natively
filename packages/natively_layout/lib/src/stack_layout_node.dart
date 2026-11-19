// ignore_for_file: prefer_initializing_formals

// StackLayoutNode implementation for Natively layout.
//
// Conforms to docs/LAYOUT.md, docs/NODE_MODEL.md, and Flutter 3.47.2 compatibility baseline.

import 'dart:math' as math;

import 'package:natively_geometry/natively_geometry.dart';

import 'box_constraints.dart';
import 'layout_node.dart';
import 'multi_child_layout_node.dart';
import 'parent_data.dart';
import 'stack_enums.dart';

/// A [LayoutNode] that positions its children relative to the edges of its box.
///
/// Implements the two-pass Stack layout algorithm in pure Dart:
/// 1. Sizing and laying out non-positioned children according to [fit].
/// 2. Deriving constraints for and positioning positioned children according to
///    their [StackParentData] properties and [alignment].
class StackLayoutNode extends MultiChildLayoutNode {
  /// Creates a [StackLayoutNode].
  StackLayoutNode({
    Alignment alignment = Alignment.topLeft,
    StackFit fit = StackFit.loose,
  }) : _alignment = alignment,
       _fit = fit;

  Alignment _alignment;

  /// How to align the non-positioned and partially-positioned children in the stack.
  Alignment get alignment => _alignment;
  set alignment(Alignment value) {
    if (_alignment == value) return;
    _alignment = value;
    markNeedsLayout();
  }

  StackFit _fit;
  bool _hasVisualOverflow = false;

  /// Whether a direct positioned child extends outside the Stack's box.
  bool get hasVisualOverflow => _hasVisualOverflow;

  /// How to size the non-positioned children in the stack.
  StackFit get fit => _fit;
  set fit(StackFit value) {
    if (_fit == value) return;
    _fit = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(covariant LayoutNode child) {
    if (child.parentData is! StackParentData) {
      child.parentData = StackParentData();
    }
  }

  @override
  void performLayout() {
    final constraints = this.constraints!;
    assert(
      constraints.isNormalized,
      'Invalid BoxConstraints passed to StackLayoutNode: $constraints',
    );

    final children = this.children;
    var hasNonPositionedChildren = false;
    _hasVisualOverflow = false;

    if (children.isEmpty) {
      final biggest = constraints.biggest;
      size = biggest.isFinite ? biggest : constraints.smallest;
      return;
    }

    final BoxConstraints nonPositionedConstraints;
    switch (_fit) {
      case StackFit.loose:
        nonPositionedConstraints = constraints.loosen();
      case StackFit.expand:
        if (!constraints.hasBoundedWidth || !constraints.hasBoundedHeight) {
          throw StateError(
            'StackFit.expand cannot be used with unbounded constraints: $constraints',
          );
        }
        nonPositionedConstraints = BoxConstraints.tight(constraints.biggest);
      case StackFit.passthrough:
        nonPositionedConstraints = constraints;
    }

    var width = constraints.minWidth;
    var height = constraints.minHeight;

    // Pass 1: Lay out non-positioned children to determine stack dimensions.
    for (var i = 0; i < children.length; i++) {
      final child = children[i];
      final parentData = child.parentData as StackParentData;

      if (!parentData.isPositioned) {
        hasNonPositionedChildren = true;
        child.layout(nonPositionedConstraints, parentUsesSize: true);
        final childSize = child.size;
        width = math.max(width, childSize.width);
        height = math.max(height, childSize.height);
      }
    }

    // Determine stack size.
    if (hasNonPositionedChildren) {
      size = constraints.constrain(Size(width, height));
    } else {
      if (!constraints.hasBoundedWidth || !constraints.hasBoundedHeight) {
        throw StateError(
          'A Stack with only positioned children cannot determine its size under unbounded constraints: $constraints. '
          'Provide bounded incoming constraints or add non-positioned children.',
        );
      }
      size = constraints.biggest;
    }

    // Pass 2: Lay out positioned children and position all children.
    for (var i = 0; i < children.length; i++) {
      final child = children[i];
      final parentData = child.parentData as StackParentData;

      if (!parentData.isPositioned) {
        final diff = size - child.size;
        parentData.offset = _alignment.alongOffset(diff as Offset);
      } else {
        if (parentData.left != null &&
            parentData.right != null &&
            parentData.width != null) {
          throw ArgumentError(
            'Cannot provide both a width and a left and right position for child $child in $this.',
          );
        }
        if (parentData.top != null &&
            parentData.bottom != null &&
            parentData.height != null) {
          throw ArgumentError(
            'Cannot provide both a height and a top and bottom position for child $child in $this.',
          );
        }

        final childConstraints = parentData.positionedChildConstraints(size);

        child.layout(childConstraints, parentUsesSize: true);

        // Compute horizontal offset.
        final double x;
        if (parentData.left != null) {
          x = parentData.left!;
        } else if (parentData.right != null) {
          x = size.width - parentData.right! - child.size.width;
        } else {
          final diffX = size.width - child.size.width;
          x = _alignment.alongOffset(Offset(diffX, 0.0)).dx;
        }

        // Compute vertical offset.
        final double y;
        if (parentData.top != null) {
          y = parentData.top!;
        } else if (parentData.bottom != null) {
          y = size.height - parentData.bottom! - child.size.height;
        } else {
          final diffY = size.height - child.size.height;
          y = _alignment.alongOffset(Offset(0.0, diffY)).dy;
        }

        parentData.offset = Offset(x, y);
        _hasVisualOverflow =
            _hasVisualOverflow ||
            x < 0 ||
            y < 0 ||
            x + child.size.width > size.width ||
            y + child.size.height > size.height;
      }
    }
  }
}
