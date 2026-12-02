import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'decoration.dart';
import 'directionality.dart';
import 'multi_child_layout_widget.dart';
import 'rect_clipped_multi_child_element.dart';

export 'package:natively_layout/natively_layout.dart'
    show WrapAlignment, WrapCrossAlignment;

/// Arranges children in rows or columns, starting a new run when necessary.
class Wrap extends MultiChildLayoutWidget {
  const Wrap({
    super.key,
    this.direction = Axis.horizontal,
    this.alignment = WrapAlignment.start,
    this.spacing = 0.0,
    this.runAlignment = WrapAlignment.start,
    this.runSpacing = 0.0,
    this.crossAxisAlignment = WrapCrossAlignment.start,
    this.textDirection,
    this.verticalDirection = VerticalDirection.down,
    this.clipBehavior = Clip.none,
    super.children,
  });

  /// The axis along which children are placed within a run.
  final Axis direction;

  /// Distributes free space within each run.
  final WrapAlignment alignment;

  /// Gap between consecutive children within a run.
  final double spacing;

  /// Distributes free space between runs on the cross axis.
  final WrapAlignment runAlignment;

  /// Gap between consecutive runs.
  final double runSpacing;

  /// Aligns each child across the thickness of its run.
  final WrapCrossAlignment crossAxisAlignment;

  /// Overrides the ambient horizontal direction and start/end resolution.
  final TextDirection? textDirection;

  /// Defines the vertical order of children or runs.
  final VerticalDirection verticalDirection;

  /// Requests a native rectangular clip when the run layout overflows.
  final Clip clipBehavior;

  @override
  WrapLayoutNode createLayoutNode() => WrapLayoutNode();

  @override
  void updateLayoutNode(
    BuildContext context,
    covariant WrapLayoutNode layoutNode,
  ) {
    validateClipBehavior(clipBehavior);
    layoutNode.configure(
      direction: direction,
      alignment: alignment,
      spacing: spacing,
      runAlignment: runAlignment,
      runSpacing: runSpacing,
      crossAxisAlignment: crossAxisAlignment,
      textDirection: textDirection ?? Directionality.maybeOf(context),
      verticalDirection: verticalDirection,
    );
  }

  @override
  MultiChildLayoutElement createElement() => _WrapElement(this);
}

class _WrapElement extends RectClippedMultiChildElement {
  _WrapElement(Wrap super.widget);

  WrapLayoutNode get _wrapLayout => layoutNode as WrapLayoutNode;

  @override
  Clip get requestedClip => (widget as Wrap).clipBehavior;

  @override
  Clip get effectiveClip => _wrapLayout.hasOverflow ? requestedClip : Clip.none;

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    _wrapLayout.onOverflowChanged = markClipChanged;
  }

  @override
  void unmount() {
    _wrapLayout.onOverflowChanged = null;
    super.unmount();
  }
}
