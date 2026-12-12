import 'package:natively_framework/natively_framework.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'decoration.dart';
import 'layout_element.dart';
import 'multi_child_layout_widget.dart';
import 'native_control.dart';

/// Projects an optional native rectangular clip around ordered layout children.
abstract class RectClippedMultiChildElement extends MultiChildLayoutElement
    with RectClippedElement<MultiChildLayoutWidget> {
  RectClippedMultiChildElement(super.widget);
}

/// Retains an optional native rectangular boundary for a layout element.
mixin RectClippedElement<W extends Widget> on LayoutElement
    implements NativeHostElement {
  NativeNodeId? _nativeId;
  NativeControlRootElement? _root;

  Clip get requestedClip;

  Clip get effectiveClip => requestedClip;

  @override
  NativeNodeId get nativeId => _nativeId!;

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => {
    'clipBehavior': NativeIntValue(nativeClipBehaviorValue(effectiveClip)),
  };

  @override
  Map<String, void Function()> get callbacks => const {};

  @override
  bool get isNativeContainer => requestedClip != Clip.none;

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
    if (isNativeContainer) _registerBoundary();
  }

  @override
  void update(covariant W newWidget) {
    final previous = requestedClip;
    super.update(newWidget);
    final next = requestedClip;
    if (previous == next) return;

    if (next == Clip.none) {
      _unregisterBoundary();
    } else if (previous == Clip.none) {
      _registerBoundary();
    } else {
      markClipChanged();
    }
  }

  /// Keeps the current boundary and queues only the changed clip property.
  void markClipChanged() {
    final id = _nativeId;
    if (id != null) _root!.markPropertyChanged(id);
  }

  @override
  void unmount() {
    _unregisterBoundary();
    super.unmount();
  }

  void _registerBoundary() {
    final root = _root;
    if (root == null) return;
    final id = root.allocateId();
    _nativeId = id;
    root.registerControl(id, this);
  }

  void _unregisterBoundary() {
    final id = _nativeId;
    if (id == null) return;
    _root!.unregisterControl(id);
    _nativeId = null;
  }
}
