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
    this._shrinkWrap = false,
    this.onBeforeChildrenLayout,
    this.onAfterChildrenLayout,
    this.onLayout,
    this.childConstraintsProvider,
  });

  /// The axis along which scrolling proceeds.
  Axis scrollDirection;

  /// Whether the main-axis size follows the natural content extent, clamped
  /// to the constraints (Flutter's `ScrollView.shrinkWrap`), instead of
  /// filling the maximum main-axis constraint.
  bool get shrinkWrap => _shrinkWrap;
  bool _shrinkWrap;

  set shrinkWrap(bool value) {
    if (_shrinkWrap == value) return;
    _shrinkWrap = value;

    // sizedByConstraints decides this node's relayout boundary. The parent
    // must lay this node out again so layout() recomputes that boundary.
    markNeedsLayout();
    parent?.markNeedsLayout();
  }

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

  /// The main-axis extent of the content itself (rows plus padding), before
  /// any viewport-relative extension. A shrink-wrapping viewport sizes to it.
  double naturalMainExtent = 0.0;

  // A filling viewport takes the finite constraints (or their minimum on an
  // unbounded axis), so row measurements change content geometry, never its
  // size. A shrink-wrapping viewport's size follows its content, so it must
  // not be a relayout boundary; the shrinkWrap setter re-lays out the parent.
  @override
  bool get sizedByConstraints => !_shrinkWrap;

  @override
  void performLayout() {
    final c = constraints!;
    final vertical = scrollDirection == Axis.vertical;
    var w = c.maxWidth.isFinite ? c.maxWidth : c.minWidth;
    var h = c.maxHeight.isFinite ? c.maxHeight : c.minHeight;

    // Start a shrink-wrapping viewport at its last known content extent, so a
    // steady layout materialises only the rows that extent needs.
    if (_shrinkWrap) {
      if (vertical) {
        h = naturalMainExtent;
      } else {
        w = naturalMainExtent;
      }
    }
    size = c.constrain(Size(w, h));

    var pass = 0;
    pass = _layoutChildren(pass);

    // A shrink-wrapping viewport is as long as its content within the
    // main-axis constraints. Its size bounds the retained range, so re-run the
    // range/measurement loop until size and content agree. Unbounded main axes
    // start at the minimum and grow to the full (estimated, then measured)
    // content, as Flutter's shrink-wrapping viewport does.
    var resize = 0;
    while (_shrinkWrap) {
      final natural = naturalMainExtent;
      final target = vertical
          ? natural.clamp(c.minHeight, c.maxHeight)
          : natural.clamp(c.minWidth, c.maxWidth);
      final current = vertical ? size.height : size.width;
      if ((target - current).abs() < 1e-9) break;

      resize++;
      if (resize >= 32) {
        throw StateError(
          'Shrink-wrapping LazyScrollLayoutNode failed to converge after 32 '
          'resizes. Lazy child extents must stabilise under unchanged '
          'constraints.',
        );
      }

      size = vertical ? Size(size.width, target) : Size(target, size.height);
      pass = _layoutChildren(pass);
    }

    onLayout?.call();
  }

  int _layoutChildren(int pass) {
    onBeforeChildrenLayout?.call();

    // Variable-extent lists can discover new geometry only after their current
    // children have been measured. The widget layer may then extend/shrink the
    // retained range. Iterate until that range is stable so every newly-mounted
    // child receives constraints before native materialisation.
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
      if (!needsAnotherPass) return pass;

      pass++;
      if (pass >= 32) {
        throw StateError(
          'LazyScrollLayoutNode failed to converge after 32 measurement passes. '
          'Lazy child extents must stabilise under unchanged constraints.',
        );
      }
    }
  }
}
