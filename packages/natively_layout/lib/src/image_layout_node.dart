import 'package:natively_geometry/natively_geometry.dart';

import 'box_constraints.dart';
import 'layout_node.dart';

/// Sizes an image from supplied oriented pixels, without native measurement.
///
/// Requested dimensions constrain only this leaf. Builders replacing the leaf
/// participate in ordinary layout instead. See ADR-0048 and the pinned fixtures.
class ImageLayoutNode extends LayoutNode {
  ImageLayoutNode({this.onLayout});

  final void Function()? onLayout;

  Size? _pixelSize;
  double _scale = 1;
  double? _width;
  double? _height;

  @override
  LayoutNode? copyIsolatedLeaf() => runtimeType != ImageLayoutNode
      ? null
      : (ImageLayoutNode()..configure(
          pixelSize: _pixelSize,
          scale: _scale,
          width: _width,
          height: _height,
        ));

  void configure({
    required Size? pixelSize,
    required double scale,
    double? width,
    double? height,
  }) {
    if (!scale.isFinite ||
        scale <= 0 ||
        [
          width,
          height,
        ].any((value) => value != null && (!value.isFinite || value < 0)) ||
        (pixelSize != null &&
            (!pixelSize.width.isFinite ||
                !pixelSize.height.isFinite ||
                pixelSize.width <= 0 ||
                pixelSize.height <= 0))) {
      throw ArgumentError('Invalid image dimensions or scale.');
    }
    if (_pixelSize == pixelSize &&
        _scale == scale &&
        _width == width &&
        _height == height) {
      return;
    }
    _pixelSize = pixelSize;
    _scale = scale;
    _width = width;
    _height = height;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final parentBounds = constraints!;
    if (!parentBounds.isNormalized) {
      throw ArgumentError('Invalid image constraints: $parentBounds');
    }
    final bounds = BoxConstraints.tightFor(
      width: _width,
      height: _height,
    ).enforce(parentBounds);
    final pixels = _pixelSize;
    if (pixels == null) {
      size = bounds.smallest;
      onLayout?.call();
      return;
    }
    if (bounds.isTight) {
      size = bounds.smallest;
      onLayout?.call();
      return;
    }

    final aspect = pixels.width / pixels.height;
    var width = pixels.width / _scale;
    var height = pixels.height / _scale;
    if (width > bounds.maxWidth) {
      width = bounds.maxWidth;
      height = width / aspect;
    }
    if (height > bounds.maxHeight) {
      height = bounds.maxHeight;
      width = height * aspect;
    }
    if (width < bounds.minWidth) {
      width = bounds.minWidth;
      height = width / aspect;
    }
    if (height < bounds.minHeight) {
      height = bounds.minHeight;
      width = height * aspect;
    }
    size = bounds.constrain(Size(width, height));
    onLayout?.call();
  }

  @override
  void visitChildren(void Function(LayoutNode child) visitor) {}
}
