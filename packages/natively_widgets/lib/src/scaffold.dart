import 'dart:math' as math;

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'align.dart';
import 'app_bar_envelope.dart';
import 'decorated_box.dart';
import 'decoration.dart';
import 'indexed_stack.dart';
import 'media_query.dart';
import 'multi_child_layout_widget.dart';
import 'native_control.dart';
import 'native_theme.dart';
import 'navigation/activity.dart';
import 'padding.dart';
import 'primary_scroll.dart';
import 'safe_area.dart';
import 'sized_box.dart';
import 'stack.dart';
import 'text_button.dart';

/// Optional finite screen composition with generic application-widget bars.
///
/// The body retains unconsumed safe-area information. Bottom keyboard exclusion
/// defaults to enabled for the body/action pocket. The bottom bar stays at the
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

  final Widget? body;
  final Widget? appBar;
  final Widget? bottomNavigationBar;

  /// Generic content placed at the body's trailing-bottom edge, with 16 logical
  /// pixels beyond residual safe padding. Does not reserve body content space
  /// or add an implicit animation. A null value creates no native action view.
  final Widget? floatingActionButton;

  final Color? backgroundColor;
  final bool? resizeToAvoidBottomInset;

  /// Extends the body beneath a present generic appBar. Body media top padding
  /// contains its current measured occupied height for explicit SafeArea and
  /// automatic scroll padding consumers. Native chrome is unaffected.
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
    final resize = resizeToAvoidBottomInset ?? true;
    final color =
        backgroundColor ??
        (context.getInheritedWidgetOfExactType<Theme>() == null
            ? null
            : Theme.backgroundColorOf(context));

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

    Widget column = AppBarEnvelope(
      enabled: collapsing,
      topInset: media?.padding.top ?? 0,
      resolvesWrappedAppBar: wrappedOwner != null,

      child: _ScaffoldSlots(
        collapsing: collapsing,
        media: media,
        resize: resize,
        body: body,
        appBar: appBar,
        wrappedOwner: wrappedOwner,
        bottomNavigationBar: bottomNavigationBar,
        floatingActionButton: floatingActionButton,
        extendBodyBehindAppBar: extendBodyBehindAppBar,
        extendBody: extendBody,
      ),
    );
    if (media != null) {
      column = MediaQuery(data: media, child: column);
    }

    // Retain both ancestors across keyboard/resize updates. The measured slots
    // use full incoming constraints; only the body/action pocket excludes IME.
    return DecoratedBox(
      decoration: BoxDecoration(color: color),
      child: Padding(
        padding: EdgeInsets.only(
          bottom: collapsing && resize ? media?.viewInsets.bottom ?? 0 : 0,
        ),
        child: column,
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
}

class _ScaffoldElement extends StatelessElement {
  _ScaffoldElement(Scaffold super.widget);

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

// Stable logical slots are body, top, bottom. Native projection paints bar
// leaves after body/action leaves; only real bar bounds intercept interaction.
class _ScaffoldSlots extends MultiChildLayoutWidget {
  const _ScaffoldSlots({
    required this.media,
    required this.collapsing,
    required this.resize,
    required this.body,
    required this.appBar,
    this.wrappedOwner,
    required this.bottomNavigationBar,
    required this.floatingActionButton,
    required this.extendBodyBehindAppBar,
    required this.extendBody,
  });

  final MediaQueryData? media;
  final bool collapsing;
  final bool resize;
  final Widget? body;
  final Widget? appBar;
  final _ScaffoldElement? wrappedOwner;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final bool extendBodyBehindAppBar;
  final bool extendBody;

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

  @override
  List<Widget> get childConfigurations {
    final configuration = widget as _ScaffoldSlots;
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
        content: configuration.bottomNavigationBar,
        top: false,
        hasMedia: configuration.media != null,
        preserveBottomViewPadding: !configuration.resize,
      ),
    ];
  }

  @override
  MultiChildLayoutNode createLayoutNode() => MultiChildLayoutNode.measuredSlots(
    configureBody: _configureBody,
    bottomObstruction: _bottomObstruction,
  );

  double _bottomObstruction() {
    final configuration = widget as _ScaffoldSlots;
    return configuration.resize && !configuration.collapsing
        ? configuration.media?.viewInsets.bottom ?? 0
        : 0;
  }

  @override
  void update(covariant _ScaffoldSlots newWidget) {
    final previous = widget as _ScaffoldSlots;
    if (previous.media != newWidget.media ||
        previous.collapsing != newWidget.collapsing ||
        previous.resize != newWidget.resize ||
        !identical(previous.body, newWidget.body) ||
        !identical(
          previous.floatingActionButton,
          newWidget.floatingActionButton,
        ) ||
        previous.extendBodyBehindAppBar != newWidget.extendBodyBehindAppBar ||
        previous.extendBody != newWidget.extendBody ||
        (previous.appBar == null) != (newWidget.appBar == null) ||
        (previous.bottomNavigationBar == null) !=
            (newWidget.bottomNavigationBar == null)) {
      layoutNode.markNeedsLayout();
    }
    super.update(newWidget);
  }

  (bool, bool) _configureBody(
    double topHeight,
    double bottomHeight,
    double height,
    double obstruction,
    double contentBottom,
  ) {
    final configuration = widget as _ScaffoldSlots;
    Element? root = this;
    while (root != null && root is! NativeControlRootElement) {
      root = root.parent;
    }
    // The top slot is laid out before the body, so its mounted subtree is
    // authoritative here; the classification matches primary-scroll selection.
    final managedAppBar =
        configuration.appBar != null &&
        root is NativeControlRootElement &&
        root.measurementContext?.platform == 1 &&
        hostsManagedAppBar(children.elementAt(1));
    final extended =
        !managedAppBar &&
        configuration.extendBodyBehindAppBar &&
        configuration.appBar != null;
    final bottomExtended =
        configuration.extendBody &&
        configuration.bottomNavigationBar != null &&
        obstruction <= bottomHeight;
    var residual = configuration.media?.removePadding(
      removeTop: configuration.appBar != null && !managedAppBar,
      removeBottom: configuration.bottomNavigationBar != null,
    );
    if (configuration.resize) {
      residual = residual?.removeViewInsets(removeBottom: true);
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
            bottomExtended ? bottomHeight : 0,
          ),
        ),
      );
    }
    final bodyTop = extended ? 0.0 : topHeight;
    final bodyHeight = math.max(
      0.0,
      (bottomExtended ? height : contentBottom) - bodyTop,
    );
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
      );
    });
    return (extended, bottomExtended);
  }
}

class _ScaffoldBodyBoundary extends MultiChildLayoutWidget {
  const _ScaffoldBodyBoundary({required this.collapsing});

  final bool collapsing;

  @override
  MultiChildLayoutElement createElement() => _ScaffoldBodyBoundaryElement(this);

  @override
  LayoutNode createLayoutNode() => StackLayoutNode(fit: StackFit.expand);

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
  ) {
    if (_configuration != null &&
        _media == media &&
        _actionMedia == actionMedia &&
        _actionBottom == actionBottom &&
        identical(_body, body) &&
        identical(_action, action)) {
      return;
    }

    final content = _ScaffoldBody(
      body: body,
      floatingActionButton: action,
      actionMedia: actionMedia,
      actionBottom: actionBottom,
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
  }
}

class _ScaffoldBody extends StatelessWidget {
  const _ScaffoldBody({
    required this.body,
    required this.floatingActionButton,
    required this.actionMedia,
    required this.actionBottom,
  });

  final Widget? body;
  final Widget? floatingActionButton;
  final MediaQueryData? actionMedia;
  final double actionBottom;

  @override
  Widget build(BuildContext context) {
    // Both virtual branches persist. Body synthesis never reserves extra action
    // space: the measured pocket independently ends at the unextended boundary.
    return Stack(
      alignment: Alignment.topLeft,
      fit: StackFit.expand,
      children: [
        _ScaffoldBodyContent(child: body),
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
  const _ScaffoldBodyContent({required this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) => child ?? const SizedBox.shrink();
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
    return _ScaffoldTopChrome(
      key: owner == null ? ValueKey(collapsing) : null,
      collapsingTopInset: collapsing ? topInset : null,
      hasMedia: hasMedia,
      present: content != null,
      initiallyManaged:
          content is AppBar &&
          ancestor is NativeControlRootElement &&
          ancestor.measurementContext?.platform == 1,
      content: child,
    );
  }
}

/// The top slot keeps one widget shape so the bar's Element and State persist.
/// A controller-managed AppBar (direct or extracted) occupies no Dart rectangle:
/// the controller owns that region. Primary scroll bodies use UIKit adjustment;
/// other consumers retain media for explicit SafeArea. Generic top widgets keep
/// the SafeArea slot contract.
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
