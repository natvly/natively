import 'dart:math' as math;

import 'package:natively_geometry/natively_geometry.dart';

import 'box_constraints.dart';
import 'parent_data.dart';
import 'single_child_layout_node.dart';

/// Fits a ratio to the incoming bounds and gives the child the resulting size.
class AspectRatioLayoutNode extends SingleChildLayoutNode {
  AspectRatioLayoutNode({required double aspectRatio})
    : _aspectRatio = _validateRatio(aspectRatio);

  double _aspectRatio;

  double get aspectRatio => _aspectRatio;

  set aspectRatio(double value) {
    if (value == _aspectRatio) return;
    _aspectRatio = _validateRatio(value);
    markNeedsLayout();
  }

  @override
  double? get alphabeticBaseline => childAlphabeticBaseline;

  @override
  void performLayout() {
    final bounds = constraints!;
    if (!bounds.hasBoundedWidth && !bounds.hasBoundedHeight) {
      throw StateError('AspectRatio requires a bounded width or height.');
    }

    // Intersect the two upper bounds in ratio space. Clamping that point
    // also handles the case where an opposing minimum makes the ratio
    // impossible, since the parent still owns the outer bounds.
    final width = math.min(bounds.maxWidth, bounds.maxHeight * _aspectRatio);
    size = bounds.isTight
        ? bounds.smallest
        : bounds.constrain(Size(width, width / _aspectRatio));
    if (!size.width.isFinite || !size.height.isFinite) {
      throw StateError('AspectRatio could not resolve a finite size.');
    }

    final content = child;
    if (content == null) return;
    content.layout(BoxConstraints.tight(size), parentUsesSize: true);
    (content.parentData! as BoxParentData).offset = Offset.zero;
  }

  static double _validateRatio(double value) {
    if (!value.isFinite || value <= 0) {
      throw ArgumentError.value(
        value,
        'aspectRatio',
        'Must be finite and positive.',
      );
    }
    return value;
  }
}
