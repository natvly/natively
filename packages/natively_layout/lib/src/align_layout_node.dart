// AlignLayoutNode and CenterLayoutNode implementations for Natively layout.
//
// Conforms to docs/LAYOUT.md.

import 'package:natively_geometry/natively_geometry.dart';

import 'parent_data.dart';
import 'single_child_layout_node.dart';

/// A layout node that positions its child within itself according to an [alignment].
///
/// It also optionally sizes itself based on the child's size multiplied by
/// [widthFactor] and [heightFactor].
class AlignLayoutNode extends SingleChildLayoutNode {
  /// Creates an [AlignLayoutNode].
  AlignLayoutNode({
    Alignment alignment = Alignment.center,
    double? widthFactor,
    double? heightFactor,
  }) : assert(
         widthFactor == null || widthFactor >= 0.0,
         'widthFactor must be non-negative: $widthFactor',
       ),
       assert(
         heightFactor == null || heightFactor >= 0.0,
         'heightFactor must be non-negative: $heightFactor',
       ),
       // ignore: prefer_initializing_formals
       _alignment = alignment,
       _widthFactor = widthFactor,
       _heightFactor = heightFactor;

  Alignment _alignment;
  double? _widthFactor;
  double? _heightFactor;

  /// How to align the child.
  Alignment get alignment => _alignment;
  set alignment(Alignment value) {
    if (_alignment == value) return;
    _alignment = value;
    markNeedsLayout();
  }

  /// If non-null, sets width to child width multiplied by this factor.
  double? get widthFactor => _widthFactor;
  set widthFactor(double? value) {
    assert(
      value == null || value >= 0.0,
      'widthFactor must be non-negative: $value',
    );
    if (_widthFactor == value) return;
    _widthFactor = value;
    markNeedsLayout();
  }

  /// If non-null, sets height to child height multiplied by this factor.
  double? get heightFactor => _heightFactor;
  set heightFactor(double? value) {
    assert(
      value == null || value >= 0.0,
      'heightFactor must be non-negative: $value',
    );
    if (_heightFactor == value) return;
    _heightFactor = value;
    markNeedsLayout();
  }

  @override
  double? get alphabeticBaseline => childAlphabeticBaseline;

  @override
  void performLayout() {
    final shrinkWrapWidth =
        _widthFactor != null || constraints!.maxWidth == double.infinity;
    final shrinkWrapHeight =
        _heightFactor != null || constraints!.maxHeight == double.infinity;

    if (child != null) {
      child!.layout(constraints!.loosen(), parentUsesSize: true);

      size = constraints!.constrain(
        Size(
          shrinkWrapWidth
              ? child!.size.width * (_widthFactor ?? 1.0)
              : double.infinity,
          shrinkWrapHeight
              ? child!.size.height * (_heightFactor ?? 1.0)
              : double.infinity,
        ),
      );

      final childParentData = child!.parentData! as BoxParentData;
      final diff = (size - child!.size) as Offset;
      childParentData.offset = _alignment.alongOffset(diff);
    } else {
      size = constraints!.constrain(
        Size(
          shrinkWrapWidth ? 0.0 : double.infinity,
          shrinkWrapHeight ? 0.0 : double.infinity,
        ),
      );
    }
  }

  @override
  String toString() =>
      'AlignLayoutNode(alignment: $_alignment, widthFactor: $_widthFactor, heightFactor: $_heightFactor, size: ${hasSize ? size : null})';
}

/// A layout node that centers its child within itself.
///
/// Reuses [AlignLayoutNode] semantics with [Alignment.center].
class CenterLayoutNode extends AlignLayoutNode {
  /// Creates a [CenterLayoutNode].
  CenterLayoutNode({super.widthFactor, super.heightFactor})
    : super(alignment: Alignment.center);

  @override
  String toString() =>
      'CenterLayoutNode(widthFactor: $widthFactor, heightFactor: $heightFactor, size: ${hasSize ? size : null})';
}
