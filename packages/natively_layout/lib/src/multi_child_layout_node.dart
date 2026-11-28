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
  /// The callback configures descendants and returns top overlap and the
  /// distance to extend the body past the resting bottom boundary.
  factory MultiChildLayoutNode.measuredSlots({
    required (bool, double) Function(
      double topHeight,
      double bottomHeight,
      double height,
      double obstruction,
      double contentBottom,
    )
    configureBody,
    bool Function()? fitContent,
    bool Function()? bodyOverlapChanged,
    double Function()? topObstruction,
    double Function()? bottomObstruction,
    EdgeInsets Function(Size viewport)? tabObstruction,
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
    this.fitContent,
    this.bodyOverlapChanged,
    this.topObstruction,
    this.bottomObstruction,
    this.tabObstruction,
  });

  final (bool, double) Function(
    double topHeight,
    double bottomHeight,
    double height,
    double obstruction,
    double contentBottom,
  )
  configureBody;
  final bool Function()? fitContent;
  final bool Function()? bodyOverlapChanged;
  final double Function()? topObstruction;
  final double Function()? bottomObstruction;
  final EdgeInsets Function(Size viewport)? tabObstruction;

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
    final tab = tabObstruction?.call(size) ?? EdgeInsets.zero;
    final barConstraints = BoxConstraints.tightFor(width: size.width);
    children[1].layout(barConstraints, parentUsesSize: true);
    children[2].layout(barConstraints, parentUsesSize: true);
    final bottomHeight = children[2].size.height;
    final obstruction = math.max(bottomObstruction?.call() ?? 0.0, tab.bottom);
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
    final shrinkWrap =
        incoming.minHeight < incoming.maxHeight && fitContent?.call() == true;
    var fittedHeight = size.height;
    var topHeight = 0.0;
    bool layoutBody() {
      final topInset = topObstruction?.call() ?? 0.0;
      if (!topInset.isFinite || topInset < 0) {
        throw StateError(
          'Measured top obstruction must be finite and nonnegative.',
        );
      }
      topHeight = math.max(
        children[1].size.height,
        math.min(math.max(topInset, tab.top), size.height),
      );
      final (overlapTop, bottomExtension) = configureBody(
        topHeight,
        bottomHeight,
        size.height,
        obstruction,
        contentBottom,
      );
      if (!bottomExtension.isFinite ||
          bottomExtension < 0 ||
          bottomExtension > size.height - contentBottom) {
        throw StateError('Measured body extension is outside the viewport.');
      }
      // Configuration can replace the body node.
      final body = children[0];
      final bodyTop = overlapTop ? 0.0 : topHeight;
      final bodyBottom = contentBottom + bottomExtension;
      final bodyHeight = math.max(0.0, bodyBottom - bodyTop);
      final bodyWidth = size.width - tab.left - tab.right;
      body.layout(
        BoxConstraints(
          minWidth: bodyWidth,
          maxWidth: bodyWidth,
          minHeight: shrinkWrap ? 0.0 : bodyHeight,
          maxHeight: bodyHeight,
        ),
        parentUsesSize: true,
      );
      if (shrinkWrap) {
        final reservedBelowBody = size.height - bodyBottom;
        fittedHeight = math.max(
          topHeight + bottomHeight,
          bodyTop + body.size.height + reservedBelowBody,
        );
      }
      (body.parentData as BoxParentData).offset = Offset(tab.left, bodyTop);
      return overlapTop;
    }

    var overlapTop = layoutBody();
    // A nested measured body may first mount its scroll when it receives its
    // constraints. Resolve a changed overlap before publishing this layout.
    if (bodyOverlapChanged?.call() == true) overlapTop = layoutBody();
    if (shrinkWrap) {
      size = incoming.constrain(Size(size.width, fittedHeight));
    }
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

    (children[1].parentData as BoxParentData).offset = Offset.zero;
    // Preserve ordinary non-flex overflow positioning when bars exceed height.
    (children[2].parentData as BoxParentData).offset = Offset(
      0,
      math.max(overlapTop ? 0 : topHeight, size.height - bottomHeight),
    );
  }
}
