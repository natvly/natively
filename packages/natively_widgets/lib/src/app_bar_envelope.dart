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

/// Stable Scaffold containment. Only Android collapsing mode projects an MDC
/// envelope; changing that containment does not replace the body Element path.
class AppBarEnvelope extends MultiChildLayoutWidget {
  const AppBarEnvelope({
    required this.enabled,
    required this.child,
    this.topInset = 0,
  });

  final bool enabled;
  final Widget child;
  final double topInset;

  @override
  LayoutNode createLayoutNode() => StackLayoutNode(fit: StackFit.expand);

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
    return [envelope.child];
  }

  @override
  NativeNodeId get nativeId => _nativeId!;

  @override
  NativeViewType get viewType => const NativeViewType('AppBarEnvelope');

  @override
  Map<String, NativeValue> get properties => {
    'appBarTopInset': NativeValue.double((widget as AppBarEnvelope).topInset),
  };

  @override
  Map<String, Function> get callbacks => const {};

  @override
  bool get isNativeContainer => (widget as AppBarEnvelope).enabled;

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
    final previous = widget as AppBarEnvelope;
    final next = newWidget as AppBarEnvelope;
    // Change native containment before reconciling the bar. The retained body
    // stays at the same Element path and is reparented by the normal diff.
    if (previous.enabled != next.enabled && _root != null) {
      if (next.enabled) {
        _nativeId = _root!.allocateId();
        _root!.registerControl(_nativeId!, this);
      } else if (_nativeId != null) {
        _root!.unregisterControl(_nativeId!);
        _nativeId = null;
      }
    }
    super.update(newWidget);
    if (previous.topInset != next.topInset && _nativeId != null) {
      _root!.markPropertyChanged(_nativeId!);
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
