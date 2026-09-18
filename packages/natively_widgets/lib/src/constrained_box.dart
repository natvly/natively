import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'layout_element.dart';

/// A widget that imposes additional [constraints] on its child.
class ConstrainedBox extends SingleChildLayoutWidget {
  /// Creates a widget that imposes additional constraints on its child.
  const ConstrainedBox({super.key, required this.constraints, super.child});

  /// The additional constraints to impose on the child.
  final BoxConstraints constraints;

  @override
  LayoutNode createLayoutNode() =>
      ConstrainedBoxLayoutNode(additionalConstraints: constraints);

  @override
  void updateLayoutNode(
    BuildContext context,
    covariant ConstrainedBoxLayoutNode layoutNode,
  ) {
    layoutNode.additionalConstraints = constraints;
  }
}

/// A box that limits its size only when it's unconstrained.
class LimitedBox extends SingleChildLayoutWidget {
  /// Creates a box that limits its size only when it's unconstrained.
  const LimitedBox({
    super.key,
    this.maxWidth = double.infinity,
    this.maxHeight = double.infinity,
    super.child,
  }) : assert(maxWidth >= 0.0, 'maxWidth must be non-negative.'),
       assert(maxHeight >= 0.0, 'maxHeight must be non-negative.');

  /// The maximum width the child can be when the incoming width constraint is unbounded.
  final double maxWidth;

  /// The maximum height the child can be when the incoming height constraint is unbounded.
  final double maxHeight;

  @override
  LayoutNode createLayoutNode() =>
      LimitedBoxLayoutNode(maxWidth: maxWidth, maxHeight: maxHeight);

  @override
  void updateLayoutNode(
    BuildContext context,
    covariant LimitedBoxLayoutNode layoutNode,
  ) {
    layoutNode.maxWidth = maxWidth;
    layoutNode.maxHeight = maxHeight;
  }
}
