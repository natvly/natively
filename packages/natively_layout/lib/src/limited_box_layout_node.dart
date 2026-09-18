import 'box_constraints.dart';
import 'single_child_layout_node.dart';

/// A layout node that imposes maximum dimensions on its child only when
/// its incoming constraints are unbounded.
class LimitedBoxLayoutNode extends SingleChildLayoutNode {
  /// Creates a [LimitedBoxLayoutNode].
  LimitedBoxLayoutNode({
    double maxWidth = double.infinity,
    double maxHeight = double.infinity,
  }) : assert(maxWidth >= 0.0, 'maxWidth must be non-negative.'),
       assert(maxHeight >= 0.0, 'maxHeight must be non-negative.'),
       _maxWidth = maxWidth,
       _maxHeight = maxHeight;

  double _maxWidth;

  /// The maximum width to apply if incoming constraints have unbounded width.
  double get maxWidth => _maxWidth;
  set maxWidth(double value) {
    assert(value >= 0.0, 'maxWidth must be non-negative.');
    if (_maxWidth == value) return;
    _maxWidth = value;
    markNeedsLayout();
  }

  double _maxHeight;

  /// The maximum height to apply if incoming constraints have unbounded height.
  double get maxHeight => _maxHeight;
  set maxHeight(double value) {
    assert(value >= 0.0, 'maxHeight must be non-negative.');
    if (_maxHeight == value) return;
    _maxHeight = value;
    markNeedsLayout();
  }

  BoxConstraints _limitConstraints(BoxConstraints c) {
    return BoxConstraints(
      minWidth: c.minWidth,
      maxWidth: c.hasBoundedWidth ? c.maxWidth : c.constrainWidth(_maxWidth),
      minHeight: c.minHeight,
      maxHeight: c.hasBoundedHeight
          ? c.maxHeight
          : c.constrainHeight(_maxHeight),
    );
  }

  @override
  void performLayout() {
    final childConstraints = _limitConstraints(constraints!);
    if (child != null) {
      child!.layout(childConstraints, parentUsesSize: true);
      size = child!.size;
    } else {
      size = childConstraints.smallest;
    }
  }

  @override
  String toString() =>
      'LimitedBoxLayoutNode(maxWidth: $_maxWidth, maxHeight: $_maxHeight, size: ${hasSize ? size : null})';
}
