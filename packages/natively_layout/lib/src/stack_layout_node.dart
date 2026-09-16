// ignore_for_file: prefer_initializing_formals

// StackLayoutNode implementation for Natively layout.
//
// Conforms to docs/LAYOUT.md, docs/NODE_MODEL.md, and Flutter 3.47.2 compatibility baseline.

import 'dart:math' as math;

import 'package:natively_geometry/natively_geometry.dart';

import 'box_constraints.dart';
import 'flex_enums.dart';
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
    TextDirection? textDirection,
    StackFit fit = StackFit.loose,
  }) : _alignment = alignment,
       _textDirection = textDirection,
       _fit = fit;

  Alignment _alignment;

  /// How to align the non-positioned and partially-positioned children in the stack.
  Alignment get alignment => _alignment;
  set alignment(Alignment value) {
    if (_alignment == value) return;
    _alignment = value;
    markNeedsLayout();
  }

  TextDirection? _textDirection;

  /// The text direction with which to resolve direction-sensitive alignments.
  TextDirection? get textDirection => _textDirection;
  set textDirection(TextDirection? value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsLayout();
  }

  StackFit _fit;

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

    if (children.isEmpty) {
      if (!constraints.hasBoundedWidth || !constraints.hasBoundedHeight) {
        throw StateError(
          'An empty Stack cannot determine its size under unbounded constraints: $constraints. '
          'Provide bounded constraints or non-positioned children.',
        );
      }
      size = constraints.biggest;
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

        // Derive horizontal constraints.
        final double minChildWidth;
        final double maxChildWidth;
        if (parentData.left != null && parentData.right != null) {
          final w = math.max(
            0.0,
            size.width - parentData.right! - parentData.left!,
          );
          minChildWidth = w;
          maxChildWidth = w;
        } else if (parentData.width != null) {
          minChildWidth = parentData.width!;
          maxChildWidth = parentData.width!;
        } else {
          minChildWidth = 0.0;
          if (parentData.left != null) {
            maxChildWidth = math.max(0.0, size.width - parentData.left!);
          } else if (parentData.right != null) {
            maxChildWidth = math.max(0.0, size.width - parentData.right!);
          } else {
            maxChildWidth = size.width;
          }
        }

        // Derive vertical constraints.
        final double minChildHeight;
        final double maxChildHeight;
        if (parentData.top != null && parentData.bottom != null) {
          final h = math.max(
            0.0,
            size.height - parentData.bottom! - parentData.top!,
          );
          minChildHeight = h;
          maxChildHeight = h;
        } else if (parentData.height != null) {
          minChildHeight = parentData.height!;
          maxChildHeight = parentData.height!;
        } else {
          minChildHeight = 0.0;
          if (parentData.top != null) {
            maxChildHeight = math.max(0.0, size.height - parentData.top!);
          } else if (parentData.bottom != null) {
            maxChildHeight = math.max(0.0, size.height - parentData.bottom!);
          } else {
            maxChildHeight = size.height;
          }
        }

        final childConstraints = BoxConstraints(
          minWidth: minChildWidth,
          maxWidth: maxChildWidth,
          minHeight: minChildHeight,
          maxHeight: maxChildHeight,
        );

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
      }
    }
  }
}
