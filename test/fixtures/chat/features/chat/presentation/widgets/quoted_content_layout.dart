import 'dart:math' as math;

import 'package:natively/natively.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_widgets/natively_widgets.dart';

/// A quote and its paragraph share their natural width before positioning.
/// Native leaves still own all text measurement. This parent only allocates
/// the widest child to both sections, so short replies keep an outer-edge time.
class QuotedContentLayout extends MultiChildLayoutWidget {
  const QuotedContentLayout({super.key, required super.children});

  @override
  LayoutNode createLayoutNode() => _QuotedContentLayoutNode();

  @override
  void updateLayoutNode(BuildContext context, LayoutNode layoutNode) {}
}

class _QuotedContentLayoutNode extends MultiChildLayoutNode {
  @override
  void setupParentData(LayoutNode child) {
    if (child.parentData is! BoxParentData) {
      child.parentData = BoxParentData();
    }
  }

  @override
  void performLayout() {
    final incoming = constraints!;
    if (!incoming.hasBoundedWidth || children.length != 2) {
      throw StateError(
        'Quoted content requires a bounded quote and paragraph.',
      );
    }

    final loose = BoxConstraints(maxWidth: incoming.maxWidth);
    var width = incoming.minWidth;
    for (final child in children) {
      child.layout(loose, parentUsesSize: true);
      width = math.max(width, child.size.width);
    }

    var top = 0.0;
    for (final child in children) {
      child.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
      (child.parentData as BoxParentData).offset = Offset(0, top);
      top += child.size.height;
    }
    size = incoming.constrain(Size(width, top));
  }
}
