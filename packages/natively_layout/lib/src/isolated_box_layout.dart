import 'package:natively_geometry/natively_geometry.dart';

import 'align_layout_node.dart';
import 'box_constraints.dart';
import 'constrained_box_layout_node.dart';
import 'flex_layout_node.dart';
import 'layout_node.dart';
import 'limited_box_layout_node.dart';
import 'multi_child_layout_node.dart';
import 'padding_layout_node.dart';
import 'parent_data.dart';
import 'proxy_layout_node.dart';
import 'single_child_layout_node.dart';
import 'sized_box_layout_node.dart';
import 'stack_layout_node.dart';

/// Prepares projected frames from existing structural algorithms without
/// attaching a layout owner or mutating the mounted layout tree.
Map<LayoutNode, LayoutNode>? layoutIsolatedBoxChildren(
  SingleChildLayoutNode root,
  BoxConstraints offer,
) {
  if (root.needsLayout ||
      root.child == null ||
      !offer.isTight ||
      !offer.biggest.isFinite) {
    return null;
  }
  final copies = Map<LayoutNode, LayoutNode>.identity();
  final isolatedRoot = SizedBoxLayoutNode();
  copies[root] = isolatedRoot;

  LayoutNode copy(LayoutNode node) {
    if (node.needsLayout || !node.hasSize || node.constraints == null) {
      throw const IsolatedBoxLayoutUnavailable();
    }
    final isolated = _copyContents(node);
    if (isolated == null) throw const IsolatedBoxLayoutUnavailable();
    copies[node] = isolated;
    if (isolated is SingleChildLayoutNode && node is SingleChildLayoutNode) {
      if (node.child case final child?) isolated.child = copy(child);
    } else if (isolated is MultiChildLayoutNode &&
        node is MultiChildLayoutNode) {
      for (final child in node.children) {
        final childCopy = copy(child);
        isolated.addChild(childCopy);
        _copyParentData(child, childCopy);
      }
    } else {
      node.visitChildren((_) => throw const IsolatedBoxLayoutUnavailable());
    }
    return isolated;
  }

  try {
    isolatedRoot.child = copy(root.child!);
    isolatedRoot.layout(offer);
    return copies;
  } on IsolatedBoxLayoutUnavailable {
    return null;
  }
}

LayoutNode? _copyContents(LayoutNode node) {
  // Subclasses can alter their algorithm or perform work while laying out.
  // Only these built-in implementations are equivalent to the copies below.
  if (node.runtimeType == ProxyLayoutNode) return ProxyLayoutNode();
  if (node.runtimeType == SizedBoxLayoutNode && node is SizedBoxLayoutNode) {
    return SizedBoxLayoutNode(width: node.width, height: node.height);
  }
  if (node.runtimeType == PaddingLayoutNode && node is PaddingLayoutNode) {
    return PaddingLayoutNode(padding: node.padding);
  }
  if (node.runtimeType == ConstrainedBoxLayoutNode &&
      node is ConstrainedBoxLayoutNode) {
    return ConstrainedBoxLayoutNode(
      additionalConstraints: node.additionalConstraints,
    );
  }
  if (node.runtimeType == LimitedBoxLayoutNode &&
      node is LimitedBoxLayoutNode) {
    return LimitedBoxLayoutNode(
      maxWidth: node.maxWidth,
      maxHeight: node.maxHeight,
    );
  }
  if ((node.runtimeType == AlignLayoutNode ||
          node.runtimeType == CenterLayoutNode) &&
      node is AlignLayoutNode) {
    return AlignLayoutNode(
      alignment: node.alignment,
      widthFactor: node.widthFactor,
      heightFactor: node.heightFactor,
    );
  }
  if (node.runtimeType == FlexLayoutNode && node is FlexLayoutNode) {
    return node.copyIsolatedFlex();
  }
  if (node.runtimeType == StackLayoutNode && node is StackLayoutNode) {
    return StackLayoutNode(alignment: node.alignment, fit: node.fit);
  }
  return node.copyIsolatedLeaf();
}

void _copyParentData(LayoutNode original, LayoutNode copy) {
  final source = original.parentData;
  final target = copy.parentData;
  switch ((source, target)) {
    case (final FlexParentData source, final FlexParentData target):
      target.flex = source.flex;
      target.fit = source.fit;
    case (final StackParentData source, final StackParentData target):
      target
        ..left = source.left
        ..top = source.top
        ..right = source.right
        ..bottom = source.bottom
        ..width = source.width
        ..height = source.height;
    case (final source, final target):
      if (source.runtimeType != target.runtimeType) {
        throw const IsolatedBoxLayoutUnavailable();
      }
  }
}

/// A measured leaf whose result remains valid under the exact resolved
/// constraints, including any auxiliary properties derived from its size.
final class IsolatedResolvedLeaf extends LayoutNode {
  IsolatedResolvedLeaf(LayoutNode original)
    : _constraints = original.constraints!,
      _size = original.size,
      _baseline = original.alphabeticBaseline;

  final BoxConstraints _constraints;
  final Size _size;
  final double? _baseline;

  @override
  double? get alphabeticBaseline => _baseline;

  @override
  void performLayout() {
    if (constraints != _constraints) throw const IsolatedBoxLayoutUnavailable();
    size = _size;
  }

  @override
  void visitChildren(void Function(LayoutNode) visitor) {}
}

/// Ordinary layout must handle an input unavailable in the isolated scope.
final class IsolatedBoxLayoutUnavailable implements Exception {
  const IsolatedBoxLayoutUnavailable();
}
