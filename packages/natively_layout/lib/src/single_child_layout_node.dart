// SingleChildLayoutNode abstraction for Natively layout.
//
// Conforms to docs/NODE_MODEL.md and docs/LAYOUT.md.

import 'layout_node.dart';
import 'parent_data.dart';

/// A [LayoutNode] that manages at most one child.
abstract class SingleChildLayoutNode extends LayoutNode {
  LayoutNode? _child;

  /// The single child of this layout node, or `null`.
  LayoutNode? get child => _child;

  /// Updates the single child of this layout node.
  set child(LayoutNode? value) {
    if (_child == value) return;
    if (_child != null) {
      dropChild(_child!);
    }
    _child = value;
    if (_child != null) {
      adoptChild(_child!);
    }
  }

  /// Baseline translated through a transparent single-child allocation.
  double? get childAlphabeticBaseline {
    final baseline = child?.alphabeticBaseline;
    if (baseline == null) return null;
    final data = child!.parentData;
    return baseline + (data is BoxParentData ? data.offset.dy : 0);
  }

  @override
  void visitChildren(void Function(LayoutNode child) visitor) {
    if (_child != null) {
      visitor(_child!);
    }
  }
}
