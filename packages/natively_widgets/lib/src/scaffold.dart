import 'dart:math' as math;

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'align.dart';
import 'app_bar_envelope.dart';
import 'decorated_box.dart';
import 'decoration.dart';
import 'grouped_section_list.dart' show UIKitGroupedSectionList;
import 'indexed_stack.dart';
import 'layout_builder.dart';
import 'layout_element.dart';
import 'media_query.dart';
import 'multi_child_layout_widget.dart';
import 'native_control.dart';
import 'native_theme.dart';
import 'navigation/activity.dart';
import 'navigation/navigation_shell.dart';
import 'padding.dart';
import 'presentation_root.dart' show reportSheetScaffoldSurface;
import 'primary_scroll.dart';
import 'safe_area.dart';
import 'sized_box.dart';
import 'stack.dart';
import 'text_button.dart';
import 'text_field.dart';

/// Optional finite screen composition with generic application-widget bars.
///
/// Static content receives remaining safe-area padding through MediaQuery. Bottom
/// keyboard exclusion defaults to enabled for the body/action pocket. The bottom bar stays at the
/// local bottom when covered by the keyboard. Bars are generic widgets.
class Scaffold extends StatelessWidget {
  const Scaffold({
    super.key,
    this.body,
    this.appBar,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.backgroundColor,
    this.resizeToAvoidBottomInset,
    this.extendBodyBehindAppBar = false,
    this.extendBody = false,
  });

  /// Main content. Null leaves the body empty. Ordinary static content is
  /// inset by the residual system safe area. An eligible primary scroll uses
  /// content insets and keeps its viewport. Explicit extension and sheet
  /// bodies preserve their presentation-specific bounds.
  final Widget? body;

  /// Top content, measured as an ordinary widget or hosted as a native [AppBar].
  /// In a paired NavigationShell, this slot is above the active branch and
  /// stays mounted when tabs change. Each branch can have its own [AppBar].
  /// Null reserves no bar. Android medium/large AppBars use native collapse
  /// and reject bottom bars, floating actions, behind-bar extension and sheets.
  final Widget? appBar;

  /// Bottom content. Null reserves no bottom bar; a standalone [NavigationBar]
  /// does not own or switch [body]. Pair it with NavigationShell only when the
  /// shell should retain each branch's navigation stack.
  final Widget? bottomNavigationBar;

  /// Generic content placed at the body's trailing-bottom edge, with 16 logical
  /// pixels beyond residual safe padding. Does not reserve body content space
  /// or add an implicit animation. A null value creates no native action view.
  final Widget? floatingActionButton;

  /// Explicit surface color, otherwise the nearest Theme background or scheme
  /// surface. Without a token the native default remains in effect.
  final Color? backgroundColor;

  /// Whether the body and floating-action pocket avoid keyboard obstruction.
  /// Null means true. The bottom bar remains at the local bottom and can be
  /// covered by the keyboard. A paired native shell owns its keyboard geometry.
  final bool? resizeToAvoidBottomInset;

  /// Extends the body beneath a present appBar. With a generic bar, body media
  /// includes its measured occupied height. With a managed iOS AppBar on an
  /// ordinary page, the body starts at the local top and keeps the residual
  /// UIKit top padding for explicit consumers. A managed primary scroll keeps
  /// its full viewport and uses UIKit's automatic insets. On iOS 27.0.x and
  /// 27.2.1, a pushed large-title page above a barless page uses a below-bar
  /// viewport for the default value so UIKit can keep the title visible during
  /// Back.
  final bool extendBodyBehindAppBar;

  /// Extends the body beneath a present bottom bar when the effective keyboard
  /// obstruction does not exceed its measured height. Body media includes that
  /// height as bottom padding; the floating action retains its original pocket.
  final bool extendBody;

  @override
  StatelessElement createElement() => _ScaffoldElement(this);

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.maybeOf(context);
    final pairedShell = pairNavigationShell(context, body, bottomNavigationBar);
    if (pairedShell != null &&
        (floatingActionButton != null ||
            extendBodyBehindAppBar ||
            extendBody)) {
      throw UnsupportedError(
        'A paired navigation shell does not support outer Scaffold floating '
        'actions or explicit body extension.',
      );
    }
    final resize =
        (resizeToAvoidBottomInset ?? true) && pairedShell?.ownsKeyboard != true;
    final color = backgroundColor ?? themedPageSurfaceOf(context);
    final sheetSurface =
        NavigationActivity.isSheetOf(context) &&
        context is Element &&
        reportSheetScaffoldSurface(context, color);

    final bar = appBar;
    final host = _measurementContext(context);
    final android = host?.platform == 2;
    final wrappedOwner =
        android &&
            (host?.staticAppBarMeasurementVersion ?? 0) >= 2 &&
            bar != null &&
            WrappedAppBarSlot.isComponent(bar) &&
            context is _ScaffoldElement &&
            isInsideIndexedStack(context)
        ? context
        : null;
    final collapsing = switch (bar) {
      AppBar() => android && bar.titleSize != AppBarTitleSize.standard,
      Widget() => wrappedOwner?.wrappedBarCollapses(bar) ?? false,
      null => false,
    };
    if (collapsing) {
      final unsupported = <String>[
        if (bottomNavigationBar != null) 'bottomNavigationBar',
        if (floatingActionButton != null) 'floatingActionButton',
        if (extendBodyBehindAppBar) 'extendBodyBehindAppBar',
        if (NavigationActivity.isSheetOf(context)) 'presentation in a sheet',
      ];
      if (unsupported.isNotEmpty) {
        throw UnsupportedError(
          'An Android medium/large AppBar collapses natively and does not yet '
          'admit: ${unsupported.join(', ')}. Use AppBarTitleSize.standard, or '
          'remove these until they are verified (ADR-0042 stage 2).',
        );
      }
    }

    final fitContent = _usesSheetContentOffer(context);
    Widget column = AppBarEnvelope(
      enabled: collapsing,
      topInset: media?.padding.top ?? 0,
      resolvesWrappedAppBar: wrappedOwner != null,
      fitContent: fitContent,

      child: _ScaffoldSlots(
        collapsing: collapsing,
        fitContent: fitContent,
        media: media,
        resize: resize,
        body: pairedShell?.body ?? body,
        appBar: appBar,
        wrappedOwner: wrappedOwner,
        bottomNavigationBar: pairedShell == null ? bottomNavigationBar : null,
        floatingActionButton: floatingActionButton,
        extendBodyBehindAppBar: extendBodyBehindAppBar,
        extendBody: extendBody,
        ordinarySafeArea:
            (host?.platform == 1 || android) &&
            (!extendBody || bottomNavigationBar == null) &&
            (!extendBodyBehindAppBar || appBar == null) &&
            !NavigationActivity.isSheetOf(context),
        belowBarPrimaryScroll:
            context
                .dependOnInheritedWidgetOfExactType<NavigationActivity>()
                ?.belowBarPrimaryScroll ??
            false,
      ),
    );
    if (media != null) {
      column = MediaQuery(data: media, child: column);
    }

    // Retain both ancestors across keyboard/resize updates. The measured slots
    // use full incoming constraints; only the body/action pocket excludes IME.
    return DecoratedBox(
      decoration: BoxDecoration(color: sheetSurface ? null : color),
      child: Padding(
        padding: EdgeInsets.only(
          bottom: collapsing && resize ? media?.viewInsets.bottom ?? 0 : 0,
        ),

        child: ScaffoldSurfaceScope(
          explicitColor:
              backgroundColor ??
              ScaffoldSurfaceScope.maybeOf(context)?.explicitColor,
          paintedColor: color,

          child: column,
        ),
      ),
    );
  }

  static ConfiguredButtonMeasurementContext? _measurementContext(
    BuildContext context,
  ) {
    Element? element = context as Element;
    while (element != null && element is! NativeControlRootElement) {
      element = element.parent;
    }
    return (element as NativeControlRootElement?)?.measurementContext;
  }

  static bool _usesSheetContentOffer(BuildContext context) {
    final activity = context
        .dependOnInheritedWidgetOfExactType<NavigationActivity>();
    if (activity?.fitsScaffoldContent != true) return false;

    Element? ancestor = (context as Element).parent;
    while (ancestor != null && !identical(ancestor.widget, activity)) {
      if (ancestor.widget is Scaffold) return false;
      ancestor = ancestor.parent;
    }
    return ancestor != null;
  }
}

class _ScaffoldElement extends StatelessElement {
  _ScaffoldElement(Scaffold super.widget);

  @override
  void deactivate() {
    reportSheetScaffoldSurface(this, null);
    super.deactivate();
  }

  Widget? _reportedBar;
  bool _wrappedCollapsing = false;
  bool _buildingSlots = false;
  bool _modeChanged = false;

  bool wrappedBarCollapses(Widget bar) {
    final previous = _reportedBar;
    return _wrappedCollapsing &&
        previous != null &&
        Widget.canUpdate(previous, bar);
  }

  @override
  void performRebuild() {
    _buildingSlots = true;
    _modeChanged = false;
    try {
      super.performRebuild();
      if (_modeChanged) {
        // The slot now has a mounted terminal. Update the envelope in the
        // same build before it can publish either role to the native tree.
        _modeChanged = false;
        super.performRebuild();
        if (_modeChanged) {
          throw StateError('Scaffold AppBar ownership did not settle.');
        }
      }
    } finally {
      _buildingSlots = false;
    }
  }

  void resolveWrappedBar(Widget bar, bool collapsing) {
    if (!identical((widget as Scaffold).appBar, bar)) return;

    final previousMode = wrappedBarCollapses(bar);
    _reportedBar = bar;
    _wrappedCollapsing = collapsing;
    if (previousMode == collapsing) return;

    if (_buildingSlots) {
      _modeChanged = true;
    } else {
      markNeedsBuild();
    }
  }
}

/// Applies the paired pane's independent clearance at its existing body outlet.
class PairedLegacyAccessoryBody extends StatelessWidget {
  const PairedLegacyAccessoryBody({
    required this.clearance,
    required this.child,
  });

  final double clearance;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return _ScaffoldSlots(
      media: MediaQuery.maybeOf(context),
      collapsing: false,
      resize: false,
      extendBodyBehindAppBar: false,
      extendBody: false,
      pairedAccessoryClearance: clearance,

      body: child,
      appBar: null,
      bottomNavigationBar: null,
      floatingActionButton: null,
    );
  }
}

// Stable logical slots are body, top, bottom. Native projection paints bar
// leaves after body/action leaves; only real bar bounds intercept interaction.
class _ScaffoldSlots extends MultiChildLayoutWidget {
  const _ScaffoldSlots({
    required this.media,
    required this.collapsing,
    this.fitContent = false,
    required this.resize,
    required this.body,
    required this.appBar,
    this.wrappedOwner,
    required this.bottomNavigationBar,
    required this.floatingActionButton,
    required this.extendBodyBehindAppBar,
    required this.extendBody,
    this.belowBarPrimaryScroll = false,
    this.pairedAccessoryClearance = 0,
    this.ordinarySafeArea = false,
  });

  final MediaQueryData? media;
  final bool collapsing;
  final bool fitContent;
  final bool resize;
  final Widget? body;
  final Widget? appBar;
  final _ScaffoldElement? wrappedOwner;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final bool extendBodyBehindAppBar;
  final bool extendBody;
  final bool belowBarPrimaryScroll;
  final double pairedAccessoryClearance;
  final bool ordinarySafeArea;

  @override
  MultiChildLayoutElement createElement() => _ScaffoldSlotsElement(this);

  @override
  LayoutNode createLayoutNode() =>
      throw StateError('Scaffold Element installs the measured callback.');

  @override
  void updateLayoutNode(BuildContext context, LayoutNode layoutNode) {}
}

class _ScaffoldSlotsElement extends MultiChildLayoutElement {
  _ScaffoldSlotsElement(_ScaffoldSlots super.widget);

  double? _nativeTabTop;
  EdgeInsets? _nativeTabObstruction;
  Size? _obstructionViewport;
  EdgeInsets _appliedTabObstruction = EdgeInsets.zero;
  NativeNodeId? _scrollObservedByBar;
  NativeNodeId? _hostableScroll;
  NativeNodeId? _hostedScroll;
  double _legacyAccessoryClearance = 0;
  bool _observesStandaloneScroll = false;
  bool _allowsStandaloneOverlap = false;
  bool _overlapsStandaloneBar = false;
  double _managedBodyTop = 0;
  ({
    Element scroll,
    ({Element scaffold, double obstruction}) clearanceOwner,
    Size viewport,
  })?
  _retainedGroupedAppBarViewport;

  void _invalidateBodyGeometry() {
    layoutNode.markNeedsLayout();
    // A nested AppBar owns its top edge while its enclosing Scaffold owns
    // the footer. Both must reconsider a loading-to-scroll transition.
    if ((widget as _ScaffoldSlots).bottomNavigationBar == null) {
      final scope =
          getElementForInheritedWidgetOfExactType<ScaffoldScrollScope>();
      (scope?.widget as ScaffoldScrollScope?)?.invalidate?.call();
    }
  }

  bool _checkBodyAfterLayout() {
    final body = children.first;
    // A nested Scaffold may mount the visible scroll during its first layout.
    final scroll = _observesStandaloneScroll
        ? standalonePrimaryScrollId(body)
        : null;
    final hasBodyScroll = _allowsStandaloneOverlap && _hasBodyScroll(body);
    final configuration = widget as _ScaffoldSlots;
    final footer = configuration.bottomNavigationBar;
    final hostable =
        scroll != null &&
            hasBodyScroll &&
            configuration.floatingActionButton == null &&
            footer is NavigationBar &&
            footer.ios?.mode == null &&
            footer.ios?.minimizeBehavior ==
                IOSTabBarMinimizeBehavior.onScrollDown &&
            standalonePrimaryScrollId(body, requireAutomaticInsets: true) ==
                scroll
        ? scroll
        : null;
    final retired = _hostedScroll != null && _hostedScroll != hostable;
    if (retired) _hostedScroll = null;
    if (scroll != _scrollObservedByBar || hostable != _hostableScroll) {
      _scrollObservedByBar = scroll;
      _hostableScroll = hostable;
      invalidateStandaloneNavigationScroll(children.last);
    }
    return retired ||
        _overlapsStandaloneBar != hasBodyScroll ||
        _managedBodyTop != _resolveManagedBodyTop();
  }

  void _hostedScrollChanged(NativeNodeId? scroll) {
    if ((scroll != null && scroll != _hostableScroll) ||
        _hostedScroll == scroll) {
      return;
    }
    _hostedScroll = scroll;
    layoutNode.markNeedsLayout();
    markNativeGeometryChanged();
  }

  bool _hasBodyScroll(Element element) {
    if (!element.isActive || !isActiveIndexedStackChild(element)) return false;
    if (element.widget is NativelyPrimaryScroll) {
      return isVerticalPrimaryScrollCandidate(element);
    }
    if (element is _ScaffoldSlotsElement) {
      final configuration = element.widget as _ScaffoldSlots;
      return configuration.bottomNavigationBar == null &&
          configuration.floatingActionButton == null &&
          _hasBodyScroll(element.children.first);
    }
    final widget = element.widget;
    final scaffoldBodyStack = element.parent?.widget is _ScaffoldBody;
    if (element is LayoutElement &&
        widget is! DecoratedBox &&
        widget is! AppBarEnvelope &&
        widget is! IndexedStack &&
        widget is! LayoutBuilder &&
        widget is! _ScaffoldBodyBoundary &&
        !(widget is Padding &&
            (widget.padding == EdgeInsets.zero ||
                element.parent?.widget is _OrdinaryBodyOutlet)) &&
        widget is! OrdinaryPageBody &&
        !scaffoldBodyStack) {
      return false;
    }
    if (element is NativeControlElement && widget is! DecoratedBox) {
      return false;
    }

    final children = <Element>[];
    element.visitChildren((child) {
      if (isActiveIndexedStackChild(child) &&
          (!scaffoldBodyStack || child.widget is _ScaffoldBodyContent)) {
        children.add(child);
      }
    });
    return children.length == 1 && _hasBodyScroll(children.single);
  }

  void _tabChromeChanged(double? top) {
    if (_nativeTabTop == top) return;
    _nativeTabTop = top;
    layoutNode.markNeedsLayout();
    markNativeGeometryChanged();
  }

  void _legacyAccessoryClearanceChanged(double clearance) {
    if (_legacyAccessoryClearance == clearance) return;
    _legacyAccessoryClearance = clearance;
    layoutNode.markNeedsLayout();
    markNativeGeometryChanged();
  }

  void _tabObstructionChanged(EdgeInsets? edges) {
    final viewport = (widget as _ScaffoldSlots).media?.size;
    if (_nativeTabObstruction == edges && _obstructionViewport == viewport) {
      return;
    }
    _nativeTabObstruction = edges;
    _obstructionViewport = viewport;
    layoutNode.markNeedsLayout();
    markNativeGeometryChanged();
  }

  EdgeInsets _resolveTabObstruction(Size viewport) {
    final edges = _nativeTabObstruction;
    final current = (widget as _ScaffoldSlots).media?.size;
    _appliedTabObstruction =
        edges != null &&
            _obstructionViewport == current &&
            edges.left + edges.right < viewport.width &&
            edges.top + edges.bottom < viewport.height
        ? edges
        : EdgeInsets.zero;
    return _appliedTabObstruction;
  }

  @override
  List<Widget> get childConfigurations {
    final configuration = widget as _ScaffoldSlots;
    final footer = configuration.bottomNavigationBar;
    return [
      _ScaffoldBodyBoundary(collapsing: configuration.collapsing),

      _ScaffoldBar(
        content: configuration.appBar,
        wrappedOwner: configuration.wrappedOwner,
        top: true,
        collapsing: configuration.collapsing,
        topInset: configuration.media?.padding.top ?? 0,
        hasMedia: configuration.media != null,
      ),

      _ScaffoldBar(
        content: footer is NavigationBar
            ? StandaloneNavigationBarProjection(
                key: footer.key,
                bar: footer,
                onNativeTop: _tabChromeChanged,
                onNativeObstruction: _tabObstructionChanged,
                primaryScroll: _standalonePrimaryScroll,
                hostableScroll: _standaloneHostableScroll,
                onHostedScroll: _hostedScrollChanged,
                onLegacyAccessoryClearance: _legacyAccessoryClearanceChanged,
              )
            : footer,
        top: false,
        hasMedia: configuration.media != null,
        preserveBottomViewPadding: !configuration.resize,
      ),
    ];
  }

  @override
  MultiChildLayoutNode createLayoutNode() => MultiChildLayoutNode.measuredSlots(
    configureBody: _configureBody,
    fitContent: () => (widget as _ScaffoldSlots).fitContent,
    bodyOverlapChanged: _checkBodyAfterLayout,
    topObstruction: _topObstruction,
    bottomObstruction: _bottomObstruction,
    tabObstruction: _resolveTabObstruction,
  );

  double _topObstruction() {
    _managedBodyTop = _resolveManagedBodyTop();
    return math.max(_nativeTabTop ?? 0, _managedBodyTop);
  }

  ConfiguredButtonMeasurementContext? get _host {
    Element? ancestor = this;
    while (ancestor != null && ancestor is! NativeControlRootElement) {
      ancestor = ancestor.parent;
    }
    return (ancestor as NativeControlRootElement?)?.measurementContext;
  }

  bool get _hasManagedAppBar =>
      (widget as _ScaffoldSlots).appBar != null &&
      _host?.platform == 1 &&
      hostsManagedAppBar(children.elementAt(1));

  bool get _usesManagedBodyTop {
    final configuration = widget as _ScaffoldSlots;
    final activity = getInheritedWidgetOfExactType<NavigationActivity>();
    return !configuration.extendBodyBehindAppBar &&
        (activity?.isSheet != true || configuration.fitContent) &&
        _hasManagedAppBar;
  }

  bool get _usesManagedBodyEditor {
    final configuration = widget as _ScaffoldSlots;
    final editor = configuration.body;
    return editor is TextField &&
        editor.maxLines == null &&
        editor.decoration?.suffixIcon == null &&
        !configuration.extendBodyBehindAppBar &&
        _hasManagedAppBar &&
        _host?.supportsAppBarContentEditor == true;
  }

  double _resolveManagedBodyTop() {
    final configuration = widget as _ScaffoldSlots;
    final padding = configuration.media?.padding.top ?? 0.0;
    if (!_usesManagedBodyTop || _usesManagedBodyEditor) {
      _retainedGroupedAppBarViewport = null;
      return 0;
    }
    if (configuration.belowBarPrimaryScroll) {
      _retainedGroupedAppBarViewport = null;
      return padding;
    }

    final viewport = configuration.media?.size;
    final clearanceOwner = ScaffoldScrollScope.of(
      this,
    )?.overlap?.modernClearanceOwner;
    final retained = _retainedGroupedAppBarViewport;
    final body = children.first;
    if (isIndexedStackBranchVisible(this)) {
      final primary = managedPrimaryScrollIn(body);
      final scroll = primary?.widget as NativelyPrimaryScroll?;
      _retainedGroupedAppBarViewport =
          primary != null &&
              scroll!.groupedTable &&
              clearanceOwner != null &&
              viewport != null
          ? (
              scroll: primary,
              clearanceOwner: clearanceOwner,
              viewport: viewport,
            )
          : null;
      return primary == null ? padding : 0;
    }

    // The measured top obstruction belongs to the visible branch's AppBar.
    // Keep the inactive grouped scroll's own established viewport.
    if (retained != null &&
        retained.clearanceOwner == clearanceOwner &&
        retained.viewport == viewport &&
        retained.scroll.isActive &&
        retained.scroll.isActiveDescendantOf(body) &&
        isVerticalPrimaryScrollCandidate(retained.scroll) &&
        (retained.scroll.widget as NativelyPrimaryScroll)
            .supportsGroupedAppBar) {
      return 0;
    }
    _retainedGroupedAppBarViewport = null;
    return padding;
  }

  double _bottomObstruction() {
    final configuration = widget as _ScaffoldSlots;
    final keyboard = configuration.resize && !configuration.collapsing
        ? configuration.media?.viewInsets.bottom ?? 0
        : 0.0;
    return math.max(keyboard, _pairedAccessoryReservation(configuration));
  }

  double _pairedAccessoryReservation(_ScaffoldSlots configuration) {
    // The route owns keyboard avoidance. Reserve only the part of the
    // accessory that the keyboard does not already cover.
    final keyboard = configuration.media?.viewInsets.bottom ?? 0.0;
    return math.max(0.0, configuration.pairedAccessoryClearance - keyboard);
  }

  @override
  void update(covariant _ScaffoldSlots newWidget) {
    final previous = widget as _ScaffoldSlots;
    if (_nativeTabObstruction != null &&
        (newWidget.bottomNavigationBar is! NavigationBar ||
            (newWidget.bottomNavigationBar as NavigationBar).ios?.mode ==
                null)) {
      _tabObstructionChanged(null);
    }
    if (_nativeTabTop != null &&
        !usesStandaloneNavigationController(
          this,
          newWidget.bottomNavigationBar,
        )) {
      _tabChromeChanged(null);
    }
    if (_legacyAccessoryClearance > 0 &&
        !usesLegacyStandaloneAccessoryUnderlap(
          this,
          newWidget.bottomNavigationBar,
        )) {
      _legacyAccessoryClearanceChanged(0);
    }

    if (previous.media != newWidget.media ||
        previous.collapsing != newWidget.collapsing ||
        previous.fitContent != newWidget.fitContent ||
        previous.resize != newWidget.resize ||
        !identical(previous.body, newWidget.body) ||
        !identical(
          previous.floatingActionButton,
          newWidget.floatingActionButton,
        ) ||
        previous.extendBodyBehindAppBar != newWidget.extendBodyBehindAppBar ||
        previous.extendBody != newWidget.extendBody ||
        previous.ordinarySafeArea != newWidget.ordinarySafeArea ||
        previous.belowBarPrimaryScroll != newWidget.belowBarPrimaryScroll ||
        previous.pairedAccessoryClearance !=
            newWidget.pairedAccessoryClearance ||
        (previous.appBar == null) != (newWidget.appBar == null) ||
        (previous.bottomNavigationBar == null) !=
            (newWidget.bottomNavigationBar == null)) {
      layoutNode.markNeedsLayout();
    }
    super.update(newWidget);
  }

  NativeNodeId? _standalonePrimaryScroll() => _scrollObservedByBar;
  NativeNodeId? _standaloneHostableScroll() => _hostableScroll;

  (bool, double) _configureBody(
    double topHeight,
    double bottomHeight,
    double height,
    double obstruction,
    double contentBottom,
  ) {
    final configuration = widget as _ScaffoldSlots;
    final managedAppBar = _hasManagedAppBar;
    final extended =
        !managedAppBar &&
        // Only an obstruction at the top competes with AppBar underlap.
        (_nativeTabTop ?? 0) == 0 &&
        _appliedTabObstruction.top == 0 &&
        configuration.extendBodyBehindAppBar &&
        configuration.appBar != null;
    final explicitBottomExtension =
        configuration.extendBody &&
        configuration.bottomNavigationBar != null &&
        obstruction <= bottomHeight;
    final footer = configuration.bottomNavigationBar;
    final legacyStandalone =
        _legacyAccessoryClearance > 0 &&
        usesLegacyStandaloneAccessoryUnderlap(this, footer);
    final legacyPaired = configuration.pairedAccessoryClearance > 0;
    final legacyUnderlap = legacyStandalone || legacyPaired;
    final accessoryHeight = legacyPaired
        ? configuration.pairedAccessoryClearance
        : _legacyAccessoryClearance;
    final standaloneBar =
        !configuration.extendBody &&
        _nativeTabTop == null &&
        _appliedTabObstruction == EdgeInsets.zero &&
        (legacyUnderlap || usesStandaloneFloatingNavigationBar(this, footer));
    _observesStandaloneScroll =
        footer is NavigationBar &&
        footer.ios?.minimizeBehavior != null &&
        usesStandaloneNavigationController(this, footer);
    _allowsStandaloneOverlap =
        standaloneBar &&
        (legacyPaired
            ? (configuration.media?.viewInsets.bottom ?? 0) == 0
            : bottomHeight > 0 &&
                  obstruction <=
                      (legacyStandalone
                          ? bottomHeight - accessoryHeight
                          : bottomHeight));
    _overlapsStandaloneBar =
        _allowsStandaloneOverlap && _hasBodyScroll(children.first);
    final bottomExtension = _overlapsStandaloneBar && legacyUnderlap
        ? math.min(accessoryHeight, height - contentBottom)
        : (explicitBottomExtension || _overlapsStandaloneBar
              ? height - contentBottom
              : 0.0);
    final overlap = _overlapsStandaloneBar
        ? (
            height: legacyUnderlap ? bottomExtension : bottomHeight,
            systemBottom: legacyUnderlap
                ? 0.0
                : configuration.media?.viewPadding.bottom ?? 0.0,
            hostedScroll: _hostedScroll,
            modernClearanceOwner: legacyUnderlap
                ? null
                : (scaffold: this, obstruction: obstruction),
            retainsInactiveClearance: legacyStandalone,
          )
        : null;
    var residual = configuration.media?.removePadding(
      removeTop:
          _nativeTabTop != null ||
          _managedBodyTop > 0 ||
          (configuration.appBar != null && !managedAppBar),
      removeBottom: configuration.bottomNavigationBar != null,
    );
    if (configuration.resize) {
      residual = residual?.removeViewInsets(removeBottom: true);
    }
    final tab = _appliedTabObstruction;
    if (residual != null && tab != EdgeInsets.zero) {
      EdgeInsets remaining(EdgeInsets insets) => insets.copyWith(
        left: math.max(0.0, insets.left - tab.left),
        top: math.max(0.0, insets.top - tab.top),
        right: math.max(0.0, insets.right - tab.right),
      );
      residual = residual.copyWith(
        padding: remaining(residual.padding),
        viewPadding: remaining(residual.viewPadding),
      );
    }
    if (extended && residual != null) {
      residual = residual.copyWith(
        padding: residual.padding.copyWith(
          top: math.max(residual.padding.top, topHeight),
        ),
      );
    }

    final actionMedia = residual;
    if (configuration.extendBody && residual != null) {
      residual = residual.copyWith(
        padding: residual.padding.copyWith(
          bottom: math.max(
            residual.padding.bottom,
            explicitBottomExtension ? bottomHeight : 0,
          ),
        ),
      );
    }
    final bodyTop = extended ? 0.0 : topHeight;
    final bodyHeight = math.max(0.0, contentBottom + bottomExtension - bodyTop);
    final actionHeight = math.max(0.0, contentBottom - bodyTop);

    final boundary = children.first as _ScaffoldBodyBoundaryElement;
    final currentScheduler = scheduler;
    if (currentScheduler == null) {
      throw StateError('Measured Scaffold requires the framework scheduler.');
    }
    currentScheduler.runLayoutConfiguration(boundary, () {
      boundary.configure(
        residual,
        actionMedia,
        bodyHeight - actionHeight,
        configuration.body,
        configuration.floatingActionButton,
        overlap,
        footer == null && !legacyPaired,
        configuration.ordinarySafeArea,
        standaloneBar || _observesStandaloneScroll || _usesManagedBodyTop
            ? _invalidateBodyGeometry
            : null,
        _usesManagedBodyEditor,
      );
    });
    return (extended, bottomExtension);
  }
}

class _ScaffoldBodyBoundary extends MultiChildLayoutWidget {
  const _ScaffoldBodyBoundary({required this.collapsing});

  final bool collapsing;

  @override
  MultiChildLayoutElement createElement() => _ScaffoldBodyBoundaryElement(this);

  @override
  LayoutNode createLayoutNode() => StackLayoutNode(fit: StackFit.passthrough);

  @override
  void updateLayoutNode(BuildContext context, LayoutNode layoutNode) {}
}

class _ScaffoldBodyBoundaryElement extends MultiChildLayoutElement
    implements NativeHostElement {
  _ScaffoldBodyBoundaryElement(_ScaffoldBodyBoundary super.widget);

  NativeNodeId? _nativeId;
  NativeControlRootElement? _root;

  @override
  NativeNodeId get nativeId => _nativeId!;

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => const {};

  @override
  Map<String, Function> get callbacks => const {};

  @override
  bool get isNativeContainer => (widget as _ScaffoldBodyBoundary).collapsing;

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
  void update(covariant _ScaffoldBodyBoundary newWidget) {
    final previous = widget as _ScaffoldBodyBoundary;
    // Keep the logical body path; only native containment changes with chrome.
    if (previous.collapsing != newWidget.collapsing && _root != null) {
      if (newWidget.collapsing) {
        _nativeId = _root!.allocateId();
        _root!.registerControl(_nativeId!, this);
      } else if (_nativeId != null) {
        _root!.unregisterControl(_nativeId!);
        _nativeId = null;
      }
    }
    super.update(newWidget);
  }

  @override
  void unmount() {
    if (_root != null && _nativeId != null) {
      _root!.unregisterControl(_nativeId!);
      _nativeId = null;
    }
    super.unmount();
  }

  Widget? _configuration;
  MediaQueryData? _media;
  MediaQueryData? _actionMedia;
  double? _actionBottom;
  Widget? _body;
  Widget? _action;
  StandaloneTabOverlap? _overlap;
  bool _inheritsFooterOverlap = false;
  bool _ordinarySafeArea = false;
  VoidCallback? _invalidateGeometry;
  bool _editorAutomatic = false;

  @override
  List<Widget> get childConfigurations => [
    _configuration ?? const SizedBox.shrink(),
  ];

  void configure(
    MediaQueryData? media,
    MediaQueryData? actionMedia,
    double actionBottom,
    Widget? body,
    Widget? action,
    StandaloneTabOverlap? overlap,
    bool inheritsFooterOverlap,
    bool ordinarySafeArea,
    VoidCallback? invalidateGeometry,
    bool editorAutomatic,
  ) {
    if (_configuration != null &&
        _media == media &&
        _actionMedia == actionMedia &&
        _actionBottom == actionBottom &&
        _overlap == overlap &&
        _inheritsFooterOverlap == inheritsFooterOverlap &&
        _ordinarySafeArea == ordinarySafeArea &&
        _invalidateGeometry == invalidateGeometry &&
        _editorAutomatic == editorAutomatic &&
        identical(_body, body) &&
        identical(_action, action)) {
      return;
    }

    final content = _ScaffoldBody(
      body: body,
      floatingActionButton: action,
      actionMedia: actionMedia,
      actionBottom: actionBottom,
      overlap: overlap,
      inheritsFooterOverlap: inheritsFooterOverlap,
      ordinarySafeArea: ordinarySafeArea,
      invalidateGeometry: invalidateGeometry,
      editorAutomatic: editorAutomatic,
    );
    final next = media == null
        ? content
        : MediaQuery(data: media, child: content);
    // Record only after reconciliation succeeds; a failed direct update remains
    // eligible for the existing retry path with current measured inputs.
    configureChild(0, next);
    _configuration = next;
    _media = media;
    _actionMedia = actionMedia;
    _actionBottom = actionBottom;
    _body = body;
    _action = action;
    _overlap = overlap;
    _inheritsFooterOverlap = inheritsFooterOverlap;
    _ordinarySafeArea = ordinarySafeArea;
    _invalidateGeometry = invalidateGeometry;
    _editorAutomatic = editorAutomatic;
  }
}

class _ScaffoldBody extends StatelessWidget {
  const _ScaffoldBody({
    required this.body,
    required this.floatingActionButton,
    required this.actionMedia,
    required this.actionBottom,
    required this.overlap,
    required this.inheritsFooterOverlap,
    required this.ordinarySafeArea,
    required this.invalidateGeometry,
    required this.editorAutomatic,
  });

  final Widget? body;
  final Widget? floatingActionButton;
  final MediaQueryData? actionMedia;
  final double actionBottom;
  final StandaloneTabOverlap? overlap;
  final bool inheritsFooterOverlap;
  final bool ordinarySafeArea;
  final VoidCallback? invalidateGeometry;
  final bool editorAutomatic;

  @override
  Widget build(BuildContext context) {
    // Both virtual branches persist. Body synthesis never reserves extra action
    // space: the measured pocket independently ends at the unextended boundary.
    return Stack(
      alignment: Alignment.topLeft,
      fit: StackFit.passthrough,
      children: [
        _ScaffoldBodyContent(
          overlap: overlap,
          inheritsFooterOverlap: inheritsFooterOverlap,
          ordinarySafeArea: ordinarySafeArea,
          invalidateGeometry: invalidateGeometry,
          editorAutomatic: editorAutomatic,

          child: body,
        ),

        Positioned(
          left: 0,
          top: 0,
          right: 0,
          bottom: actionBottom,
          child: _ScaffoldFloatingAction(
            media: actionMedia,
            child: floatingActionButton,
          ),
        ),
      ],
    );
  }
}

// Keep the fixed body slot compatible in Stack's child list. An incompatible
// application body is then reconciled as one replacement, not an independent
// list removal that accidentally opens a no-slot publication hold.
class _ScaffoldBodyContent extends StatelessWidget {
  const _ScaffoldBodyContent({
    required this.overlap,
    required this.inheritsFooterOverlap,
    required this.ordinarySafeArea,
    required this.invalidateGeometry,
    required this.editorAutomatic,
    required this.child,
  });

  final StandaloneTabOverlap? overlap;
  final bool inheritsFooterOverlap;
  final bool ordinarySafeArea;
  final VoidCallback? invalidateGeometry;
  final bool editorAutomatic;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final ancestor = ScaffoldScrollScope.of(context);
    return OrdinaryPageBody(
      // An inner AppBar can invalidate its layout without owning footer clearance.
      overlap: inheritsFooterOverlap ? ancestor?.overlap : overlap,
      invalidate: invalidateGeometry ?? ancestor?.invalidate,
      enabled: ordinarySafeArea,

      child: child is TextField
          ? NativelyPrimaryScrollScope(
              automatic: false,
              standaloneBottomPadding: 0,
              editorAutomatic: editorAutomatic,

              child: child!,
            )
          : child ?? const SizedBox.shrink(),
    );
  }
}

/// Retained content outlet shared by measured Scaffolds and bare pages.
class OrdinaryPageBody extends MultiChildLayoutWidget {
  const OrdinaryPageBody({
    required this.child,
    this.enabled = true,
    this.overlap,
    this.invalidate,
  });

  final Widget child;
  final bool enabled;
  final StandaloneTabOverlap? overlap;
  final VoidCallback? invalidate;

  @override
  MultiChildLayoutElement createElement() => _OrdinaryPageBodyElement(this);

  @override
  LayoutNode createLayoutNode() =>
      throw StateError('The mounted body outlet installs its layout callback.');

  @override
  void updateLayoutNode(BuildContext context, LayoutNode node) {}
}

class _OrdinaryPageBodyElement extends MultiChildLayoutElement {
  _OrdinaryPageBodyElement(OrdinaryPageBody super.widget);

  Widget? _content;
  EdgeInsets _padding = EdgeInsets.zero;
  bool _scrollInsets = false;

  @override
  List<Widget> get childConfigurations {
    final body = widget as OrdinaryPageBody;
    final current = _content;
    if (current is! _OrdinaryBodyOutlet || !identical(current.body, body)) {
      _content = _outlet(body, _padding, _scrollInsets);
    }
    return [_content!];
  }

  _OrdinaryBodyOutlet _outlet(
    OrdinaryPageBody body,
    EdgeInsets padding,
    bool scrollInsets,
  ) => _OrdinaryBodyOutlet(
    body: body,
    padding: padding,
    scrollInsets: scrollInsets,
    invalidate: _invalidate,
  );

  void _invalidate() {
    layoutNode.markNeedsLayout();
    (widget as OrdinaryPageBody).invalidate?.call();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    layoutNode.markNeedsLayout();
  }

  @override
  MultiChildLayoutNode createLayoutNode() => _OrdinaryBodyLayout(_configure);

  void _configure() {
    final body = widget as OrdinaryPageBody;
    var padding = EdgeInsets.zero;
    var scrollInsets = false;
    if (body.enabled) {
      final owner = _directBodyOwner(children.single);
      final scroll = owner?.widget;
      scrollInsets =
          scroll is NativelyPrimaryScroll &&
          (!scroll.groupedTable ||
              body.overlap?.modernClearanceOwner != null ||
              (scroll.supportsGroupedAppBar &&
                  managedPrimaryScrollIn(children.single) == owner));
      if ((scroll is NativelyPrimaryScroll ||
              scroll is UIKitGroupedSectionList) &&
          !scrollInsets &&
          standalonePrimaryScrollId(
                children.single,
                requireAutomaticInsets: true,
              ) ==
              null) {
        padding = MediaQuery.maybeOf(this)?.padding ?? EdgeInsets.zero;
      }
    }
    if (_padding == padding && _scrollInsets == scrollInsets) return;
    scheduler!.runLayoutConfiguration(this, () {
      final outlet = _outlet(body, padding, scrollInsets);
      configureChild(0, outlet);
      _content = outlet;
      _padding = padding;
      _scrollInsets = scrollInsets;
    });
  }

  Element? _directBodyOwner(Element element) {
    final configuration = element.widget;
    if (configuration is Scaffold ||
        configuration is UIKitGroupedSectionList &&
            !configuration.supportsAutomaticInsets ||
        configuration is NativelyPrimaryScroll ||
        element is NativeControlElement && element.isPresentationRoot) {
      return element;
    }
    if (element is LayoutElement &&
        element.parent?.widget is! _OrdinaryBodyOutlet &&
        element.widget is! IndexedStack &&
        element.widget is! DecoratedBox) {
      return null;
    }
    final active = <Element>[];
    element.visitChildren((child) {
      if (child.isActive && isActiveIndexedStackChild(child)) {
        active.add(child);
      }
    });
    return active.length == 1 ? _directBodyOwner(active.single) : null;
  }
}

class _OrdinaryBodyLayout extends MultiChildLayoutNode {
  _OrdinaryBodyLayout(this.configure);

  final VoidCallback configure;

  @override
  void performLayout() {
    configure();
    final child = children.single;
    child.layout(constraints!, parentUsesSize: true);
    (child.parentData as BoxParentData).offset = Offset.zero;
    size = child.size;
  }
}

class _OrdinaryBodyOutlet extends StatelessWidget {
  const _OrdinaryBodyOutlet({
    required this.body,
    required this.padding,
    required this.scrollInsets,
    required this.invalidate,
  });

  final OrdinaryPageBody body;
  final EdgeInsets padding;
  final bool scrollInsets;
  final VoidCallback invalidate;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.maybeOf(context);
    final content = ScaffoldScrollScope(
      overlap: body.overlap,
      invalidate: body.enabled ? invalidate : body.invalidate,
      ordinaryScrollInsets: scrollInsets,
      child: body.child,
    );
    return Padding(
      padding: padding,

      child: media == null
          ? content
          : MediaQuery(
              data: media.removePadding(
                removeLeft: padding.left > 0,
                removeTop: padding.top > 0,
                removeRight: padding.right > 0,
                removeBottom: padding.bottom > 0,
              ),
              child: content,
            ),
    );
  }
}

class _ScaffoldFloatingAction extends StatelessWidget {
  const _ScaffoldFloatingAction({required this.media, required this.child});

  final MediaQueryData? media;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    Widget floating = Padding(
      padding: const EdgeInsets.all(16),
      child: Align(
        // Preserve the existing null-slot contract without Directionality.
        alignment: child == null
            ? Alignment.bottomRight
            : AlignmentDirectional.bottomEnd,
        child: child ?? const SizedBox.shrink(),
      ),
    );
    if (media != null) {
      floating = MediaQuery(
        data: media!,
        child: SafeArea(child: floating),
      );
    }
    return floating;
  }
}

class _ScaffoldBar extends StatelessWidget {
  const _ScaffoldBar({
    required this.content,
    required this.top,
    required this.hasMedia,
    this.preserveBottomViewPadding = false,
    this.collapsing = false,
    this.topInset = 0,
    this.wrappedOwner,
  });

  final Widget? content;
  final bool top;
  final bool hasMedia;
  final bool preserveBottomViewPadding;
  final bool collapsing;
  final double topInset;
  final _ScaffoldElement? wrappedOwner;

  @override
  Widget build(BuildContext context) {
    final owner = wrappedOwner;
    final content = this.content;
    final child = owner != null && content != null
        ? WrappedAppBarSlot(
            collapsing: collapsing,
            onResolve: owner.resolveWrappedBar,

            child: content,
          )
        : content ?? const SizedBox.shrink();
    if (!hasMedia && !collapsing && owner == null) return child;

    if (!top) {
      var media = MediaQuery.of(context).removePadding(removeTop: true);
      if (preserveBottomViewPadding && media.viewInsets.bottom != 0) {
        media = media.copyWith(
          padding: media.padding.copyWith(bottom: media.viewPadding.bottom),
        );
      }
      return MediaQuery(data: media, child: child);
    }

    Element? ancestor = context is Element ? context : null;
    while (ancestor != null && ancestor is! NativeControlRootElement) {
      ancestor = ancestor.parent;
    }
    final host = (ancestor as NativeControlRootElement?)?.measurementContext;
    final canPaintEdges =
        content is AppBar &&
        hasMedia &&
        host?.platform == 2 &&
        host?.appBarEdgeSurfaceVersion == 1;
    final media = canPaintEdges ? MediaQuery.of(context) : null;
    final insets =
        canPaintEdges &&
            content.titleSize == AppBarTitleSize.standard &&
            content.search == null
        ? media!.padding.copyWith(bottom: 0)
        : null;
    final chrome = _ScaffoldTopChrome(
      key: owner == null ? ValueKey(collapsing) : null,
      collapsingTopInset: collapsing ? topInset : null,
      hasMedia: hasMedia,
      present: content != null,
      initiallyManaged: content is AppBar && host?.platform == 1,
      content: canPaintEdges
          ? ScaffoldAppBarInsets(insets: insets, child: child)
          : child,
    );
    if (media == null) return chrome;

    return MediaQuery(
      data: insets == null
          ? media
          : media.removePadding(
              removeLeft: true,
              removeTop: true,
              removeRight: true,
            ),

      child: chrome,
    );
  }
}

/// The top slot keeps one widget shape so the bar's Element and State persist.
/// A controller-managed AppBar (direct or extracted) occupies no Dart rectangle:
/// the controller owns that region. The measured body slot or the designated
/// UIKit content scroll consumes the inset. Generic top widgets keep the
/// SafeArea slot contract.
class _ScaffoldTopChrome extends MultiChildLayoutWidget {
  const _ScaffoldTopChrome({
    super.key,
    this.collapsingTopInset,
    required this.hasMedia,
    required this.present,
    required this.initiallyManaged,
    required this.content,
  });

  final double? collapsingTopInset;
  final bool hasMedia;
  final bool present;
  final bool initiallyManaged;
  final Widget content;

  @override
  MultiChildLayoutElement createElement() => _ScaffoldTopChromeElement(this);

  @override
  LayoutNode createLayoutNode() =>
      throw StateError('The top chrome Element installs its configuration.');

  @override
  void updateLayoutNode(BuildContext context, LayoutNode node) {
    node.markNeedsLayout();
  }
}

class _ScaffoldTopChromeElement extends MultiChildLayoutElement {
  _ScaffoldTopChromeElement(_ScaffoldTopChrome super.widget)
    : _managed = widget.initiallyManaged;

  bool _managed;
  Widget? _configuration;

  Widget _slot(bool managed) {
    final configuration = widget as _ScaffoldTopChrome;
    if (!configuration.hasMedia) {
      return Padding(padding: EdgeInsets.zero, child: configuration.content);
    }
    final safe = configuration.present && !managed;
    return SafeArea(
      left: safe,
      top: safe,
      right: safe,
      bottom: false,
      child: configuration.content,
    );
  }

  @override
  List<Widget> get childConfigurations {
    final configuration = widget as _ScaffoldTopChrome;
    final previous = _configuration;
    final previousContent = switch (previous) {
      SafeArea() => previous.child,
      Padding() => previous.child,
      _ => null,
    };
    if (!identical(previousContent, configuration.content)) {
      _configuration = _slot(_managed);
    }
    return [_configuration!];
  }

  // Adopting or dropping the content's layout node (an iOS AppBar has none)
  // already invalidates this slot, so classification re-runs in layout.
  @override
  MultiChildLayoutNode createLayoutNode() =>
      _ScaffoldTopChromeLayoutNode(_configure);

  double? _configure(double width) {
    final managed = children.isNotEmpty && hostsManagedAppBar(children.first);
    final inset = (widget as _ScaffoldTopChrome).collapsingTopInset;
    final reserved = inset == null
        ? null
        : inset + measureCollapsedAppBarHeight(children.single, width);
    if (managed == _managed) return reserved;

    final currentScheduler = scheduler;
    if (currentScheduler == null) {
      throw StateError('Scaffold top chrome requires the framework scheduler.');
    }
    currentScheduler.runLayoutConfiguration(this, () {
      final configuration = _slot(managed);
      configureChild(0, configuration);
      _configuration = configuration;
      _managed = managed;
    });
    return reserved;
  }
}

// Pass-through layout using the same bounded configuration operation as the
// Scaffold body and primary scroll: classification precedes child layout.
class _ScaffoldTopChromeLayoutNode extends MultiChildLayoutNode {
  _ScaffoldTopChromeLayoutNode(this.configure);

  final double? Function(double) configure;

  @override
  void performLayout() {
    final reserved = configure(constraints!.maxWidth);
    if (reserved != null && reserved > constraints!.maxHeight) {
      throw StateError(
        'Scaffold parent cannot contain the native AppBar row and top inset.',
      );
    }
    final child = children.single;
    child.layout(constraints!, parentUsesSize: true);
    (child.parentData as BoxParentData).offset = Offset.zero;
    size = reserved == null
        ? child.size
        : constraints!.constrain(Size(constraints!.maxWidth, reserved));
  }
}
