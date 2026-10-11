// MultiChildLayoutNode abstraction for Natively layout.
//
// Conforms to docs/NODE_MODEL.md and docs/LAYOUT.md.

import 'dart:collection';
import 'dart:math' as math;

import 'package:natively_geometry/natively_geometry.dart';

import 'box_constraints.dart';
import 'layout_node.dart';
import 'parent_data.dart';

/// A [LayoutNode] that manages an ordered collection of layout children.
abstract class MultiChildLayoutNode extends LayoutNode {
  MultiChildLayoutNode();

  /// Internal measured-slot adapter: native order is body, top, bottom.
  /// The callback configures current descendants and returns top/bottom overlap.
  factory MultiChildLayoutNode.measuredSlots({
    required (bool, bool) Function(
      double topHeight,
      double bottomHeight,
      double height,
      double obstruction,
      double contentBottom,
    )
    configureBody,
    double Function()? bottomObstruction,
  }) = _MeasuredSlotLayoutNode;

  final List<LayoutNode> _children = [];
  late final List<LayoutNode> _childrenView = UnmodifiableListView(_children);

  /// The unmodifiable list of direct layout children of this node.
  List<LayoutNode> get children => _childrenView;

  /// The number of direct layout children.
  int get childCount => _children.length;

  /// Inserts [child] at the specified [index] in this node's child list.
  void insertChild(LayoutNode child, int index) {
    assert(index >= 0 && index <= _children.length);
    adoptChild(child);
    _children.insert(index, child);
    markNeedsLayout();
  }

  /// Appends [child] to the end of this node's child list.
  void addChild(LayoutNode child) {
    insertChild(child, _children.length);
  }

  /// Alias for [addChild].
  void add(LayoutNode child) => addChild(child);

  /// Removes [child] from this node's child list.
  void removeChild(LayoutNode child) {
    final removed = _children.remove(child);
    assert(removed, 'Child was not in child list: $child');
    dropChild(child);
    markNeedsLayout();
  }

  /// Moves [child] to [newIndex] in this node's child list.
  void moveChild(LayoutNode child, int newIndex) {
    assert(newIndex >= 0 && newIndex < _children.length);
    final currentIndex = _children.indexOf(child);
    assert(currentIndex != -1, 'Child was not in child list: $child');
    if (currentIndex == newIndex) return;
    _children.removeAt(currentIndex);
    _children.insert(newIndex, child);
    markNeedsLayout();
  }

  /// Synchronizes this node's child list with [newChildren].
  ///
  /// Reuses existing adopted children without dropping and re-adopting them.
  void setChildren(List<LayoutNode> newChildren) {
    var identicalList = _children.length == newChildren.length;
    if (identicalList) {
      for (var i = 0; i < _children.length; i++) {
        if (!identical(_children[i], newChildren[i])) {
          identicalList = false;
          break;
        }
      }
    }
    if (identicalList) return;

    final newSet = newChildren.toSet();
    // Drop children no longer present.
    for (final child in _children.toList()) {
      if (!newSet.contains(child)) {
        dropChild(child);
      }
    }

    // Adopt newly introduced children.
    final existingSet = _children.toSet();
    for (final child in newChildren) {
      if (!existingSet.contains(child)) {
        adoptChild(child);
      }
    }

    _children
      ..clear()
      ..addAll(newChildren);
    markNeedsLayout();
  }

  @override
  void visitChildren(void Function(LayoutNode child) visitor) {
    for (var i = 0; i < _children.length; i++) {
      visitor(_children[i]);
    }
  }
}

class _MeasuredSlotLayoutNode extends MultiChildLayoutNode {
  _MeasuredSlotLayoutNode({
    required this.configureBody,
    this.bottomObstruction,
  });

  final (bool, bool) Function(
    double topHeight,
    double bottomHeight,
    double height,
    double obstruction,
    double contentBottom,
  )
  configureBody;
  final double Function()? bottomObstruction;

  String? _lastOverflowMessage;

  @override
  void performLayout() {
    final incoming = constraints!;
    if (!incoming.hasBoundedWidth || !incoming.hasBoundedHeight) {
      throw StateError('Measured screen slots require finite constraints.');
    }
    if (childCount != 3) {
      throw StateError('Measured screen slots require body, top and bottom.');
    }
    size = incoming.biggest;
    final barConstraints = BoxConstraints.tightFor(width: size.width);
    children[1].layout(barConstraints, parentUsesSize: true);
    children[2].layout(barConstraints, parentUsesSize: true);
    final topHeight = children[1].size.height;
    final bottomHeight = children[2].size.height;
    final obstruction = bottomObstruction?.call() ?? 0.0;
    if (!obstruction.isFinite || obstruction < 0) {
      throw StateError(
        'Measured screen obstruction must be finite and nonnegative.',
      );
    }
    // Compute local geometry before descendant configuration, never from media
    // size or the retained body's previous layout.
    final contentBottom = math.max(
      0.0,
      size.height - math.max(obstruction, bottomHeight),
    );
    final (overlapTop, overlapBottom) = configureBody(
      topHeight,
      bottomHeight,
      size.height,
      obstruction,
      contentBottom,
    );
    assert(() {
      final requiredHeight = (overlapTop ? 0.0 : topHeight) + bottomHeight;
      final overflow = requiredHeight - size.height;
      final message = overflow > 0
          ? 'A Natively Flex overflowed by ${overflow.toStringAsFixed(1)} logical '
                'pixels on the bottom. direction=vertical, '
                'available=${size.height.toStringAsFixed(1)}, '
                'required=${requiredHeight.toStringAsFixed(1)}. '
                'For a Row with wide children, consider wrapping children that should '
                'share the available width in Flexible or Expanded.'
          : null;
      if (message != null && message != _lastOverflowMessage) {
        print('[Natively.Layout] $message');
      }
      _lastOverflowMessage = message;
      return true;
    }());

    // Reconciliation can replace the body node. Fetch it after configuration.
    final body = children[0];
    final bodyTop = overlapTop ? 0.0 : topHeight;
    // The bar remains at the local bottom. Body exclusion accounts for the
    // overlapping bar/keyboard regions once rather than adding their heights.
    final bodyBottom = overlapBottom ? size.height : contentBottom;
    final bodyHeight = math.max(0.0, bodyBottom - bodyTop);
    body.layout(
      BoxConstraints.tight(Size(size.width, bodyHeight)),
      parentUsesSize: true,
    );
    (body.parentData as BoxParentData).offset = Offset(0, bodyTop);
    (children[1].parentData as BoxParentData).offset = Offset.zero;
    // Preserve ordinary non-flex overflow positioning when bars exceed height.
    (children[2].parentData as BoxParentData).offset = Offset(
      0,
      math.max(overlapTop ? 0 : topHeight, size.height - bottomHeight),
    );
  }
}
