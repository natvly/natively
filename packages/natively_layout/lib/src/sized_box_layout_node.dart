// SizedBoxLayoutNode implementation for Natively layout.
//
// Conforms to docs/LAYOUT.md.

import 'box_constraints.dart';
import 'single_child_layout_node.dart';

/// A layout node that imposes additional explicit width and height constraints on its child.
class SizedBoxLayoutNode extends SingleChildLayoutNode {
  /// Creates a [SizedBoxLayoutNode] with the given optional [width] and [height].
  // ignore: prefer_initializing_formals
  SizedBoxLayoutNode({double? width, double? height})
    : assert(
        width == null || width >= 0.0,
        'width must be non-negative: $width',
      ),
      assert(
        height == null || height >= 0.0,
        'height must be non-negative: $height',
      ),
      _width = width,
      _height = height;

  double? _width;
  double? _height;

  /// The requested width, or `null` if unconstrained.
  double? get width => _width;
  set width(double? value) {
    assert(value == null || value >= 0.0, 'width must be non-negative: $value');
    if (_width == value) return;
    _width = value;
    markNeedsLayout();
  }

  /// The requested height, or `null` if unconstrained.
  double? get height => _height;
  set height(double? value) {
    assert(
      value == null || value >= 0.0,
      'height must be non-negative: $value',
    );
    if (_height == value) return;
    _height = value;
    markNeedsLayout();
  }

  /// The additional constraints produced by the explicit [width] and [height].
  BoxConstraints get additionalConstraints =>
      BoxConstraints.tightFor(width: _width, height: _height);

  @override
  void performLayout() {
    final childConstraints = additionalConstraints.enforce(constraints!);
    if (child != null) {
      child!.layout(childConstraints, parentUsesSize: true);
      size = child!.size;
    } else {
      size = childConstraints.smallest;
    }
  }

  @override
  String toString() =>
      'SizedBoxLayoutNode(width: $_width, height: $_height, size: ${hasSize ? size : null})';
}
