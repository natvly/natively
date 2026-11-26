import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import '../multi_child_layout_widget.dart';
import '../presentation_root.dart';

export '../presentation_root.dart' show NativePresentationRoot;

/// Navigation's existing root role; publication remains owned by mounted_host.
typedef NavigationPresentationRoot = NativePresentationRoot;

/// A native presentation container occupies bounded application space. Roots receive
/// independent measured sizes in the same layout traversal. A sheet or rotating
/// page must not be clamped to an unrelated application's current viewport.
class DetachedPresentationChildren extends MultiChildLayoutWidget {
  const DetachedPresentationChildren({required super.children});
  @override
  LayoutNode createLayoutNode() => _DetachedPresentationChildrenLayout();
  @override
  void updateLayoutNode(BuildContext context, LayoutNode node) {}
}

class _DetachedPresentationChildrenLayout extends MultiChildLayoutNode {
  @override
  void performLayout() {
    final bounds = constraints!;
    if (!bounds.hasBoundedWidth || !bounds.hasBoundedHeight) {
      throw StateError('Navigator requires bounded application constraints.');
    }
    size = bounds.biggest;
    for (final child in children) {
      child.layout(const BoxConstraints());
      (child.parentData! as BoxParentData).offset = Offset.zero;
    }
  }
}
