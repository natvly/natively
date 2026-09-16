// ParentData abstractions for Natively layout.
//
// Conforms to docs/NODE_MODEL.md and docs/LAYOUT.md.

import 'package:natively_geometry/natively_geometry.dart';

import 'flex_enums.dart';

/// Base class for parent data stored on child layout nodes by their parent.
abstract class ParentData {
  /// Called when the child is detached from its parent.
  void detach() {}
}

/// Parent data used by box layout algorithms to position children.
class BoxParentData extends ParentData {
  /// The offset at which the child should be placed relative to its parent.
  Offset offset = Offset.zero;

  @override
  String toString() => 'BoxParentData(offset: $offset)';
}

/// Parent data used by [FlexLayoutNode] to communicate flex factors and fit.
class FlexParentData extends BoxParentData {
  int _flex = 0;

  /// The flex factor for this child. Must be non-negative.
  int get flex => _flex;
  set flex(int value) {
    assert(value >= 0, 'flex factor must be non-negative: $value');
    _flex = value;
  }

  /// How this flexible child should size itself along the main axis.
  FlexFit fit = FlexFit.loose;

  @override
  String toString() =>
      'FlexParentData(offset: $offset, flex: $flex, fit: $fit)';
}

/// Parent data used by [StackLayoutNode] to communicate positioned child constraints.
class StackParentData extends BoxParentData {
  /// The distance that the child's top edge should be placed from the top of the stack.
  double? top;

  /// The distance that the child's right edge should be placed from the right of the stack.
  double? right;

  /// The distance that the child's bottom edge should be placed from the bottom of the stack.
  double? bottom;

  /// The distance that the child's left edge should be placed from the left of the stack.
  double? left;

  /// The child's width.
  double? width;

  /// The child's height.
  double? height;

  /// Whether this child has any non-null positioning parameter.
  bool get isPositioned =>
      top != null ||
      right != null ||
      bottom != null ||
      left != null ||
      width != null ||
      height != null;

  /// Resets all positioning properties to null.
  void reset() {
    top = null;
    right = null;
    bottom = null;
    left = null;
    width = null;
    height = null;
    offset = Offset.zero;
  }

  @override
  String toString() =>
      'StackParentData(offset: $offset, top: $top, right: $right, bottom: $bottom, left: $left, width: $width, height: $height)';
}
