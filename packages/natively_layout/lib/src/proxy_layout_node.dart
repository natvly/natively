import 'single_child_layout_node.dart';

/// A [SingleChildLayoutNode] that passes incoming constraints directly
/// to its child and adopts the child's size, or sizes to `constraints.smallest`
/// if [child] is null.
class ProxyLayoutNode extends SingleChildLayoutNode {
  @override
  double? get alphabeticBaseline => childAlphabeticBaseline;

  @override
  void performLayout() {
    if (child != null) {
      child!.layout(constraints!, parentUsesSize: true);
      size = child!.size;
    } else {
      size = constraints!.smallest;
    }
  }

  @override
  String toString() => 'ProxyLayoutNode(size: ${hasSize ? size : null})';
}
