import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'directionality.dart';
import 'layout_element.dart';

/// Offers the child a fraction of the maximum bounds on one or both axes.
///
/// A factor greater than one can make the child overflow the box. This
/// structural widget does not add clipping or another native view.
class FractionallySizedBox extends SingleChildLayoutWidget {
  const FractionallySizedBox({
    super.key,
    this.alignment = Alignment.center,
    this.widthFactor,
    this.heightFactor,
    super.child,
  }) : assert(
         widthFactor == null ||
             widthFactor >= 0 && widthFactor < double.infinity,
       ),
       assert(
         heightFactor == null ||
             heightFactor >= 0 && heightFactor < double.infinity,
       );

  /// Positions the child inside this box, resolving directional alignment.
  final AlignmentGeometry alignment;

  /// A nonnegative multiplier for a finite maximum width.
  /// Null forwards the incoming width constraints.
  final double? widthFactor;

  /// A nonnegative multiplier for a finite maximum height.
  /// Null forwards the incoming height constraints.
  final double? heightFactor;

  @override
  FractionallySizedBoxLayoutNode createLayoutNode() =>
      FractionallySizedBoxLayoutNode(
        widthFactor: widthFactor,
        heightFactor: heightFactor,
      );

  @override
  void updateLayoutNode(
    BuildContext context,
    covariant FractionallySizedBoxLayoutNode layoutNode,
  ) {
    layoutNode.configure(
      alignment: alignment.resolve(Directionality.maybeOf(context)),
      widthFactor: widthFactor,
      heightFactor: heightFactor,
    );
  }
}
