// Padding widget implementation for Natively.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'layout_element.dart';

/// A widget that insets its child by the given padding.
class Padding extends SingleChildLayoutWidget {
  /// Creates a widget that insets its child.
  const Padding({super.key, required this.padding, super.child});

  /// The amount of space by which to inset the child.
  final EdgeInsets padding;

  @override
  PaddingLayoutNode createLayoutNode() => PaddingLayoutNode(padding: padding);

  @override
  void updateLayoutNode(
    BuildContext context,
    covariant PaddingLayoutNode layoutNode,
  ) {
    layoutNode.padding = padding;
  }

  @override
  String toStringShort() {
    final type = '$runtimeType';
    final keyStr = key == null ? '' : '-$key';
    return '$type$keyStr(padding: $padding)';
  }
}
