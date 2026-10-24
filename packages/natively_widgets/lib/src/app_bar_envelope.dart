// ADR-0042 stage 2, amendment C: Android collapsing medium/large AppBar.
//
// Package-internal; not exported. Scaffold emits it on Android when its appBar
// is an AppBar with a medium/large title.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'multi_child_layout_widget.dart';
import 'native_control.dart';

/// MDC 1.13 `m3_appbar_size_compact`: the bar height left when collapsed.
///
/// Owner amendment M2: Dart uses the published token value; the Android host
/// reports loudly if MDC ever allocates a different body height.
const double androidCollapsedAppBarHeight = 64.0;

/// A native MDC envelope (CoordinatorLayout) holding the [appBar] and [body].
///
/// The AppBar has native-owned geometry inside it: Android owns the bar's
/// height and collapse. Dart lays the body out at the envelope height minus
/// the collapsed bar; Android positions it while the bar collapses.
class AppBarEnvelope extends MultiChildLayoutWidget {
  const AppBarEnvelope({required this.appBar, required this.body});

  final Widget appBar;
  final Widget body;

  @override
  LayoutNode createLayoutNode() => _AppBarEnvelopeLayoutNode();

  @override
  void updateLayoutNode(BuildContext context, LayoutNode layoutNode) {}

  @override
  MultiChildLayoutElement createElement() => AppBarEnvelopeElement(this);
}

class AppBarEnvelopeElement extends MultiChildLayoutElement
    implements NativeHostElement {
  AppBarEnvelopeElement(AppBarEnvelope super.widget);

  NativeNodeId? _nativeId;
  NativeControlRootElement? _root;

  @override
  List<Widget> get childConfigurations {
    final envelope = widget as AppBarEnvelope;
    return [envelope.appBar, envelope.body];
  }

  @override
  NativeNodeId get nativeId => _nativeId!;

  @override
  NativeViewType get viewType => const NativeViewType('AppBarEnvelope');

  @override
  Map<String, NativeValue> get properties => const {};

  @override
  Map<String, Function> get callbacks => const {};

  @override
  bool get isNativeContainer => true;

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
    if (_root != null) {
      _nativeId = _root!.allocateId();
      _root!.registerControl(_nativeId!, this);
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

// The AppBar child has no Dart layout node, so the body is the only child.
class _AppBarEnvelopeLayoutNode extends MultiChildLayoutNode {
  @override
  void performLayout() {
    final constraints = this.constraints!;
    if (!constraints.hasBoundedWidth || !constraints.hasBoundedHeight) {
      throw StateError(
        'A collapsing AppBar Scaffold needs bounded constraints; '
        'got $constraints.',
      );
    }
    size = constraints.biggest;
    final body = children.single;
    final bodyHeight = size.height - androidCollapsedAppBarHeight;
    if (bodyHeight < 0) {
      throw StateError(
        'A collapsing AppBar Scaffold needs at least '
        '$androidCollapsedAppBarHeight logical pixels of height; '
        'got ${size.height}.',
      );
    }
    body.layout(BoxConstraints.tight(Size(size.width, bodyHeight)));
    // Android positions the body while collapsing; this is its collapsed slot.
    (body.parentData as BoxParentData).offset = const Offset(
      0,
      androidCollapsedAppBarHeight,
    );
  }
}
