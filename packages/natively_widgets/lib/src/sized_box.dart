// SizedBox widget implementation for Natively.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'layout_element.dart';

/// A box with a specified size.
///
/// If given a child, this widget forces it to have a specific width and/or height.
/// If either dimension is null, this widget tries to size itself to match the
/// child's size in that dimension. If child is null, it sizes itself to the
/// requested dimension.
class SizedBox extends SingleChildLayoutWidget {
  /// Creates a fixed size box.
  const SizedBox({super.key, this.width, this.height, super.child});

  /// Creates a box that will become as small as its parent allows.
  const SizedBox.shrink({super.key, super.child}) : width = 0.0, height = 0.0;

  /// Creates a box that will become as large as its parent allows.
  const SizedBox.expand({super.key, super.child})
    : width = double.infinity,
      height = double.infinity;

  /// Creates a box with the specified [size].
  SizedBox.fromSize({super.key, super.child, Size? size})
    : width = size?.width,
      height = size?.height;

  /// Creates a box with equal width and height.
  const SizedBox.square({super.key, super.child, double? dimension})
    : width = dimension,
      height = dimension;

  /// If non-null, requires the child's width to be this value.
  final double? width;

  /// If non-null, requires the child's height to be this value.
  final double? height;

  @override
  SizedBoxLayoutNode createLayoutNode() =>
      SizedBoxLayoutNode(width: width, height: height);

  @override
  void updateLayoutNode(
    BuildContext context,
    covariant SizedBoxLayoutNode layoutNode,
  ) {
    layoutNode.width = width;
    layoutNode.height = height;
  }

  @override
  String toStringShort() {
    final type = '$runtimeType';
    final keyStr = key == null ? '' : '-$key';
    return '$type$keyStr(width: $width, height: $height)';
  }
}
