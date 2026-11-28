// ADR-0042 stage 2, amendment C: Android collapsing medium/large AppBar.
//
// Package-internal. Scaffold enables it for an admitted Android collapsing
// AppBar in the top slot.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'multi_child_layout_widget.dart';
import 'native_control.dart';
import 'text_button.dart' show AppBar, AppBarTitleSize;

/// Stable Scaffold containment. Only Android collapsing mode projects an MDC
/// envelope; changing that containment does not replace the body Element path.
class AppBarEnvelope extends MultiChildLayoutWidget {
  const AppBarEnvelope({
    required this.enabled,
    required this.child,
    this.topInset = 0,
    this.resolvesWrappedAppBar = false,
    this.fitContent = false,
  });

  final bool enabled;
  final Widget child;
  final double topInset;
  final bool resolvesWrappedAppBar;
  final bool fitContent;

  StackFit get _stackFit => fitContent ? StackFit.passthrough : StackFit.expand;

  @override
  LayoutNode createLayoutNode() => StackLayoutNode(fit: _stackFit);

  @override
  void updateLayoutNode(BuildContext context, LayoutNode layoutNode) {
    (layoutNode as StackLayoutNode).fit = _stackFit;
  }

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

  bool get resolvesWrappedAppBar =>
      (widget as AppBarEnvelope).resolvesWrappedAppBar;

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

/// Insets consumed by a direct compact Android Scaffold AppBar. The native
/// surface includes these edges while the row and its descendants stay safe.
class ScaffoldAppBarInsets extends InheritedWidget {
  const ScaffoldAppBarInsets({required this.insets, required super.child});

  final EdgeInsets? insets;

  static EdgeInsets? ofDirectChild(Element element) {
    if (element.parent?.widget is! ScaffoldAppBarInsets) return null;
    return element
        .dependOnInheritedWidgetOfExactType<ScaffoldAppBarInsets>()
        ?.insets;
  }

  @override
  bool updateShouldNotify(ScaffoldAppBarInsets oldWidget) =>
      oldWidget.insets != insets;
}

/// Observes the existing mounted top slot through component-only wrappers.
class WrappedAppBarSlot extends StatelessWidget {
  const WrappedAppBarSlot({
    required this.collapsing,
    required this.onResolve,
    required this.child,
  });

  final bool collapsing;
  final void Function(Widget child, bool collapsing) onResolve;
  final Widget child;

  static bool isComponent(Widget widget) =>
      widget is StatelessWidget ||
      widget is StatefulWidget ||
      widget is InheritedWidget;

  static bool owns(Element bar) {
    for (var parent = bar.parent; parent != null; parent = parent.parent) {
      if (parent is _WrappedAppBarSlotElement) return true;
      if (parent is! ComponentElement || !isComponent(parent.widget)) {
        return false;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => child;

  @override
  StatelessElement createElement() => _WrappedAppBarSlotElement(this);
}

class _WrappedAppBarSlotElement extends StatelessElement {
  _WrappedAppBarSlotElement(WrappedAppBarSlot super.widget);

  Element? get _terminalBar {
    var element = child;
    while (element is ComponentElement &&
        WrappedAppBarSlot.isComponent(element.widget)) {
      element = element.child;
    }
    return element != null && element.isActive && element.widget is AppBar
        ? element
        : null;
  }

  @override
  void scopedChildReconciled() {
    final slot = widget as WrappedAppBarSlot;
    final terminal = _terminalBar?.widget as AppBar?;
    slot.onResolve(slot.child, terminal?.titleSize == AppBarTitleSize.large);
  }

  @override
  void update(covariant WrappedAppBarSlot newWidget) {
    final previous = widget as WrappedAppBarSlot;
    super.update(newWidget);
    if (previous.collapsing != newWidget.collapsing) {
      _terminalBar?.markNeedsBuild();
    }
  }
}
