// SingleChildScrollLayoutNode for Natively structural layout.
//
// Conforms to docs/LAYOUT.md, docs/NODE_MODEL.md, and ADR-0017.

import 'package:natively_geometry/natively_geometry.dart';

import 'box_constraints.dart';
import 'flex_enums.dart';
import 'parent_data.dart';
import 'single_child_layout_node.dart';

/// A [SingleChildLayoutNode] that provides unbounded main-axis constraints to its
/// child while constraining the cross-axis, sizing itself to the incoming
/// viewport constraints.
class SingleChildScrollLayoutNode extends SingleChildLayoutNode {
  /// Creates a scroll layout node.
  SingleChildScrollLayoutNode({
    this._scrollDirection = Axis.vertical,
    this._padding = EdgeInsets.zero,
    this.onLayout,
  });

  Axis _scrollDirection;

  /// The axis along which scrolling proceeds.
  Axis get scrollDirection => _scrollDirection;

  set scrollDirection(Axis value) {
    if (_scrollDirection == value) return;
    _scrollDirection = value;
    markNeedsLayout();
  }

  EdgeInsets _padding;

  /// The amount of space by which to inset the child.
  EdgeInsets get padding => _padding;

  set padding(EdgeInsets value) {
    if (_padding == value) return;
    _padding = value;
    markNeedsLayout();
  }

  /// Optional callback invoked when layout completes.
  void Function()? onLayout;

  Size _contentSize = Size.zero;

  /// The size of the scrollable content computed during the most recent layout pass.
  Size get contentSize => _contentSize;

  @override
  void performLayout() {
    final c = constraints!;
    final child = this.child;

    if (child != null) {
      final BoxConstraints childConstraints;
      switch (_scrollDirection) {
        case Axis.vertical:
          final minW = (c.minWidth - _padding.horizontal).clamp(
            0.0,
            double.infinity,
          );
          final maxW = (c.maxWidth - _padding.horizontal).clamp(
            0.0,
            double.infinity,
          );
          childConstraints = BoxConstraints(
            minWidth: minW,
            maxWidth: maxW,
            minHeight: 0.0,
            maxHeight: double.infinity,
          );
        case Axis.horizontal:
          final minH = (c.minHeight - _padding.vertical).clamp(
            0.0,
            double.infinity,
          );
          final maxH = (c.maxHeight - _padding.vertical).clamp(
            0.0,
            double.infinity,
          );
          childConstraints = BoxConstraints(
            minWidth: 0.0,
            maxWidth: double.infinity,
            minHeight: minH,
            maxHeight: maxH,
          );
      }

      child.layout(childConstraints, parentUsesSize: true);
      _contentSize = Size(
        child.size.width + _padding.horizontal,
        child.size.height + _padding.vertical,
      );

      final childParentData = child.parentData as BoxParentData;
      childParentData.offset = Offset(_padding.left, _padding.top);

      size = c.constrain(_contentSize);
    } else {
      _contentSize = Size(_padding.horizontal, _padding.vertical);
      size = c.constrain(_contentSize);
    }

    onLayout?.call();
  }
}
