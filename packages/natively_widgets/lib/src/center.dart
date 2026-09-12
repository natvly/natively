// Center widget implementation for Natively.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'align.dart';

/// A widget that centers its child within itself.
///
/// Extends [Align] with [Alignment.center].
class Center extends Align {
  /// Creates a centered alignment widget.
  const Center({super.key, super.widthFactor, super.heightFactor, super.child})
    : super(alignment: Alignment.center);

  @override
  CenterLayoutNode createLayoutNode() =>
      CenterLayoutNode(widthFactor: widthFactor, heightFactor: heightFactor);

  @override
  void updateLayoutNode(
    BuildContext context,
    covariant CenterLayoutNode layoutNode,
  ) {
    layoutNode.widthFactor = widthFactor;
    layoutNode.heightFactor = heightFactor;
  }
}
