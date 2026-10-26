// LazyScrollLayoutNode for Natively virtualised scrolling.
//
// Conforms to docs/LAYOUT.md, docs/NODE_MODEL.md, and ADR-0018.

import 'package:natively_geometry/natively_geometry.dart';

import 'box_constraints.dart';
import 'flex_enums.dart';
import 'layout_node.dart';
import 'multi_child_layout_node.dart';

/// A [MultiChildLayoutNode] that hosts lazily-materialised children in a scrollable viewport.
///
/// Unlike [SingleChildScrollLayoutNode], [LazyScrollLayoutNode] hosts multiple children
/// positioned at arbitrary content-space frames without requiring unmounted intermediate
/// children to exist.
class LazyScrollLayoutNode extends MultiChildLayoutNode {
  /// Creates a lazy scroll layout node.
  LazyScrollLayoutNode({
    this.scrollDirection = Axis.vertical,
    this.padding = EdgeInsets.zero,
    this.onBeforeChildrenLayout,
    this.onAfterChildrenLayout,
    this.onLayout,
    this.childConstraintsProvider,
  });

  /// The axis along which scrolling proceeds.
  Axis scrollDirection;

  /// The amount of space by which to inset the scrollable area.
  EdgeInsets padding;

  /// Optional callback invoked after the viewport size is resolved but before
  /// lazy children are laid out. The widget layer uses this to materialise the
  /// initial retained range so newly-created children participate in the same
  /// layout pass.
  void Function()? onBeforeChildrenLayout;

  /// Optional callback invoked after the current lazy children have been laid
  /// out. Return `true` when measurement changed the retained range and another
  /// child-layout pass is required before this layout can be considered stable.
  bool Function()? onAfterChildrenLayout;

  /// Optional callback invoked when layout completes.
  void Function()? onLayout;

  /// Optional provider for child constraints given a child node.
  BoxConstraints Function(LayoutNode child)? childConstraintsProvider;

  Size _contentSize = Size.zero;

  /// The size of the full scrollable content.
  ///
  /// This may represent a large virtual extent (e.g. 100,000 items) even though
  /// only a small subset of children are currently adopted into [children].
  Size get contentSize => _contentSize;

  set contentSize(Size value) {
    if (_contentSize == value) return;
    // contentSize is scroll-host metadata. It does not participate in this
    // node's own viewport sizing or child constraints, so changing it must not
    // recursively dirty a layout that may currently be in progress.
    _contentSize = value;
  }

  // The viewport fills the finite constraints (or their minimum on an
  // unbounded axis). Row measurements change content geometry, never its size.
  @override
  bool get sizedByConstraints => true;

  @override
  void performLayout() {
    final c = constraints!;
    final w = c.maxWidth.isFinite ? c.maxWidth : c.minWidth;
    final h = c.maxHeight.isFinite ? c.maxHeight : c.minHeight;
    size = c.constrain(Size(w, h));

    onBeforeChildrenLayout?.call();

    // Variable-extent lists can discover new geometry only after their current
    // children have been measured. The widget layer may then extend/shrink the
    // retained range. Iterate until that range is stable so every newly-mounted
    // child receives constraints before native materialisation.
    var pass = 0;
    while (true) {
      final currentChildren = List<LayoutNode>.of(children);
      for (final child in currentChildren) {
        final childConstraints =
            childConstraintsProvider?.call(child) ??
            (scrollDirection == Axis.vertical
                ? BoxConstraints(
                    minWidth: (size.width - padding.horizontal).clamp(
                      0.0,
                      double.infinity,
                    ),
                    maxWidth: (size.width - padding.horizontal).clamp(
                      0.0,
                      double.infinity,
                    ),
                    minHeight: 0.0,
                    maxHeight: double.infinity,
                  )
                : BoxConstraints(
                    minWidth: 0.0,
                    maxWidth: double.infinity,
                    minHeight: (size.height - padding.vertical).clamp(
                      0.0,
                      double.infinity,
                    ),
                    maxHeight: (size.height - padding.vertical).clamp(
                      0.0,
                      double.infinity,
                    ),
                  ));
        child.layout(childConstraints, parentUsesSize: true);
      }

      final needsAnotherPass = onAfterChildrenLayout?.call() ?? false;
      if (!needsAnotherPass) break;

      pass++;
      if (pass >= 32) {
        throw StateError(
          'LazyScrollLayoutNode failed to converge after 32 measurement passes. '
          'Lazy child extents must stabilise under unchanged constraints.',
        );
      }
    }

    onLayout?.call();
  }
}
