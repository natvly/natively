// Internal route-local selection. No inherited controller is attached.
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'indexed_stack.dart';
import 'multi_child_layout_widget.dart';
import 'native_control.dart';
import 'scroll_controller.dart';
import 'text_button.dart' show AppBar, AppBarTitleSize;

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

/// Managed-chrome ownership is a property of the mounted element tree, not of a
/// widget's runtime type: an AppBar extracted into an application widget must
/// classify exactly like a direct one. Scaffold and primary-scroll selection
/// share this test.
bool isManagedAppBarElement(Element element) =>
    element is NativeControlElement &&
    element.control.viewType.value == 'AppBar' &&
    element.hasNativeOwnedGeometry;

/// Whether [element]'s mounted subtree hosts a controller-managed AppBar.
/// Separate presentation roots are not part of this subtree's chrome.
bool hostsManagedAppBar(Element element) {
  var found = false;
  void visit(Element current) {
    if (found) return;
    if (!isActiveIndexedStackChild(current)) return;
    if (current is NativeControlElement && current.isPresentationRoot) return;
    if (isManagedAppBarElement(current)) {
      found = true;
      return;
    }
    current.visitChildren(visit);
  }

  visit(element);
  return found;
}

/// The existing route owner, retained by selection inputs across detachment.
Element? nativelyPrimaryScrollBoundary(Element element) {
  Element? boundary = element;
  while (boundary != null &&
      boundary is! NativeControlRootElement &&
      !(boundary is NativeControlElement && boundary.isPresentationRoot)) {
    boundary = boundary.parent;
  }
  return boundary;
}

/// Selection changes are route-local. Native structure changes (notably lazy
/// entries) do not imply that any selection input changed.
void invalidateNativelyPrimaryScrolls(
  Element source, {
  bool allRoutes = false,
}) {
  final boundary = nativelyPrimaryScrollBoundary(source);
  if (boundary == null || !boundary.isActive) return;
  Element? root = boundary;
  while (root != null && root is! NativeControlRootElement) {
    root = root.parent;
  }
  // Managed AppBars exist on iOS and, inside a collapsing envelope, on
  // Android (ADR-0042 stage 2).
  final platform =
      (root as NativeControlRootElement?)?.measurementContext?.platform;
  if (!allRoutes && platform != 1 && platform != 2) {
    return;
  }

  void visit(Element element) {
    if (!element.isActive) return;
    if (element is NativeControlElement &&
        element.isPresentationRoot &&
        !allRoutes) {
      return;
    }
    if (element is _PrimaryScrollElement) {
      element.layoutNode.markNeedsLayout();
    }
    element.visitChildren(visit);
  }

  boundary.visitChildren(visit);
}

/// Retained branch reordering can change the first route-level candidate.
/// Inspect only the moved branch; nested scrolls cannot displace their owner.
void invalidateNativelyPrimaryScrollOrder(Element branch) {
  if (!branch.isActive ||
      (branch is NativeControlElement && branch.isPresentationRoot)) {
    return;
  }
  if (branch is _PrimaryScrollElement) {
    branch._selectionChanged();
    return;
  }
  branch.visitChildren(invalidateNativelyPrimaryScrollOrder);
}

class _PrimaryScrollElement extends MultiChildLayoutElement {
  _PrimaryScrollElement(NativelyPrimaryScroll super.widget);

  Widget? _configuration;
  bool _automatic = false;
  Element? _selectionBoundary;
  bool _nested = false;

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

  // A nested scroll cannot displace the outer candidate. Its own first layout
  // still validates the large-title restriction, including lazy-mounted items.
  void _selectionChanged() {
    if (!_nested) {
      invalidateNativelyPrimaryScrolls(_selectionBoundary ?? this);
    }
  }

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    _selectionBoundary = nativelyPrimaryScrollBoundary(this);
    for (
      Element? ancestor = parent;
      ancestor != null && !identical(ancestor, _selectionBoundary);
      ancestor = ancestor.parent
    ) {
      if (ancestor is _PrimaryScrollElement) {
        _nested = true;
        break;
      }
    }
    _selectionChanged();
  }

  @override
  void deactivate() {
    super.deactivate();
    _selectionChanged();
    _selectionBoundary = null;
  }

  @override
  void update(covariant NativelyPrimaryScroll newWidget) {
    final candidateChanged =
        (widget as NativelyPrimaryScroll).candidate != newWidget.candidate;
    super.update(newWidget);

    // Candidacy changes selection, not native membership. An ordinary content
    // update does not invalidate other scrolls in the route.
    if (candidateChanged) {
      layoutNode.markNeedsLayout();
      _selectionChanged();
    }
  }

  bool _isAutomatic() {
    if (!isIndexedStackBranchVisible(this)) return false;
    final configuration = widget as NativelyPrimaryScroll;

    Element? boundary = parent;
    while (boundary != null && boundary is! NativeControlRootElement) {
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
    final platform = root is NativeControlRootElement
        ? root.measurementContext?.platform
        : null;
    if (platform != 1 && platform != 2) {
      return false;
    }

    _PrimaryScrollElement? first;
    var managedBar = false;
    var largeTitle = false;
    var scrollDepth = 0;
    final scrolls = <_PrimaryScrollElement>[];
    void visit(Element element) {
      if (!element.isActive || !isActiveIndexedStackChild(element)) return;
      if (element is NativeControlElement && element.isPresentationRoot) return;
      if (isManagedAppBarElement(element)) {
        managedBar = true;
        final bar = element.widget as AppBar;
        largeTitle = largeTitle || bar.titleSize != AppBarTitleSize.standard;
      }
      if (element is _PrimaryScrollElement) {
        scrolls.add(element);
        if (scrollDepth == 0 &&
            (element.widget as NativelyPrimaryScroll).candidate) {
          first ??= element;
        }
        scrollDepth++;
        element.visitChildren(visit);
        scrollDepth--;
        return;
      }
      element.visitChildren(visit);
    }

    boundary.visitChildren(visit);
    if (largeTitle &&
        (scrolls.length != 1 ||
            !(scrolls.single.widget as NativelyPrimaryScroll).candidate)) {
      throw UnsupportedError(
        'Medium/large AppBar titles require one vertical primary scroll '
        'view or a non-scrolling body. Nested, horizontal and competing '
        'scroll views are not admitted.',
      );
    }
    if (!configuration.candidate) return false;
    // Standard chrome retains the existing outermost-candidate policy.
    for (
      Element? ancestor = parent;
      ancestor != null && !identical(ancestor, boundary);
      ancestor = ancestor.parent
    ) {
      if (ancestor is _PrimaryScrollElement) return false;
    }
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
