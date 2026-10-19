// Internal route-local selection. No inherited controller is attached.
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'multi_child_layout_widget.dart';
import 'native_control.dart';
import 'scroll_controller.dart';

void validateNativelyPrimary(bool? primary, ScrollController? controller) {
  if (primary == true && controller != null) {
    throw ArgumentError('primary: true cannot be combined with a controller.');
  }
}

/// Internal composition boundary; not exported as application API.
class NativelyPrimaryScroll extends MultiChildLayoutWidget {
  const NativelyPrimaryScroll({required this.candidate, required this.content});

  final bool candidate;
  final Widget content;

  @override
  MultiChildLayoutElement createElement() => _PrimaryScrollElement(this);

  @override
  LayoutNode createLayoutNode() => throw StateError(
    'The scroll Element installs its configuration callback.',
  );

  @override
  void updateLayoutNode(BuildContext context, LayoutNode node) {}
}

class NativelyPrimaryScrollScope extends InheritedWidget {
  const NativelyPrimaryScrollScope({
    required this.automatic,
    required super.child,
  });

  final bool automatic;

  static bool automaticOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<NativelyPrimaryScrollScope>()
          ?.automatic ??
      false;

  @override
  bool updateShouldNotify(NativelyPrimaryScrollScope oldWidget) =>
      automatic != oldWidget.automatic;
}

// Structural invalidation already reaches NativeControlRoot. Use its existing
// tree, not a second scroll registry; lazy descendants are never candidates.
void invalidateNativelyPrimaryScrolls(Element root) {
  void visit(Element element) {
    if (!element.isActive) return;
    if (element is _PrimaryScrollElement) {
      element.layoutNode.markNeedsLayout();
    }
    element.visitChildren(visit);
  }

  root.visitChildren(visit);
}

class _PrimaryScrollElement extends MultiChildLayoutElement {
  _PrimaryScrollElement(NativelyPrimaryScroll super.widget);

  Widget? _configuration;
  bool _automatic = false;

  @override
  List<Widget> get childConfigurations {
    final content = (widget as NativelyPrimaryScroll).content;
    final previous = _configuration;
    if (previous is! NativelyPrimaryScrollScope ||
        !identical(previous.child, content)) {
      _configuration = NativelyPrimaryScrollScope(
        automatic: _automatic,
        child: content,
      );
    }
    return [_configuration!];
  }

  @override
  MultiChildLayoutNode createLayoutNode() =>
      _PrimaryScrollLayoutNode(_configure);

  @override
  void update(covariant NativelyPrimaryScroll newWidget) {
    final candidateChanged =
        (widget as NativelyPrimaryScroll).candidate != newWidget.candidate;
    super.update(newWidget);

    // Selection depends only on candidacy and route structure. Mount/unmount
    // already reports structure; an ordinary content update must stay on the
    // incremental native path rather than forcing full materialization.
    if (candidateChanged) {
      layoutNode.markNeedsLayout();
      markNativeStructureChanged();
    }
  }

  bool _isAutomatic() {
    final configuration = widget as NativelyPrimaryScroll;
    if (!configuration.candidate) return false;

    Element? boundary = parent;
    while (boundary != null && boundary is! NativeControlRootElement) {
      if (boundary is _PrimaryScrollElement) return false;
      if (boundary is NativeControlElement && boundary.isPresentationRoot) {
        break;
      }
      boundary = boundary.parent;
    }
    if (boundary == null) return false;
    Element? root = boundary;
    while (root != null && root is! NativeControlRootElement) {
      root = root.parent;
    }
    if (root is! NativeControlRootElement ||
        root.measurementContext?.platform != 1) {
      return false;
    }

    _PrimaryScrollElement? first;
    var managedBar = false;
    void visit(Element element) {
      if (element is NativeControlElement && element.isPresentationRoot) return;
      if (element is NativeControlElement &&
          element.control.viewType.value == 'AppBar') {
        managedBar = true;
      }
      if (element is _PrimaryScrollElement) {
        if ((element.widget as NativelyPrimaryScroll).candidate) {
          first ??= element;
        }
        return;
      }
      element.visitChildren(visit);
    }

    boundary.visitChildren(visit);
    return managedBar && identical(first, this);
  }

  void _configure() {
    final next = widget as NativelyPrimaryScroll;
    final automatic = _isAutomatic();
    if (_automatic == automatic) return;

    final currentScheduler = scheduler;
    if (currentScheduler == null) {
      throw StateError(
        'Route scroll configuration requires the framework scheduler.',
      );
    }
    currentScheduler.runLayoutConfiguration(this, () {
      final configuration = NativelyPrimaryScrollScope(
        automatic: automatic,
        child: next.content,
      );
      configureChild(0, configuration);
      _configuration = configuration;
      _automatic = automatic;
    });
  }
}

// Pass-through layout with the same bounded configuration operation as Scaffold.
// It establishes inherited media before its current viewport child is laid out.
class _PrimaryScrollLayoutNode extends MultiChildLayoutNode {
  _PrimaryScrollLayoutNode(this.configure);

  final void Function() configure;

  @override
  void performLayout() {
    configure();
    final child = children.single;
    child.layout(constraints!, parentUsesSize: true);
    (child.parentData as BoxParentData).offset = Offset.zero;
    size = child.size;
  }
}
