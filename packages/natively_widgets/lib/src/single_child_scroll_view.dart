// SingleChildScrollView widget for Natively.
//
// Conforms to docs/MODULE_BOUNDARIES.md, docs/LAYOUT.md, ADR-0017,
// and the pinned Flutter baseline.

import 'dart:async';
import 'dart:typed_data';

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'curves.dart';
import 'decoration.dart';
import 'directionality.dart';
import 'native_control.dart';
import 'scroll_controller.dart';
import 'scroll_view.dart';
import 'scrollbar_scope.dart';

/// A box in which a single widget can be scrolled.
///
/// This widget is useful when you have a single box that will normally be
/// entirely visible, for example a clock face, but you need to make sure it
/// can be scrolled if the container gets too small in one dimension.
class SingleChildScrollView extends StatelessWidget {
  /// Creates a box in which a single widget can be scrolled.
  const SingleChildScrollView({
    super.key,
    this.scrollDirection = Axis.vertical,
    this.reverse = false,
    this.padding,
    this.primary,
    this.physics,
    this.controller,
    this.child,
    this.dragStartBehavior = DragStartBehavior.start,
    this.clipBehavior = Clip.hardEdge,
    this.hitTestBehavior = HitTestBehavior.opaque,
    this.restorationId,
    this.keyboardDismissBehavior,
  }) : assert(!(controller != null && (primary ?? false)));

  /// The axis along which the scroll view scrolls.
  ///
  /// Defaults to [Axis.vertical].
  final Axis scrollDirection;

  /// Whether the scroll view scrolls in the reading direction.
  ///
  /// Defaults to false.
  final bool reverse;

  /// The amount of space by which to inset the child.
  final EdgeInsetsGeometry? padding;

  /// Whether this scroll view should use the inherited primary controller.
  final bool? primary;

  /// How this scroll view should respond to user input.
  final ScrollPhysics? physics;

  /// An object that can be used to control the position to which this scroll
  /// view is scrolled.
  final ScrollController? controller;

  /// The widget that scrolls.
  final Widget? child;

  /// How a drag gesture determines its initial position.
  final DragStartBehavior dragStartBehavior;

  /// How content outside the viewport is clipped.
  final Clip clipBehavior;

  /// How this scrollable participates in hit testing.
  final HitTestBehavior hitTestBehavior;

  /// Restoration identifier for the scroll offset.
  final String? restorationId;

  /// How dragging dismisses the keyboard.
  final ScrollViewKeyboardDismissBehavior? keyboardDismissBehavior;

  void _validatePublicOptions() {
    if (primary == true) {
      throw UnsupportedError(
        'primary: true requires PrimaryScrollController support, which is not yet implemented.',
      );
    }
    if (physics != null) {
      throw UnsupportedError(
        'Custom ScrollPhysics are not yet supported by Natively native scrolling.',
      );
    }
    if (dragStartBehavior != DragStartBehavior.start) {
      throw UnsupportedError('DragStartBehavior.down is not yet supported.');
    }
    if (clipBehavior != Clip.hardEdge) {
      throw UnsupportedError(
        'SingleChildScrollView currently supports only Clip.hardEdge.',
      );
    }
    if (hitTestBehavior != HitTestBehavior.opaque) {
      throw UnsupportedError(
        'Custom SingleChildScrollView hitTestBehavior is not yet supported.',
      );
    }
    if (restorationId != null) {
      throw UnsupportedError('Scroll restoration is not yet supported.');
    }
    if (keyboardDismissBehavior != null) {
      throw UnsupportedError(
        'ScrollViewKeyboardDismissBehavior is not yet supported.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    _validatePublicOptions();
    return _NativelySingleChildScrollView(
      scrollDirection: scrollDirection,
      reverse: reverse,
      padding: padding,
      controller: controller,
      child: child,
    );
  }
}

/// Internal native host used by the Flutter-compatible public wrapper above.
class _NativelySingleChildScrollView extends NativeControl {
  const _NativelySingleChildScrollView({
    required this.scrollDirection,
    required this.reverse,
    required this.padding,
    required this.controller,
    super.child,
  });

  final Axis scrollDirection;
  final bool reverse;
  final EdgeInsetsGeometry? padding;
  final ScrollController? controller;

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
      'reverse': NativeValue.bool(reverse),
      'scrollbarVisible': NativeValue.bool(scrollbarVisible),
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
class SingleChildScrollViewElement extends NativeControlElement
    implements ScrollPosition {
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
