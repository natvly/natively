import 'box_constraints.dart';
import 'single_child_layout_node.dart';

/// A layout node that enforces additional [additionalConstraints] on its child.
class ConstrainedBoxLayoutNode extends SingleChildLayoutNode {
  /// Creates a [ConstrainedBoxLayoutNode] with the given [additionalConstraints].
  ConstrainedBoxLayoutNode({required BoxConstraints additionalConstraints})
    // ignore: prefer_initializing_formals
    : _additionalConstraints = additionalConstraints;

  BoxConstraints _additionalConstraints;

  /// The additional constraints to enforce on the child.
  BoxConstraints get additionalConstraints => _additionalConstraints;
  set additionalConstraints(BoxConstraints value) {
    if (_additionalConstraints == value) return;
    _additionalConstraints = value;
    markNeedsLayout();
  }

  @override
  double? get alphabeticBaseline => childAlphabeticBaseline;

  @override
  void performLayout() {
    final childConstraints = _additionalConstraints.enforce(constraints!);
    if (child != null) {
      child!.layout(childConstraints, parentUsesSize: true);
      size = child!.size;
    } else {
      size = childConstraints.smallest;
    }
  }

  @override
  String toString() =>
      'ConstrainedBoxLayoutNode(additional: $_additionalConstraints, size: ${hasSize ? size : null})';
}
