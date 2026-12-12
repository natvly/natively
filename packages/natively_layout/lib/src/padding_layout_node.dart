// PaddingLayoutNode implementation for Natively layout.
//
// Conforms to docs/LAYOUT.md.

import 'package:natively_geometry/natively_geometry.dart';

import 'parent_data.dart';
import 'single_child_layout_node.dart';

/// A layout node that insets its child by the given [padding].
class PaddingLayoutNode extends SingleChildLayoutNode {
  /// Creates a [PaddingLayoutNode] with the given [padding].
  PaddingLayoutNode({EdgeInsets padding = EdgeInsets.zero})
    : assert(padding.isNonNegative, 'Padding must be non-negative: $padding'),
      _padding = padding;

  EdgeInsets _padding;

  /// The amount of space by which to inset the child.
  EdgeInsets get padding => _padding;
  set padding(EdgeInsets value) {
    assert(value.isNonNegative, 'Padding must be non-negative: $value');
    if (_padding == value) return;
    _padding = value;
    markNeedsLayout();
  }

  @override
  double? get alphabeticBaseline => childAlphabeticBaseline;

  @override
  void performLayout() {
    assert(_padding.isNonNegative, 'Padding must be non-negative: $_padding');
    if (child == null) {
      size = constraints!.constrain(
        Size(_padding.horizontal, _padding.vertical),
      );
      return;
    }

    final childConstraints = constraints!.deflate(_padding);
    child!.layout(childConstraints, parentUsesSize: true);

    final childParentData = child!.parentData! as BoxParentData;
    childParentData.offset = Offset(_padding.left, _padding.top);

    size = constraints!.constrain(
      Size(
        child!.size.width + _padding.horizontal,
        child!.size.height + _padding.vertical,
      ),
    );
  }

  @override
  String toString() =>
      'PaddingLayoutNode(padding: $_padding, size: ${hasSize ? size : null})';
}
