import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'align.dart';
import 'clip_widgets.dart';
import 'constrained_box.dart';
import 'decorated_box.dart';
import 'decoration.dart';
import 'padding.dart';
import 'transform.dart';

/// A convenience widget that combines common painting, positioning, and sizing widgets.
///
/// A container first surrounds the child with [padding] (to counter the
/// [decoration]'s borders), then applies additional [constraints] to the padded child
/// (incorporating the [width] and [height] as constraints, if specified), then surrounds
/// the result with an additional [margin].
///
/// During the painting, a container first applies the given [transform], then paints the
/// [decoration] to fill the padded extent, then paints the child, and finally paints the
/// [foregroundDecoration], also filling the padded extent.
///
/// Containers with no children try to be as big as possible unless the incoming
/// constraints are unbounded, in which case they try to be as small as possible.
/// Containers with children size themselves to their children.
class Container extends StatelessWidget {
  /// Creates a widget that combines common painting, positioning, and sizing widgets.
  Container({
    super.key,
    this.alignment,
    this.padding,
    Color? color,
    Decoration? decoration,
    this.foregroundDecoration,
    double? width,
    double? height,
    BoxConstraints? constraints,
    this.margin,
    this.transform,
    this.transformAlignment,
    this.child,
    this.clipBehavior = Clip.none,
  }) : assert(margin == null || margin.isNonNegative),
       assert(padding == null || padding.isNonNegative),
       assert(
         color == null || decoration == null,
         'Cannot provide both a color and a decoration\n'
         'To provide both, use "decoration: BoxDecoration(color: color)".',
       ),
       assert(
         decoration != null || clipBehavior == Clip.none,
         'Cannot provide a non-none clipBehavior without a decoration.',
       ),
       decoration =
           decoration ?? (color != null ? BoxDecoration(color: color) : null),
       constraints = (width != null || height != null)
           ? constraints?.tighten(width: width, height: height) ??
                 BoxConstraints.tightFor(width: width, height: height)
           : constraints;

  /// The widget below this widget in the tree.
  final Widget? child;

  /// Align the [child] within the container.
  final AlignmentGeometry? alignment;

  /// Empty space to inscribe inside the [decoration]. The [child], if any, is
  /// placed inside this padding.
  final EdgeInsetsGeometry? padding;

  /// The decoration to paint behind the [child].
  final Decoration? decoration;

  /// The decoration to paint in front of the [child].
  final Decoration? foregroundDecoration;

  /// Additional constraints to apply to the child.
  final BoxConstraints? constraints;

  /// Empty space to surround the [decoration] and [child].
  final EdgeInsetsGeometry? margin;

  /// The transformation matrix to apply before painting the container.
  final Matrix4? transform;

  /// The alignment of the origin, relative to the size of the container, if [transform] is specified.
  final AlignmentGeometry? transformAlignment;

  /// The clip behavior when [Container.decoration] or [Container.foregroundDecoration] is specified.
  final Clip clipBehavior;

  EdgeInsetsGeometry? get _paddingIncludingDecoration {
    if (decoration == null || decoration!.padding == null) {
      return padding;
    }
    final edgePadding = decoration!.padding!;
    if (padding == null) {
      return edgePadding;
    }
    return padding! + edgePadding;
  }

  @override
  Widget build(BuildContext context) {
    Widget? current = child;

    if (child == null && (constraints == null || !constraints!.isTight)) {
      current = const LimitedBox(
        maxWidth: 0.0,
        maxHeight: 0.0,
        child: ConstrainedBox(constraints: BoxConstraints.expand()),
      );
    } else if (alignment != null) {
      current = Align(alignment: alignment!, child: current);
    }

    final effectivePadding = _paddingIncludingDecoration;
    if (effectivePadding != null) {
      current = Padding(padding: effectivePadding, child: current);
    }

    if (clipBehavior != Clip.none) {
      assert(decoration != null);
      final d = decoration;
      if (d is BoxDecoration) {
        if (d.shape == BoxShape.circle) {
          current = ClipOval(clipBehavior: clipBehavior, child: current);
        } else if (d.borderRadius != null) {
          current = ClipRRect(
            borderRadius: d.borderRadius!,
            clipBehavior: clipBehavior,
            child: current,
          );
        } else {
          current = ClipRect(clipBehavior: clipBehavior, child: current);
        }
      } else {
        current = ClipRect(clipBehavior: clipBehavior, child: current);
      }
    }

    if (decoration != null) {
      current = DecoratedBox(decoration: decoration!, child: current);
    }

    if (foregroundDecoration != null) {
      current = DecoratedBox(
        decoration: foregroundDecoration!,
        position: DecorationPosition.foreground,
        child: current,
      );
    }

    if (constraints != null) {
      current = ConstrainedBox(constraints: constraints!, child: current);
    }

    if (margin != null) {
      current = Padding(padding: margin!, child: current);
    }

    if (transform != null) {
      current = Transform(
        transform: transform!,
        alignment: transformAlignment,
        child: current,
      );
    }

    return current!;
  }
}
