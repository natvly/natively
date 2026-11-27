import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'layout_element.dart';

/// Builds a widget using the constraints provided by its parent.
typedef LayoutWidgetBuilder =
    Widget Function(BuildContext context, BoxConstraints constraints);

/// Builds a single child during layout using the actual incoming constraints.
///
/// The child receives those same constraints, and this widget adopts its size.
/// The builder can read inherited dependencies through its [BuildContext].
class LayoutBuilder extends Widget {
  const LayoutBuilder({super.key, required this.builder});

  final LayoutWidgetBuilder builder;

  /// Whether a compatible configuration change should rerun [builder] when
  /// the layout constraints and inherited dependencies have stayed the same.
  bool updateShouldRebuild(covariant LayoutBuilder oldWidget) => true;

  @override
  Element createElement() => _LayoutBuilderElement(this);
}

class _LayoutBuilderElement extends LayoutElement {
  _LayoutBuilderElement(LayoutBuilder super.widget);

  late final _LayoutBuilderNode _node = _LayoutBuilderNode(_configureChild);
  Element? _child;
  BoxConstraints? _lastBuiltConstraints;
  bool _builderNeedsBuild = true;

  @override
  LayoutNode get layoutNode => _node;

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    attachToLayoutHost();
    super.performRebuild();
  }

  @override
  void update(covariant LayoutBuilder newWidget) {
    final previous = widget as LayoutBuilder;
    super.update(newWidget);
    if (buildFailed) markNeedsBuild();
    if (newWidget.updateShouldRebuild(previous)) _invalidateBuilder();
  }

  @override
  void performRebuild() {
    _invalidateBuilder();
    super.performRebuild();
  }

  @override
  void visitChildren(ElementVisitor visitor) {
    if (_child case final child?) visitor(child);
  }

  @override
  void unmount() {
    detachFromLayoutHost();
    _child = null;
    super.unmount();
  }

  void _invalidateBuilder() {
    _builderNeedsBuild = true;
    _node.markNeedsLayout();
    markNativeGeometryChanged();
  }

  void _configureChild(BoxConstraints constraints) {
    if (!_builderNeedsBuild && _lastBuiltConstraints == constraints) return;
    final currentScheduler = scheduler;
    if (currentScheduler == null) {
      throw StateError('LayoutBuilder requires the framework scheduler.');
    }

    currentScheduler.runLayoutConfiguration(this, () {
      final configuration = widget as LayoutBuilder;
      final built = configuration.builder(this, constraints);
      final previous = _child;
      try {
        _child = updateChild(previous, built, null);
      } catch (_) {
        // An incompatible child can be unmounted before its replacement fails.
        if (_child?.isActive == false) _child = null;
        rethrow;
      }
      if (!identical(previous, _child)) markNativeStructureChanged();
    });
    _lastBuiltConstraints = constraints;
    _builderNeedsBuild = false;
  }
}

class _LayoutBuilderNode extends ProxyLayoutNode {
  _LayoutBuilderNode(this.configure);

  final void Function(BoxConstraints) configure;

  @override
  void performLayout() {
    configure(constraints!);
    super.performLayout();
  }
}
