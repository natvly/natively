// Stack and Positioned widgets for Natively widgets.
//
// Conforms to docs/LAYOUT.md, docs/NODE_MODEL.md, and Flutter 3.47.2 compatibility baseline.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'decoration.dart';
import 'directionality.dart';
import 'layout_element.dart';
import 'multi_child_layout_widget.dart';
import 'native_control.dart';
import 'parent_data_widget.dart';

/// A widget that positions its children relative to the edges of its box.
///
/// Implements the Stack structural layout contract in pure Dart. Stack produces
/// 0 NativeNodes and 0 native platform views (UIKit / Android Views) when unclipped.
class Stack extends MultiChildLayoutWidget {
  /// Creates a stack layout widget.
  const Stack({
    super.key,
    this.alignment = AlignmentDirectional.topStart,
    this.textDirection,
    this.fit = StackFit.loose,
    this.clipBehavior = Clip.none,
    super.children,
  });

  /// How to align the non-positioned and partially-positioned children in the stack.
  final AlignmentGeometry alignment;

  /// The text direction with which to resolve [alignment].
  ///
  /// Defaults to the ambient [Directionality] if null.
  final TextDirection? textDirection;

  /// How to size the non-positioned children in the stack.
  final StackFit fit;

  /// The content will be clipped (or not) according to this option.
  final Clip clipBehavior;

  @override
  LayoutNode createLayoutNode() {
    final effectiveDir = textDirection;
    final initialAlignment = effectiveDir != null
        ? alignment.resolve(effectiveDir)
        : Alignment.topLeft;
    return StackLayoutNode(alignment: initialAlignment, fit: fit);
  }

  @override
  void updateLayoutNode(
    BuildContext context,
    covariant StackLayoutNode layoutNode,
  ) {
    layoutNode.alignment = alignment.resolve(
      textDirection ?? Directionality.maybeOf(context),
    );
    layoutNode.fit = fit;
  }

  @override
  MultiChildLayoutElement createElement() => StackElement(this);
}

/// An element that manages a [Stack] widget and its layout node, conditionally
/// materializing a clipping native boundary when [Stack.clipBehavior] is not [Clip.none].
class StackElement extends MultiChildLayoutElement
    implements NativeHostElement {
  /// Creates a [StackElement].
  StackElement(Stack super.widget);

  NativeNodeId? _nativeId;
  NativeControlRootElement? _root;

  @override
  NativeNodeId get nativeId {
    assert(
      _nativeId != null,
      'StackElement has no native node when clipBehavior == Clip.none',
    );
    return _nativeId!;
  }

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => {
    'clipBehavior': NativeIntValue(
      nativeClipBehaviorValue((widget as Stack).clipBehavior),
    ),
  };

  @override
  Map<String, void Function()> get callbacks => const {};

  @override
  bool get isNativeContainer => (widget as Stack).clipBehavior != Clip.none;

  @override
  bool get isPresentationRoot => false;

  @override
  bool get hasNativeOwnedGeometry => false;

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    Element? ancestor = parent;
    while (ancestor != null && ancestor is! NativeControlRootElement) {
      ancestor = ancestor.parent;
    }
    _root = ancestor as NativeControlRootElement?;
    if (_root != null && isNativeContainer) {
      _nativeId = _root!.allocateId();
      _root!.registerControl(_nativeId!, this);
    }
  }

  @override
  void update(MultiChildLayoutWidget newWidget) {
    final oldStack = widget as Stack;
    final newStack = newWidget as Stack;
    final wasClipped = oldStack.clipBehavior != Clip.none;
    final isClipped = newStack.clipBehavior != Clip.none;

    super.update(newWidget);

    if (_root != null) {
      if (wasClipped != isClipped) {
        if (isClipped) {
          _nativeId = _root!.allocateId();
          _root!.registerControl(_nativeId!, this);
        } else {
          if (_nativeId != null) {
            _root!.unregisterControl(_nativeId!);
            _nativeId = null;
          }
        }
      } else if (isClipped && oldStack.clipBehavior != newStack.clipBehavior) {
        _root!.markPropertyChanged(_nativeId!);
      }
    }
  }

  @override
  void unmount() {
    if (_root != null && _nativeId != null) {
      _root!.unregisterControl(_nativeId!);
      _nativeId = null;
    }
    super.unmount();
  }
}

/// A widget that controls where a child of a [Stack] is positioned.
///
/// A [Positioned] widget must be a descendant of a [Stack]. It is a virtual
/// ParentData widget that produces 0 LayoutNodes and 0 NativeNodes, creating
/// no native wrapper view.
class Positioned extends ParentDataWidget<StackParentData> {
  /// Creates a widget that controls where a child of a [Stack] is positioned.
  const Positioned({
    super.key,
    this.left,
    this.top,
    this.right,
    this.bottom,
    this.width,
    this.height,
    required super.child,
  }) : assert(
         left == null || right == null || width == null,
         'Cannot provide both a width and a left and right position.',
       ),
       assert(
         top == null || bottom == null || height == null,
         'Cannot provide both a height and a top and bottom position.',
       );

  /// Creates a Positioned widget with the values from the given [Rect].
  Positioned.fromRect({super.key, required Rect rect, required super.child})
    : left = rect.left,
      top = rect.top,
      width = rect.width,
      height = rect.height,
      right = null,
      bottom = null;

  /// Creates a Positioned widget with the given edges filled.
  const Positioned.fill({
    super.key,
    this.left = 0.0,
    this.top = 0.0,
    this.right = 0.0,
    this.bottom = 0.0,
    required super.child,
  }) : width = null,
       height = null;

  /// The distance that the child's left edge should be placed from the left of the stack.
  final double? left;

  /// The distance that the child's top edge should be placed from the top of the stack.
  final double? top;

  /// The distance that the child's right edge should be placed from the right of the stack.
  final double? right;

  /// The distance that the child's bottom edge should be placed from the bottom of the stack.
  final double? bottom;

  /// The child's width.
  final double? width;

  /// The child's height.
  final double? height;

  @override
  void validateLayoutParent(LayoutElement? parent) {
    if (parent?.layoutNode is! StackLayoutNode) {
      throw StateError(
        '$runtimeType requires a Stack ancestor with only component widgets '
        'between them; actual nearest layout ancestor: '
        '${parent?.widget.runtimeType ?? 'none'}.',
      );
    }
  }

  @override
  void applyParentData(LayoutNode layoutNode) {
    if (layoutNode.parentData is! StackParentData) {
      throw StateError('$runtimeType requires Stack-owned StackParentData.');
    }
    final parentData = layoutNode.parentData! as StackParentData;
    var needsLayout = false;

    if (parentData.left != left) {
      parentData.left = left;
      needsLayout = true;
    }
    if (parentData.top != top) {
      parentData.top = top;
      needsLayout = true;
    }
    if (parentData.right != right) {
      parentData.right = right;
      needsLayout = true;
    }
    if (parentData.bottom != bottom) {
      parentData.bottom = bottom;
      needsLayout = true;
    }
    if (parentData.width != width) {
      parentData.width = width;
      needsLayout = true;
    }
    if (parentData.height != height) {
      parentData.height = height;
      needsLayout = true;
    }

    if (needsLayout) {
      final targetParent = layoutNode.parent;
      if (targetParent != null) {
        targetParent.markNeedsLayout();
      }
    }
  }
}

/// A widget that controls where a child of a [Stack] is positioned, resolving
/// horizontal start/end positions according to the ambient [Directionality].
///
/// Produces 0 [NativeNode]s, 0 native wrapper views, and resolves into a standard
/// [Positioned] parent-data widget.
class PositionedDirectional extends StatelessWidget {
  /// Creates a widget that controls where a child of a [Stack] is positioned.
  const PositionedDirectional({
    super.key,
    this.start,
    this.top,
    this.end,
    this.bottom,
    this.width,
    this.height,
    required this.child,
  }) : assert(
         start == null || end == null || width == null,
         'Cannot provide both a width and a start and end position.',
       ),
       assert(
         top == null || bottom == null || height == null,
         'Cannot provide both a height and a top and bottom position.',
       );

  /// The distance that the child's leading edge should be placed from the
  /// leading edge of the stack.
  final double? start;

  /// The distance that the child's top edge should be placed from the top of the stack.
  final double? top;

  /// The distance that the child's trailing edge should be placed from the
  /// trailing edge of the stack.
  final double? end;

  /// The distance that the child's bottom edge should be placed from the bottom of the stack.
  final double? bottom;

  /// The child's width.
  final double? width;

  /// The child's height.
  final double? height;

  /// The widget below this widget in the tree.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final direction = Directionality.of(context);
    final double? left;
    final double? right;
    switch (direction) {
      case TextDirection.rtl:
        left = end;
        right = start;
      case TextDirection.ltr:
        left = start;
        right = end;
    }

    return Positioned(
      key: key,
      left: left,
      top: top,
      right: right,
      bottom: bottom,
      width: width,
      height: height,
      child: child,
    );
  }
}
