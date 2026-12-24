// Internal route-local selection. No inherited controller is attached.
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'indexed_stack.dart';
import 'layout_element.dart';
import 'media_query.dart';
import 'multi_child_layout_widget.dart';
import 'native_control.dart';
import 'navigation/activity.dart';
import 'presentation_root.dart';
import 'scroll_controller.dart';
import 'scroll_view.dart';
import 'text_button.dart' show AppBar, AppBarTitleSize;

typedef StandaloneTabOverlap = ({
  double height,
  double systemBottom,
  NativeNodeId? hostedScroll,
  ({Element scaffold, double obstruction})? modernClearanceOwner,
  bool retainsInactiveClearance,
});

bool supportsLegacyTabAccessoryOverlap(
  ConfiguredButtonMeasurementContext? host,
) =>
    host?.platform == 1 &&
    host?.osMajorVersion == 18 &&
    (host?.navigationBarOptionsVersion ?? 0) >= 13;

/// The Scaffold owns body geometry and any measured footer overlap.
class ScaffoldScrollScope extends InheritedWidget {
  const ScaffoldScrollScope({
    required this.overlap,
    required this.invalidate,
    this.ordinaryScrollInsets = false,
    required super.child,
  });

  final StandaloneTabOverlap? overlap;
  final VoidCallback? invalidate;
  final bool ordinaryScrollInsets;

  static ScaffoldScrollScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ScaffoldScrollScope>();

  @override
  bool updateShouldNotify(ScaffoldScrollScope oldWidget) =>
      overlap != oldWidget.overlap ||
      invalidate != oldWidget.invalidate ||
      ordinaryScrollInsets != oldWidget.ordinaryScrollInsets;
}

bool isVerticalPrimaryScrollCandidate(Element element) {
  final widget = element.widget;
  return widget is NativelyPrimaryScroll && widget.vertical && widget.candidate;
}

NativeNodeId? standalonePrimaryScrollId(
  Element body, {
  bool requireAutomaticInsets = false,
}) {
  NativeNodeId? scrollIn(Element element) {
    if (!element.isActive) return null;
    if (element is NativeControlElement) {
      if (element.isPresentationRoot) return null;
      final type = element.viewType.value;
      if (type == 'UIScrollView' || type == 'ScrollView') {
        return element.nativeId;
      }
    }
    NativeNodeId? result;
    element.visitChildren((child) => result ??= scrollIn(child));
    return result;
  }

  NativeNodeId? scan(Element element) {
    if (!element.isActive || !isActiveIndexedStackChild(element)) return null;
    if (element is NativeControlElement && element.isPresentationRoot) {
      return null;
    }
    if (element is _PrimaryScrollElement) {
      // A replacement can be nominated before its first local layout records
      // the inset policy. Use the mounted route to check that policy.
      return !(element.widget as NativelyPrimaryScroll).groupedTable &&
              isVerticalPrimaryScrollCandidate(element) &&
              (!requireAutomaticInsets || element._isAutomatic())
          ? scrollIn(element)
          : null;
    }
    NativeNodeId? result;
    element.visitChildren((child) => result ??= scan(child));
    return result;
  }

  return scan(body);
}

IOSContentInsetAdjustmentBehavior? effectiveInsetAdjustment(
  BuildContext context,
  IOSContentInsetAdjustmentBehavior? request,
) {
  if (request == null) return null;

  for (
    Element? node = context is Element ? context : null;
    node != null;
    node = node.parent
  ) {
    if (node is NativeControlRootElement) {
      return node.supportsIOSContentInsetAdjustmentBehavior &&
              node.measurementContext?.platform == 1
          ? request
          : null;
    }
  }
  return null;
}

void validateNativelyPrimary(bool? primary, ScrollController? controller) {
  if (primary == true && controller != null) {
    throw ArgumentError('primary: true cannot be combined with a controller.');
  }
}

/// Internal composition boundary; not exported as application API.
class NativelyPrimaryScroll extends MultiChildLayoutWidget {
  const NativelyPrimaryScroll({
    required this.candidate,
    required this.vertical,
    required this.content,
    this.groupedTable = false,
    this.supportsGroupedAppBar = false,
  });

  final bool candidate;
  final bool vertical;
  final Widget content;
  final bool groupedTable;
  final bool supportsGroupedAppBar;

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
    required this.standaloneBottomPadding,
    this.ordinarySafeArea,
    this.editorAutomatic = false,
    this.groupedRouteContent = false,
    this.retainsOrdinaryViewport = false,
    this.materialSheet = false,
    required super.child,
  });

  final bool automatic;
  final double standaloneBottomPadding;
  final EdgeInsets? ordinarySafeArea;
  final bool editorAutomatic;
  final bool groupedRouteContent;
  final bool retainsOrdinaryViewport;
  final bool materialSheet;

  static bool automaticOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<NativelyPrimaryScrollScope>()
          ?.automatic ??
      false;

  static bool contentScrollOf(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<NativelyPrimaryScrollScope>();
    return scope != null && (scope.automatic || scope.materialSheet);
  }

  static NativelyPrimaryScrollScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<NativelyPrimaryScrollScope>();

  static double standaloneBottomPaddingOf(BuildContext context) =>
      of(context)?.standaloneBottomPadding ?? 0;

  EdgeInsets get additionalPadding {
    final safeArea = ordinarySafeArea ?? EdgeInsets.zero;
    return safeArea.copyWith(bottom: safeArea.bottom + standaloneBottomPadding);
  }

  MediaQueryData contentMedia(
    MediaQueryData media, {
    IOSContentInsetAdjustmentBehavior? adjustment,
  }) {
    if (automatic) {
      // With no UIKit adjustment the descendants still own safe-area padding.
      if (adjustment == IOSContentInsetAdjustmentBehavior.never) return media;
      return media.removePadding(removeTop: true, removeBottom: true);
    }
    return ordinarySafeArea != null
        ? media.removePadding(
            removeLeft: true,
            removeTop: true,
            removeRight: true,
            removeBottom: true,
          )
        : media;
  }

  @override
  bool updateShouldNotify(NativelyPrimaryScrollScope oldWidget) =>
      automatic != oldWidget.automatic ||
      standaloneBottomPadding != oldWidget.standaloneBottomPadding ||
      ordinarySafeArea != oldWidget.ordinarySafeArea ||
      editorAutomatic != oldWidget.editorAutomatic ||
      retainsOrdinaryViewport != oldWidget.retainsOrdinaryViewport ||
      groupedRouteContent != oldWidget.groupedRouteContent ||
      materialSheet != oldWidget.materialSheet;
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
  bool indexedBranchChanged = false,
}) {
  final boundary = nativelyPrimaryScrollBoundary(source);
  if (boundary == null || !boundary.isActive) return;
  if (source.isActive) {
    final scope = source
        .getElementForInheritedWidgetOfExactType<ScaffoldScrollScope>();
    (scope?.widget as ScaffoldScrollScope?)?.invalidate?.call();
  }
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
      // Switching branches can change the Scaffold's top edge even when
      // the compact bars report the same size on both tabs.
      if (indexedBranchChanged) element._bodyGeometryInvalidator?.call();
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

Element? managedPrimaryScrollIn(Element body) {
  final boundary = nativelyPrimaryScrollBoundary(body);
  if (boundary == null) return null;
  final first = _routeScrollSelection(boundary).first;
  return first?.isActiveDescendantOf(body) == true ? first : null;
}

({
  _PrimaryScrollElement? first,
  _PrimaryScrollElement? firstVertical,
  bool managedBar,
  bool largeTitle,
  List<_PrimaryScrollElement> scrolls,
})
_routeScrollSelection(Element boundary) {
  _PrimaryScrollElement? first;
  _PrimaryScrollElement? firstVertical;
  var managedBar = false;
  var largeTitle = false;
  var barHasSearch = false;
  final grouped = <_PrimaryScrollElement>[];
  var scrollDepth = 0;
  final scrolls = <_PrimaryScrollElement>[];
  void visit(Element element) {
    if (!element.isActive || !isActiveIndexedStackChild(element)) return;
    if (element is NativeControlElement && element.isPresentationRoot) return;
    if (isManagedAppBarElement(element)) {
      managedBar = true;
      final bar = element.widget as AppBar;
      barHasSearch = barHasSearch || bar.search != null;
      largeTitle = largeTitle || bar.titleSize != AppBarTitleSize.standard;
    }
    if (element is _PrimaryScrollElement) {
      final scroll = element.widget as NativelyPrimaryScroll;
      if (scroll.groupedTable) {
        if (scrollDepth == 0 &&
            scroll.candidate &&
            scroll.supportsGroupedAppBar &&
            element._isDirectOrdinaryGroupedBody(boundary)) {
          grouped.add(element);
        }
        return;
      }
      scrolls.add(element);
      if (scrollDepth == 0 && scroll.candidate) {
        first ??= element;
        if (scroll.vertical) firstVertical ??= element;
      }
      scrollDepth++;
      element.visitChildren(visit);
      scrollDepth--;
      return;
    }
    element.visitChildren(visit);
  }

  boundary.visitChildren(visit);
  if (managedBar &&
      !largeTitle &&
      !barHasSearch &&
      scrolls.isEmpty &&
      grouped.length == 1) {
    first = grouped.single;
  }
  return (
    first: first,
    firstVertical: firstVertical,
    managedBar: managedBar,
    largeTitle: largeTitle,
    scrolls: scrolls,
  );
}

class _PrimaryScrollElement extends MultiChildLayoutElement {
  _PrimaryScrollElement(NativelyPrimaryScroll super.widget);

  NativelyPrimaryScrollScope? _configuration;
  bool _automatic = false;
  bool _materialSheet = false;
  double _standaloneBottomPadding = 0;
  EdgeInsets? _bodySafeArea;
  ({
    ({Element scaffold, double obstruction}) owner,
    BoxConstraints viewport,
    EdgeInsets safeArea,
  })?
  _modernClearance;
  Element? _selectionBoundary;
  bool _nested = false;

  VoidCallback? get _bodyGeometryInvalidator {
    if (!isActive || _nested) return null;
    final scope =
        getElementForInheritedWidgetOfExactType<ScaffoldScrollScope>();
    return (scope?.widget as ScaffoldScrollScope?)?.invalidate;
  }

  @override
  List<Widget> get childConfigurations {
    final content = (widget as NativelyPrimaryScroll).content;
    final previous = _configuration;
    if (previous == null || !identical(previous.child, content)) {
      _configuration = NativelyPrimaryScrollScope(
        automatic: _automatic,
        groupedRouteContent: previous?.groupedRouteContent ?? false,
        retainsOrdinaryViewport: previous?.retainsOrdinaryViewport ?? false,
        materialSheet: _materialSheet,
        standaloneBottomPadding: _standaloneBottomPadding,
        ordinarySafeArea: _bodySafeArea,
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
      _bodyGeometryInvalidator?.call();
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
    final invalidateGeometry = _bodyGeometryInvalidator;
    super.deactivate();
    invalidateGeometry?.call();
    _selectionChanged();
    _selectionBoundary = null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The footer can acquire a new native allocation while this viewport keeps
    // the same constraints. Recompute its trailing padding in that layout.
    layoutNode.markNeedsLayout();
  }

  @override
  void update(covariant NativelyPrimaryScroll newWidget) {
    final previous = widget as NativelyPrimaryScroll;
    final candidateChanged =
        previous.candidate != newWidget.candidate ||
        previous.vertical != newWidget.vertical;
    super.update(newWidget);

    // Candidacy changes selection, not native membership. An ordinary content
    // update does not invalidate other scrolls in the route.
    if (candidateChanged) {
      layoutNode.markNeedsLayout();
      _selectionChanged();
    }
  }

  bool _isAutomatic() => _routeOwnership().automatic;

  bool _isDirectOrdinaryGroupedBody(Element boundary) {
    final activity =
        getElementForInheritedWidgetOfExactType<NavigationActivity>();
    if (activity == null || !activity.isActiveDescendantOf(boundary)) {
      return false;
    }
    final route = activity.widget as NavigationActivity;
    if (route.isTabPage || route.isSheet) return false;

    for (
      var element = parent;
      element != null && element != boundary;
      element = element.parent
    ) {
      if (element.widget is ScaffoldScrollScope) return true;
      if (element is LayoutElement) return false;
    }
    return false;
  }

  ({bool automatic, bool materialSheet}) _routeOwnership() {
    const none = (automatic: false, materialSheet: false);
    final configuration = widget as NativelyPrimaryScroll;
    if (!isIndexedStackBranchVisible(this)) {
      return none;
    }

    Element? boundary = parent;
    while (boundary != null && boundary is! NativeControlRootElement) {
      if (boundary is NativeControlElement && boundary.isPresentationRoot) {
        break;
      }
      boundary = boundary.parent;
    }
    if (boundary == null) return none;
    Element? root = boundary;
    while (root != null && root is! NativeControlRootElement) {
      root = root.parent;
    }
    final measurement = root is NativeControlRootElement
        ? root.measurementContext
        : null;
    final platform = measurement?.platform;
    if (platform != 1 && platform != 2) {
      return none;
    }

    final activity =
        getElementForInheritedWidgetOfExactType<NavigationActivity>();
    final searchResults =
        platform == 1 &&
        boundary.widget is NativePresentationRoot &&
        (boundary.widget as NativePresentationRoot).ownsSearchScrollEdges;
    final materialSheet =
        platform == 2 &&
        boundary.widget is NativePresentationRoot &&
        (boundary.widget as NativePresentationRoot).ownsMaterialSheetScroll;
    final tabPage =
        platform == 1 &&
        (measurement?.osMajorVersion ?? 0) >= 26 &&
        activity != null &&
        activity.isActiveDescendantOf(boundary) &&
        (activity.widget as NavigationActivity).isTabPage;
    final (:first, :firstVertical, :managedBar, :largeTitle, :scrolls) =
        _routeScrollSelection(boundary);
    if (configuration.groupedTable) {
      return (automatic: identical(first, this), materialSheet: false);
    }
    if (largeTitle &&
        (scrolls.length != 1 ||
            !(scrolls.single.widget as NativelyPrimaryScroll).candidate)) {
      throw UnsupportedError(
        'Medium/large AppBar titles require one vertical primary scroll '
        'view or a non-scrolling body. Nested, horizontal and competing '
        'scroll views are not admitted.',
      );
    }
    if (!configuration.candidate) return none;
    // Standard chrome retains the existing outermost-candidate policy.
    for (
      Element? ancestor = parent;
      ancestor != null && !identical(ancestor, boundary);
      ancestor = ancestor.parent
    ) {
      if (ancestor is _PrimaryScrollElement) return none;
    }
    return (
      automatic: managedBar
          ? identical(first, this)
          : (tabPage || searchResults) && identical(firstVertical, this),
      materialSheet: materialSheet && identical(firstVertical, this),
    );
  }

  void _configure() {
    final next = widget as NativelyPrimaryScroll;
    final (automatic: routeAutomatic, materialSheet: materialSheet) =
        _routeOwnership();
    final visible = isIndexedStackBranchVisible(this);
    final scope = ScaffoldScrollScope.of(this);
    final overlap =
        !_nested &&
            (visible ||
                _standaloneBottomPadding > 0 ||
                (next.groupedTable && _modernClearance != null)) &&
            isVerticalPrimaryScrollCandidate(this)
        ? scope?.overlap
        : null;
    final hostedScroll = overlap?.hostedScroll;
    final hosted =
        routeAutomatic &&
        hostedScroll != null &&
        hostedScroll == standalonePrimaryScrollId(this);
    final clearanceOwner = overlap?.modernClearanceOwner;
    final groupedInsets =
        next.groupedTable &&
        clearanceOwner != null &&
        scope?.ordinaryScrollInsets == true;
    final paddingFromOverlap = overlap == null
        ? 0.0
        : (overlap.height -
                  (routeAutomatic || groupedInsets
                      ? overlap.systemBottom
                      : 0.0))
              .clamp(0.0, overlap.height);
    final residual = MediaQuery.maybeOf(this)?.padding ?? EdgeInsets.zero;
    final clearance =
        (next.groupedTable ? groupedInsets : !routeAutomatic) &&
            clearanceOwner != null
        ? (
            owner: clearanceOwner,
            viewport: layoutNode.constraints!,
            safeArea: residual.copyWith(bottom: 0),
          )
        : null;
    final previous = _modernClearance;
    final retainModernClearance =
        !visible &&
        clearance != null &&
        previous != null &&
        clearance.owner == previous.owner &&
        clearance.viewport == previous.viewport &&
        clearance.safeArea.left == previous.safeArea.left &&
        clearance.safeArea.right == previous.safeArea.right &&
        _standaloneBottomPadding == paddingFromOverlap;
    final modernClearance = visible
        ? clearance
        : retainModernClearance
        ? previous
        : null;
    final automatic =
        routeAutomatic || (groupedInsets && modernClearance != null);
    final ordinaryScroll =
        !_nested && !automatic && scope?.ordinaryScrollInsets == true;
    final bodySafeArea = automatic
        ? null
        : modernClearance?.safeArea ??
              (ordinaryScroll ? (visible ? residual : _bodySafeArea) : null);
    var padding = 0.0;
    if (overlap != null && !hosted) {
      if (visible) {
        padding = paddingFromOverlap;
      } else if (retainModernClearance ||
          (overlap.retainsInactiveClearance &&
              _standaloneBottomPadding == overlap.height)) {
        // Both branches still share the extended viewport. Removing the
        // resting padding here would clamp the hidden scroll's endpoint.
        padding = _standaloneBottomPadding;
      }
    }

    // A hidden branch relinquishes the route edge while keeping its mounted
    // viewport. Replacing that viewport would discard its native scroll offset.
    final retainsOrdinaryViewport =
        !visible &&
        (_automatic ||
            _standaloneBottomPadding > 0 ||
            (_configuration?.retainsOrdinaryViewport ?? false));
    final groupedRouteContent = next.groupedTable && routeAutomatic;
    if ((_configuration?.retainsOrdinaryViewport ?? false) ==
            retainsOrdinaryViewport &&
        _automatic == automatic &&
        (_configuration?.groupedRouteContent ?? false) == groupedRouteContent &&
        _materialSheet == materialSheet &&
        _standaloneBottomPadding == padding &&
        _bodySafeArea == bodySafeArea &&
        _modernClearance == modernClearance) {
      return;
    }

    final currentScheduler = scheduler;
    if (currentScheduler == null) {
      throw StateError(
        'Route scroll configuration requires the framework scheduler.',
      );
    }
    currentScheduler.runLayoutConfiguration(this, () {
      final configuration = NativelyPrimaryScrollScope(
        automatic: automatic,
        groupedRouteContent: groupedRouteContent,
        retainsOrdinaryViewport: retainsOrdinaryViewport,
        materialSheet: materialSheet,
        standaloneBottomPadding: padding,
        ordinarySafeArea: bodySafeArea,
        child: next.content,
      );
      configureChild(0, configuration);
      _configuration = configuration;
      _automatic = automatic;
      _materialSheet = materialSheet;
      _standaloneBottomPadding = padding;
      _bodySafeArea = bodySafeArea;
      _modernClearance = modernClearance;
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
