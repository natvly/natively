import 'package:natively_geometry/natively_geometry.dart';

import 'box_constraints.dart';
import 'parent_data.dart';
import 'single_child_layout_node.dart';

/// Offers scaled bounds to the child and aligns it inside the parent bounds.
class FractionallySizedBoxLayoutNode extends SingleChildLayoutNode {
  FractionallySizedBoxLayoutNode({
    this._alignment = Alignment.center,
    double? widthFactor,
    double? heightFactor,
  }) : _widthFactor = _validateFactor(widthFactor, 'widthFactor'),
       _heightFactor = _validateFactor(heightFactor, 'heightFactor');

  Alignment _alignment;
  double? _widthFactor;
  double? _heightFactor;

  void configure({
    required Alignment alignment,
    required double? widthFactor,
    required double? heightFactor,
  }) {
    if (alignment == _alignment &&
        widthFactor == _widthFactor &&
        heightFactor == _heightFactor) {
      return;
    }
    final width = _validateFactor(widthFactor, 'widthFactor');
    final height = _validateFactor(heightFactor, 'heightFactor');
    _alignment = alignment;
    _widthFactor = width;
    _heightFactor = height;
    markNeedsLayout();
  }

  @override
  double? get alphabeticBaseline => childAlphabeticBaseline;

  @override
  void performLayout() {
    final bounds = constraints!;
    final width = _scaledMaximum(bounds.maxWidth, _widthFactor, 'width');
    final height = _scaledMaximum(bounds.maxHeight, _heightFactor, 'height');
    final childBounds = BoxConstraints(
      minWidth: width ?? bounds.minWidth,
      maxWidth: width ?? bounds.maxWidth,
      minHeight: height ?? bounds.minHeight,
      maxHeight: height ?? bounds.maxHeight,
    );

    final content = child;
    content?.layout(childBounds, parentUsesSize: true);
    size = bounds.constrain(content?.size ?? childBounds.smallest);
    if (content == null) return;

    (content.parentData! as BoxParentData).offset = _alignment.alongOffset(
      (size - content.size) as Offset,
    );
  }

  static double? _validateFactor(double? value, String parameter) {
    if (value != null && (!value.isFinite || value < 0)) {
      throw ArgumentError.value(
        value,
        parameter,
        'Must be finite and nonnegative.',
      );
    }
    return value;
  }

  static double? _scaledMaximum(double maximum, double? factor, String axis) {
    if (factor == null) return null;
    final scaled = maximum * factor;
    if (!scaled.isFinite) {
      throw StateError(
        'FractionallySizedBox requires a finite scaled $axis for factor $factor.',
      );
    }
    return scaled;
  }
}
