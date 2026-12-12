import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'layout_element.dart';

/// Sizes its child to a width-to-height ratio when parent bounds allow it.
class AspectRatio extends SingleChildLayoutWidget {
  const AspectRatio({super.key, required this.aspectRatio, super.child})
    : assert(aspectRatio > 0 && aspectRatio < double.infinity);

  /// The width divided by the height. Parent bounds take precedence.
  final double aspectRatio;

  @override
  AspectRatioLayoutNode createLayoutNode() =>
      AspectRatioLayoutNode(aspectRatio: aspectRatio);

  @override
  void updateLayoutNode(
    BuildContext context,
    covariant AspectRatioLayoutNode layoutNode,
  ) {
    layoutNode.aspectRatio = aspectRatio;
  }
}
