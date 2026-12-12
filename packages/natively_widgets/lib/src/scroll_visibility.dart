// Shared focused-descendant visibility support for Natively scrollables.
//
// This remains an internal widget-layer contract. Dart supplies resolved
// content-space geometry; the native scroll host owns the physical visibility
// decision, temporary keyboard range, clamping, and animation.

import 'dart:math' as math;

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'layout_element.dart';
import 'media_query.dart';
import 'native_control.dart';
import 'navigation/presentation_root.dart';

/// The existing root geometry notification can wake its focused editor without
/// polling, rebuilding a subtree, or adding a layout/commit phase.
abstract interface class FocusedVisibilityClient {
  void scheduleVisibilityCheck();
}

/// Resolves unconsumed occlusion at its measured coordinate owner. Media below
/// that owner may already have consumed keyboard/safe regions.
({LayoutNode node, EdgeInsets insets}) visibilityBoundary(LayoutElement host) {
  MediaQueryData? original;
  Element? current = host;
  while (current != null) {
    final widget = current.widget;
    if (widget is NavigationPresentationRoot) {
      return (
        node: (current as LayoutElement).layoutNode,
        insets: widget.environment?.viewInsets ?? EdgeInsets.zero,
      );
    }
    if (widget is MediaQuery) original = widget.data;
    if (current is NativeControlRootElement) {
      return (
        node: current.layoutNode,
        insets: original?.viewInsets ?? EdgeInsets.zero,
      );
    }
    current = current.parent;
  }
  throw StateError('Scroll visibility requires a measured native root.');
}

/// Internal contract implemented by scrollable elements that can reveal a
/// focused descendant using their actual native physical scroll position.
abstract interface class ScrollVisibilityHost {
  /// The axis this host can move along.
  Axis get visibilityAxis;

  /// Ensures [descendant] is visible inside this scrollable after platform
  /// occlusion represented by [viewInsets] is removed from the root viewport.
  void ensureDescendantVisible(
    LayoutNode descendant, {
    required EdgeInsets viewInsets,
    required EdgeInsets scrollPadding,
  });
}

final class EnsureVisibleGeometry {
  const EnsureVisibleGeometry({
    required this.descendantRect,
    required this.viewportInsets,
  });

  final Rect descendantRect;
  final EdgeInsets viewportInsets;
}

/// Resolves only the structural geometry that the native scroll host cannot
/// derive. No scroll offset is read and no visibility decision is made here.
EnsureVisibleGeometry? ensureVisibleGeometry({
  required LayoutNode descendant,
  required LayoutNode scrollNode,
  required LayoutNode rootNode,
  required EdgeInsets viewInsets,
}) {
  if (!descendant.hasSize ||
      descendant.needsLayout ||
      !scrollNode.hasSize ||
      scrollNode.needsLayout ||
      !rootNode.hasSize ||
      rootNode.needsLayout) {
    return null;
  }

  final descendantRect = rectInVisibilityAncestor(descendant, scrollNode);
  final viewportRect = rectInVisibilityAncestor(scrollNode, rootNode);
  if (descendantRect == null || viewportRect == null) return null;

  final unobscuredLeft = viewInsets.left;
  final unobscuredTop = viewInsets.top;
  final unobscuredRight = rootNode.size.width - viewInsets.right;
  final unobscuredBottom = rootNode.size.height - viewInsets.bottom;

  final visibleLeft = math.max(viewportRect.left, unobscuredLeft);
  final visibleTop = math.max(viewportRect.top, unobscuredTop);
  final visibleRight = math.min(viewportRect.right, unobscuredRight);
  final visibleBottom = math.min(viewportRect.bottom, unobscuredBottom);
  if (visibleRight <= visibleLeft || visibleBottom <= visibleTop) return null;

  return EnsureVisibleGeometry(
    descendantRect: descendantRect,
    viewportInsets: EdgeInsets.fromLTRB(
      visibleLeft - viewportRect.left,
      visibleTop - viewportRect.top,
      viewportRect.right - visibleRight,
      viewportRect.bottom - visibleBottom,
    ),
  );
}

Rect? rectInVisibilityAncestor(LayoutNode node, LayoutNode ancestor) {
  var offset = Offset.zero;
  LayoutNode? current = node;
  while (current != null && current != ancestor) {
    final parentData = current.parentData;
    if (parentData is BoxParentData) {
      offset += parentData.offset;
    }
    current = current.parent;
  }
  if (current == null) return null;
  return Rect.fromLTWH(offset.dx, offset.dy, node.size.width, node.size.height);
}
