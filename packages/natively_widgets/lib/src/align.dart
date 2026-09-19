// Align widget implementation for Natively.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'directionality.dart';
import 'layout_element.dart';

/// A widget that aligns its child within itself and optionally sizes itself
/// based on the child's size.
class Align extends SingleChildLayoutWidget {
  /// Creates an alignment widget.
  const Align({
    super.key,
    this.alignment = Alignment.center,
    this.widthFactor,
    this.heightFactor,
    super.child,
  }) : assert(
         widthFactor == null || widthFactor >= 0.0,
         'widthFactor must be non-negative: $widthFactor',
       ),
       assert(
         heightFactor == null || heightFactor >= 0.0,
         'heightFactor must be non-negative: $heightFactor',
       );

  /// How to align the child.
  final AlignmentGeometry alignment;

  /// If non-null, sets width to child width multiplied by this factor.
  final double? widthFactor;

  /// If non-null, sets height to child height multiplied by this factor.
  final double? heightFactor;

  @override
  AlignLayoutNode createLayoutNode() => AlignLayoutNode(
    alignment: Alignment.center,
    widthFactor: widthFactor,
    heightFactor: heightFactor,
  );

  @override
  void updateLayoutNode(
    BuildContext context,
    covariant AlignLayoutNode layoutNode,
  ) {
    layoutNode
      ..alignment = alignment.resolve(Directionality.maybeOf(context))
      ..widthFactor = widthFactor
      ..heightFactor = heightFactor;
  }

  @override
  String toStringShort() {
    final type = '$runtimeType';
    final keyStr = key == null ? '' : '-$key';
    return '$type$keyStr(alignment: $alignment, widthFactor: $widthFactor, heightFactor: $heightFactor)';
  }
}
