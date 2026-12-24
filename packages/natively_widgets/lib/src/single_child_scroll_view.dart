// SingleChildScrollView widget for Natively.
//
// Conforms to docs/MODULE_BOUNDARIES.md, docs/LAYOUT.md, ADR-0017,
// and the supported native scrolling surface.

import 'dart:async';
import 'dart:typed_data';

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'curves.dart';
import 'directionality.dart';
import 'media_query.dart';
import 'native_control.dart';
import 'primary_scroll.dart';
import 'scroll_controller.dart';
import 'scroll_view.dart';
import 'scroll_visibility.dart';
import 'scrollbar_scope.dart';

/// A box in which a single widget can be scrolled.
///
/// The whole [child] is built, laid out and given native views up front,
/// however much of it is visible, so its cost grows with the size of the
/// content. `ListView` and `GridView` build children lazily instead.
///
/// [SingleChildScrollView] is not a [ScrollView]. It has no `cacheExtent`,
/// `shrinkWrap` or `keepsEndVisible`, and does not consume [MediaQuery]
/// padding automatically.
///
/// Physical scrolling is native: the host is a `UIScrollView` on iOS and
/// Natively's `NativelyScrollView` on Android. The platform owns touch
/// handling, momentum, deceleration and viewport clipping, and ordinary user
/// scrolling causes no Dart rebuild, layout pass or native mutation.
///
/// Platform differences in physical scrolling:
///
/// * iOS bounces on the scroll axis, including when the content is shorter
///   than the viewport.
/// * Android uses the platform edge overscroll effect (a stretch on Android
///   12 and later) and starts a drag only after the platform touch slop.
///
/// The platform scroll indicator is hidden unless the view is wrapped in a
/// `Scrollbar`. A focused text field inside the view is scrolled into view
/// above the on-screen keyboard by the native host.
///
/// ## Layout
///
/// The [child] is given unbounded constraints along [scrollDirection]. On the
/// cross axis it receives the incoming minimum and maximum constraints minus
/// [padding]. The scroll view then sizes itself to its content (child plus
/// padding), constrained by its own incoming constraints, so it is only as
/// large as its content when its parent allows that.
class SingleChildScrollView extends StatelessWidget {
  /// Creates a scroll view around a single [child].
  ///
  /// [scrollDirection] defaults to [Axis.vertical] and [reverse] to `false`.
  /// [padding], [controller], [primary], [keyboardDismissBehavior] and
  /// [child] are optional; see each field for the value used when they are
  /// null.
  const SingleChildScrollView({
    super.key,
    this.scrollDirection = Axis.vertical,
    this.reverse = false,
    this.padding,
    this.controller,
    this.primary,
    this.contentInsetAdjustmentBehavior,
    this.keyboardDismissBehavior,
    this.child,
  });

  /// The axis along which the view scrolls.
  ///
  /// Defaults to [Axis.vertical].
  final Axis scrollDirection;

  /// Whether the view scrolls from the end edge towards the start.
  ///
  /// Defaults to `false`. When `false`, offset zero is the top edge for a
  /// vertical view and the leading edge for a horizontal view (the left edge
  /// in a left-to-right [Directionality], the right edge in a right-to-left
  /// one). When `true`, the starting edge is inverted.
  ///
  /// Changing [reverse] or the ambient [Directionality] preserves the logical
  /// scroll offset and re-applies it to the native scroll host.
  final bool reverse;

  /// The amount of space by which to inset the [child].
  ///
  /// Defaults to null, which applies no padding. Unlike `ListView` and
  /// `GridView`, a null value does not consume the ambient
  /// [MediaQueryData.padding]; wrap the view in a `SafeArea` or pass explicit
  /// padding to avoid system obstructions. The exception is a view selected
  /// as the route content scroll view (see [primary]). [EdgeInsetsDirectional]
  /// values resolve against the ambient [Directionality] and update when it
  /// changes.
  ///
  /// The padding is part of the scrollable content, so it scrolls with the
  /// child.
  final EdgeInsetsGeometry? padding;

  /// An optional controller for reading and changing the scroll offset.
  ///
  /// Defaults to null. Without a controller the native host does not deliver
  /// scroll events to Dart at all. With a controller attached, the host
  /// reports the logical offset, coalesced to at most the display cadence,
  /// and [ScrollController.offset] and its listeners update without
  /// rebuilding the tree.
  ///
  /// A [ScrollController] can be attached to only one scroll view at a time;
  /// attaching it to a second one throws a [StateError]. When the controller
  /// is first attached, its [ScrollController.initialScrollOffset] is applied
  /// to the native scroll host after the first layout, clamped to the scroll
  /// range. Replacing the controller with another instance on rebuild detaches
  /// the old one (resolving any in-flight `animateTo` future) and attaches the
  /// new one.
  ///
  /// If the content shrinks so that the current offset is past the end, the
  /// offset is moved back to the new end.
  ///
  /// Cannot be combined with `primary: true`; see [primary]. When the view is
  /// inside a `Scrollbar` that names a controller, this must be that same
  /// controller, otherwise a [StateError] is thrown.
  final ScrollController? controller;

  /// Whether this is the route's content scroll view for native navigation
  /// chrome.
  ///
  /// Experimental. When null, the view is a candidate if it has no
  /// [controller] and scrolls vertically. `false` opts out. `true` with a
  /// non-null [controller] throws an [ArgumentError] when the view is built.
  ///
  /// In a route with a managed native AppBar, the first candidate in tree
  /// order that is not nested inside another scroll view is selected. On iOS
  /// it uses UIKit's automatic content insets and fills the route under the
  /// bar; on Android, inside a Scaffold's medium or large collapsing AppBar,
  /// it takes part in the AppBar's nested scrolling. A selected view's
  /// [child] sees the top and bottom [MediaQuery] padding removed. On iOS 26
  /// or later, the same inset behavior applies to the first eligible vertical
  /// scroll on a paired branch page without an AppBar. See
  /// `ScrollView.primary` for the full selection rules.
  ///
  /// This does not look up or attach an inherited controller.
  final bool? primary;

  /// How UIKit adjusts content insets for the safe area, independent of [primary].
  ///
  /// Null restores the host policy. Explicit padding still applies. Android
  /// and older hosts without inset adjustment support keep their defaults.
  final IOSContentInsetAdjustmentBehavior? contentInsetAdjustmentBehavior;

  /// How the view dismisses the on-screen keyboard.
  ///
  /// A null value resolves to [ScrollViewKeyboardDismissBehavior.manual]. See
  /// [ScrollViewKeyboardDismissBehavior] for the iOS and Android behaviour of
  /// each value.
  final ScrollViewKeyboardDismissBehavior? keyboardDismissBehavior;

  /// The widget that scrolls.
  ///
  /// Defaults to null, in which case the content is only the [padding].
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    validateNativelyPrimary(primary, controller);
    return NativelyPrimaryScroll(
      vertical: scrollDirection == Axis.vertical,
      candidate:
          primary ?? (controller == null && scrollDirection == Axis.vertical),
      content: _SingleChildScrollContents(view: this),
    );
  }
}

class _SingleChildScrollContents extends StatelessWidget {
  const _SingleChildScrollContents({required this.view});

  final SingleChildScrollView view;

  @override
  Widget build(BuildContext context) {
    final scope = NativelyPrimaryScrollScope.of(context);
    final adjustment = effectiveInsetAdjustment(
      context,
      view.contentInsetAdjustmentBehavior,
    );
    final media = MediaQuery.maybeOf(context);
    final child = view.child;
    final additionalPadding = scope?.additionalPadding ?? EdgeInsets.zero;
    return _NativelySingleChildScrollView(
      scrollDirection: view.scrollDirection,
      reverse: view.reverse,
      contentInsetAdjustmentBehavior: adjustment,
      padding: additionalPadding == EdgeInsets.zero
          ? view.padding
          : (view.padding ?? EdgeInsets.zero) + additionalPadding,
      controller: view.controller,
      keyboardDismissBehavior:
          view.keyboardDismissBehavior ??
          ScrollViewKeyboardDismissBehavior.manual,
      child: media != null && child != null
          ? MediaQuery(
              data: scope?.contentMedia(media, adjustment: adjustment) ?? media,
              child: child,
            )
          : child,
    );
  }
}

/// Internal native host used by the public wrapper above.
class _NativelySingleChildScrollView extends NativeControl {
  const _NativelySingleChildScrollView({
    required this.scrollDirection,
    required this.reverse,
    required this.contentInsetAdjustmentBehavior,
    required this.padding,
    required this.controller,
    required this.keyboardDismissBehavior,
    super.child,
  });

  final Axis scrollDirection;
  final bool reverse;
  final IOSContentInsetAdjustmentBehavior? contentInsetAdjustmentBehavior;
  final EdgeInsetsGeometry? padding;
  final ScrollController? controller;
  final ScrollViewKeyboardDismissBehavior keyboardDismissBehavior;

  @override
  NativeViewType get viewType => const NativeViewType('UIScrollView');

  @override
  Map<String, NativeValue> get properties => const {};

  @override
  Map<String, NativeValue> computeProperties(BuildContext? context) {
    final textDirection = context != null
        ? Directionality.maybeOf(context)
        : null;
    final scrollbar = context != null
        ? NativelyScrollbarScope.maybeOf(context)
        : null;
    scrollbar?.validateForController(controller);
    final scrollbarVisible = scrollbar != null;
    return {
      // Native wire contract: 0 = vertical, 1 = horizontal. Do not use
      // Axis.index here because Axis is declared horizontal, vertical.
      'scrollDirection': NativeValue.int(
        scrollDirection == Axis.vertical ? 0 : 1,
      ),
      if (contentInsetAdjustmentBehavior case final mode?)
        if (context is NativeControlElement &&
            context.root.measurementContext?.platform == 1 &&
            context.root.supportsIOSContentInsetAdjustmentBehavior)
          'contentInsetAdjustmentBehavior': NativeValue.int(mode.index),
      'reverse': NativeValue.bool(reverse),
      if (context != null &&
          NativelyPrimaryScrollScope.contentScrollOf(context))
        'contentScrollView': const NativeValue.bool(true),
      'scrollbarVisible': NativeValue.bool(scrollbarVisible),
      'keyboardDismissBehavior': NativeValue.int(
        switch (keyboardDismissBehavior) {
          ScrollViewKeyboardDismissBehavior.manual => 0,
          ScrollViewKeyboardDismissBehavior.onDrag => 1,
          ScrollViewKeyboardDismissBehavior.interactive => 2,
        },
      ),
      if (textDirection != null)
        'textDirection': NativeValue.int(
          textDirection == TextDirection.rtl ? 0 : 1,
        ),
    };
  }

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      SingleChildScrollLayoutNode(scrollDirection: scrollDirection);

  @override
  void updateLayoutNode(LayoutNode node, NativeControlRootElement root) {}

  @override
  SingleChildScrollViewElement createElement() =>
      SingleChildScrollViewElement._(this);
}

/// Element for [SingleChildScrollView] managing native scroll host properties,
/// layout synchronization, [ScrollController] attachment, and scroll events.
///
/// This element is the [ScrollPosition] that a [ScrollController] attaches to
/// while the view is mounted. Applications reach it through
/// [ScrollController.position] rather than directly.
class SingleChildScrollViewElement extends NativeControlElement
    implements ScrollPosition, ScrollVisibilityHost {
  SingleChildScrollViewElement._(_NativelySingleChildScrollView super.widget);

  _NativelySingleChildScrollView get _scrollWidget =>
      widget as _NativelySingleChildScrollView;

  ScrollController? _controller;
  double _pixels = 0.0;
  double _confirmedPixels = 0.0;
  Size _lastContentSize = Size.zero;
  EdgeInsets _resolvedPadding = EdgeInsets.zero;
  bool _initialJumpPending = false;
  Completer<void>? _activeAnimationCompleter;
  Completer<void>? _pendingAnimationCompleter;

  bool get _isAnimating =>
      _activeAnimationCompleter != null || _pendingAnimationCompleter != null;

  SingleChildScrollLayoutNode get _scrollLayoutNode =>
      layoutNode as SingleChildScrollLayoutNode;

  @override
  Axis get visibilityAxis => _scrollWidget.scrollDirection;

  @override
  void ensureDescendantVisible(
    LayoutNode descendant, {
    required EdgeInsets viewInsets,
    required EdgeInsets scrollPadding,
  }) {
    final boundary = visibilityBoundary(this);
    final geometry = ensureVisibleGeometry(
      descendant: descendant,
      scrollNode: _scrollLayoutNode,
      rootNode: boundary.node,
      viewInsets: boundary.insets,
    );
    if (geometry == null) return;
    root.queueMutation(
      EnsureVisibleMutation(
        id: nativeId,
        descendantRect: geometry.descendantRect,
        scrollPadding: scrollPadding,
        viewportInsets: geometry.viewportInsets,
      ),
    );
  }

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    _resolvePadding();
    _scrollLayoutNode.onLayout = () {
      root.markNativeGeometryChanged(this);
      if (_initialJumpPending && _scrollLayoutNode.hasSize) {
        _initialJumpPending = false;
        // Synchronise native even when the requested logical offset is zero.
        // A newly attached controller must not inherit an old physical offset.
        _synchroniseNativeOffset(_pixels);
      }
      _checkContentSize();
    };
    _attachController(_scrollWidget.controller);
  }

  @override
  void performRebuild() {
    super.performRebuild();
    _resolvePadding();
  }

  void _resolvePadding() {
    final textDir = Directionality.maybeOf(this);
    final resolved = _scrollWidget.padding?.resolve(textDir) ?? EdgeInsets.zero;
    if (_resolvedPadding != resolved) {
      _resolvedPadding = resolved;
      _scrollLayoutNode.padding = _resolvedPadding;
      if (_scrollLayoutNode.hasSize) {
        _scrollLayoutNode.markNeedsLayout();
      }
    }
  }

  @override
  void update(NativeControl newWidget) {
    final oldWidget = _scrollWidget;
    super.update(newWidget);
    final updated = _scrollWidget;
    _resolvePadding();

    _scrollLayoutNode.scrollDirection = updated.scrollDirection;
    _scrollLayoutNode.padding = _resolvedPadding;

    if (oldWidget.controller != updated.controller) {
      _detachControllerInternal(oldWidget.controller);
      _attachController(updated.controller);
    }
  }

  @override
  void unmount() {
    _completeAnimationWaiters();
    _detachControllerInternal(
      _scrollWidget.controller,
      cancelNativeAnimation: false,
    );
    super.unmount();
  }

  void _attachController(ScrollController? controller) {
    final hadObservers = _controller != null;
    _controller = controller;
    if (controller != null) {
      _pixels = controller.initialScrollOffset;
      controller.attach(this);
      // Always synchronise the newly attached controller with native,
      // including logical zero. Without this, attaching a default controller
      // to an already-scrolled native view would leave Dart/native divergent.
      if (_scrollLayoutNode.hasSize) {
        _synchroniseNativeOffset(controller.initialScrollOffset);
      } else {
        _initialJumpPending = true;
      }
    }
    if (hadObservers != (_controller != null)) {
      root.markEventsChanged(nativeId);
    }
  }

  void _detachControllerInternal(
    ScrollController? controller, {
    bool cancelNativeAnimation = true,
  }) {
    if (controller == null || !identical(_controller, controller)) return;

    final hadObservers = _controller != null;
    final hadAnimation = _isAnimating;
    if (cancelNativeAnimation && hadAnimation) {
      final current = _pixels.clamp(0.0, maxScrollExtent);
      _completeAnimationWaiters(markEvents: false);
      _queueScrollTo(current, notifyImmediately: false);
    } else {
      _completeAnimationWaiters(markEvents: false);
    }

    controller.detach(this);
    _controller = null;
    if (hadObservers || hadAnimation) {
      root.markEventsChanged(nativeId);
    }
  }

  @override
  void detachController(ScrollController controller) {
    _detachControllerInternal(controller);
  }

  void _checkContentSize() {
    if (_scrollLayoutNode.hasSize) {
      if (_scrollLayoutNode.contentSize != _lastContentSize) {
        _lastContentSize = _scrollLayoutNode.contentSize;
        root.markPropertyChanged(nativeId);
      }
      if (_pixels > maxScrollExtent) {
        // This intentionally includes maxScrollExtent == 0.0. Content can
        // shrink below the viewport and must clamp an existing offset to zero.
        jumpTo(maxScrollExtent);
      }
    }
  }

  @override
  Map<String, NativeValue> get properties {
    final props = Map<String, NativeValue>.of(super.properties);
    props['contentWidth'] = NativeValue.double(
      _scrollLayoutNode.hasSize ? _scrollLayoutNode.contentSize.width : 0.0,
    );
    props['contentHeight'] = NativeValue.double(
      _scrollLayoutNode.hasSize ? _scrollLayoutNode.contentSize.height : 0.0,
    );
    return props;
  }

  @override
  Map<String, Function> get callbacks {
    final map = <String, Function>{};
    if (_controller != null) {
      map['scroll'] = handleScrollEvent;
    }
    if (_isAnimating) {
      map['scrollAnimationEnd'] = handleScrollAnimationEnd;
    }
    return map;
  }

  /// Handles a native `scroll` event carrying the current logical offset.
  ///
  /// [payload] is the offset as a number, or as at least eight bytes holding
  /// a little-endian 64-bit float. Other payloads are ignored. The event is
  /// subscribed only while a controller is attached.
  void handleScrollEvent([Object? payload]) {
    double? offset;
    if (payload is double) {
      offset = payload;
    } else if (payload is num) {
      offset = payload.toDouble();
    } else if (payload is List<int> && payload.length >= 8) {
      final bytes = Uint8List.fromList(payload);
      final byteData = ByteData.sublistView(bytes);
      offset = byteData.getFloat64(0, Endian.little);
    }
    if (offset != null) {
      _confirmedPixels = offset;
      _pixels = offset;
      notifyListeners();
    }
  }

  /// Handles the native `scrollAnimationEnd` event that ends an `animateTo`.
  ///
  /// [payload] has the same encoding as for [handleScrollEvent]. Completes the
  /// future of the animation the native host is running; a request that has
  /// been queued but not yet committed is not completed by this event.
  void handleScrollAnimationEnd([Object? payload]) {
    double? offset;
    if (payload is double) {
      offset = payload;
    } else if (payload is num) {
      offset = payload.toDouble();
    } else if (payload is List<int> && payload.length >= 8) {
      final bytes = Uint8List.fromList(payload);
      final byteData = ByteData.sublistView(bytes);
      offset = byteData.getFloat64(0, Endian.little);
    }
    if (offset != null) {
      _confirmedPixels = offset;
      _pixels = offset;
      notifyListeners();
    }
    // Only a successfully committed native animation may consume an end
    // event. A replacement request can be pending while the superseded native
    // animation is still winding down; that stale event must never complete
    // the replacement Future.
    final completer = _activeAnimationCompleter;
    if (completer != null) {
      final wasAnimating = _isAnimating;
      _activeAnimationCompleter = null;
      if (!completer.isCompleted) {
        completer.complete();
      }
      if (wasAnimating != _isAnimating) {
        root.markEventsChanged(nativeId);
      }
    }
  }

  // --- ScrollPosition Implementation ---

  @override
  double get pixels => _pixels;

  @override
  double get maxScrollExtent {
    if (!_scrollLayoutNode.hasSize) return 0.0;
    final contentExtent = _scrollWidget.scrollDirection == Axis.vertical
        ? _scrollLayoutNode.contentSize.height
        : _scrollLayoutNode.contentSize.width;
    final viewportExtent = _scrollWidget.scrollDirection == Axis.vertical
        ? _scrollLayoutNode.size.height
        : _scrollLayoutNode.size.width;
    final maxExtent = contentExtent - viewportExtent;
    return maxExtent > 0.0 ? maxExtent : 0.0;
  }

  void _synchroniseNativeOffset(double value) {
    final clamped = value.clamp(0.0, maxScrollExtent);
    _queueScrollTo(clamped, notifyImmediately: false);
  }

  @override
  void jumpTo(double value) {
    _completeAnimationWaiters();
    final clamped = value.clamp(0.0, maxScrollExtent);
    _queueScrollTo(clamped, notifyImmediately: true);
  }

  @override
  Future<void> animateTo(
    double to, {
    required Duration duration,
    required Curve curve,
  }) {
    if (to.isNaN || to.isInfinite) {
      throw ArgumentError.value(
        to,
        'to',
        'Target scroll offset must be a finite number.',
      );
    }
    if (duration.isNegative) {
      throw ArgumentError.value(
        duration,
        'duration',
        'Animation duration must be non-negative.',
      );
    }
    if (duration.inMicroseconds > maxNativeScrollAnimationDurationMicros) {
      throw ArgumentError.value(
        duration,
        'duration',
        'Animation duration exceeds the native uint32 microsecond limit.',
      );
    }
    final curveId = curveToWireId(curve);
    final clamped = to.clamp(0.0, maxScrollExtent);

    if (duration == Duration.zero) {
      jumpTo(clamped);
      return Future<void>.value();
    }

    final wasAnimating = _isAnimating;
    _completeAnimationWaiters(markEvents: false);

    final completer = Completer<void>();
    _pendingAnimationCompleter = completer;
    if (wasAnimating != _isAnimating) {
      root.markEventsChanged(nativeId);
    }

    _queueAnimateTo(
      clamped,
      duration: duration,
      curveId: curveId,
      completer: completer,
    );
    return completer.future;
  }

  void _completeAnimationWaiters({bool markEvents = true}) {
    final wasAnimating = _isAnimating;
    final active = _activeAnimationCompleter;
    final pending = _pendingAnimationCompleter;
    _activeAnimationCompleter = null;
    _pendingAnimationCompleter = null;

    if (active != null && !active.isCompleted) {
      active.complete();
    }
    if (pending != null && !pending.isCompleted) {
      pending.complete();
    }
    if (markEvents && wasAnimating != _isAnimating) {
      root.markEventsChanged(nativeId);
    }
  }

  void _queueScrollTo(double clamped, {required bool notifyImmediately}) {
    final previousConfirmed = _confirmedPixels;
    _pixels = clamped;
    root.queueMutation(
      ScrollToMutation(id: nativeId, offset: clamped, animated: false),
      onSuccess: () {
        _confirmedPixels = clamped;
        // A retry may have rolled the optimistic Dart offset back while the
        // command remained pending. Commit success is authoritative even if a
        // fake/test host does not emit a native scroll event synchronously.
        if (_pixels != clamped) {
          _pixels = clamped;
          notifyListeners();
        }
      },
      onFailure: () {
        if (_pixels != previousConfirmed) {
          _pixels = previousConfirmed;
          notifyListeners();
        }
      },
    );
    if (notifyImmediately) {
      notifyListeners();
    }
  }

  void _queueAnimateTo(
    double clamped, {
    required Duration duration,
    required int curveId,
    required Completer<void> completer,
  }) {
    root.queueMutation(
      ScrollToMutation(
        id: nativeId,
        offset: clamped,
        animated: true,
        duration: duration,
        curveId: curveId,
      ),
      onSuccess: () {
        // A replacement can supersede this request before its transaction is
        // committed. Only promote the completer that is still pending.
        if (!identical(_pendingAnimationCompleter, completer)) return;
        _pendingAnimationCompleter = null;
        _activeAnimationCompleter = completer;
      },
      onFailure: () {
        // Commit failed and will be retried. Keep the request pending; the
        // retry's success callback will promote it to the active animation.
      },
    );
  }

  @override
  void notifyListeners() {
    _controller?.notifyListeners();
  }
}
