// ScrollController and ScrollPosition abstraction for Natively.
//
// Conforms to docs/MODULE_BOUNDARIES.md and ADR-0017.

import 'package:natively_foundation/natively_foundation.dart'
    show reportFrameworkError;

import 'curves.dart';

/// Signature for callbacks that report changes without arguments.
typedef VoidCallback = void Function();

/// Largest duration, in microseconds, representable by the native
/// animated-scroll wire record.
///
/// [ScrollController.animateTo] throws an [ArgumentError] for a longer
/// duration.
const int maxNativeScrollAnimationDurationMicros = 0xFFFFFFFF;

/// Abstract representation of the scroll position of a single scrollable widget.
///
/// The mounted `SingleChildScrollView`, `ListView` or `GridView` is the
/// position; obtain it through [ScrollController.position].
///
/// Offsets are logical and the same on iOS and Android: 0.0 is the start edge
/// and [maxScrollExtent] the end edge. The start edge is the top for a
/// vertical view and the leading edge for a horizontal view (left in a
/// left-to-right [Directionality], right in a right-to-left one), and is
/// inverted when the view's `reverse` is `true`.
abstract interface class ScrollPosition {
  /// The current scroll offset in logical units.
  ///
  /// Updated from native scroll events while the user scrolls, and
  /// immediately when [jumpTo] is called.
  double get pixels;

  /// The maximum in-bounds scroll offset in logical units.
  ///
  /// The content extent minus the viewport extent, or 0.0 when the content
  /// fits or the view has not been laid out yet. For a `ListView` without
  /// `itemExtent` this is based partly on estimated child extents and can
  /// change as children are measured.
  double get maxScrollExtent;

  /// Jumps the scroll offset immediately to [value] without animation.
  ///
  /// [value] is clamped to the range 0.0 to [maxScrollExtent]. Any in-flight
  /// [animateTo] is cancelled and its future completes.
  void jumpTo(double value);

  /// Animates the scroll offset from its current value to the given [to] value.
  ///
  /// [to] is clamped to the range 0.0 to [maxScrollExtent]. See
  /// [ScrollController.animateTo] for the accepted durations, curves and
  /// completion rules.
  Future<void> animateTo(
    double to, {
    required Duration duration,
    required Curve curve,
  });

  /// Detaches [controller] when the controller itself is disposed.
  ///
  /// Implementations must cancel controller-owned in-flight activity and stop
  /// retaining the controller without disposing the scrollable position itself.
  void detachController(ScrollController controller);

  /// Notifies attached listeners that the scroll position has changed.
  void notifyListeners();
}

/// Controls a scrollable widget.
///
/// Pass a controller to a `SingleChildScrollView`, `ListView` or `GridView`
/// to read its offset, listen for scrolling, and scroll it from code. A
/// controller is attached to at most one [ScrollPosition] at a time; one
/// controller cannot drive several scroll views.
///
/// Accessing [position] or [offset], or calling [jumpTo] or [animateTo],
/// before the controller is attached or after it is disposed throws a
/// [StateError]. Use [hasClients] to check first.
///
/// While a controller is attached, the native host reports the user's
/// scrolling to Dart and listeners added with [addListener] are called; the
/// reports are coalesced to at most the display cadence. Listener calls do not
/// rebuild the tree. Without a controller the native host sends no scroll
/// events at all.
///
/// Programmatic scrolling is sent to the native host as part of the next
/// native commit. If that commit fails it is retried, and [offset] reverts to
/// the last confirmed value until it succeeds.
///
/// The controller does not save and restore the offset when a scroll view is
/// recreated.
///
/// Call [dispose] when the controller is no longer needed.
class ScrollController {
  /// Creates a [ScrollController].
  ///
  /// [initialScrollOffset] defaults to 0.0.
  ScrollController({this.initialScrollOffset = 0.0});

  /// The scroll offset applied each time this controller is attached to a
  /// scroll view.
  ///
  /// Applied to the native scroll host after the view's first layout, clamped
  /// to the range 0.0 to the view's maximum scroll extent. An offset of 0.0 is
  /// also applied, so a newly attached controller never inherits an earlier
  /// native offset.
  ///
  /// Exception: a `ListView` or `GridView` with `keepsEndVisible: true` and an
  /// [initialScrollOffset] of 0.0 opens at its end instead.
  final double initialScrollOffset;

  final Set<VoidCallback> _listeners = {};
  ScrollPosition? _position;
  bool _isDisposed = false;

  /// Whether this controller has been disposed.
  bool get isDisposed => _isDisposed;

  /// Whether any scroll positions are attached to this controller.
  bool get hasClients => _position != null;

  /// Whether any listeners are currently registered on this controller.
  bool get hasListeners => _listeners.isNotEmpty;

  /// The attached [ScrollPosition].
  ///
  /// Throws [StateError] if this controller is disposed or not attached.
  ScrollPosition get position {
    if (_isDisposed) {
      throw StateError('Cannot use a ScrollController that has been disposed.');
    }
    if (_position == null) {
      throw StateError(
        'ScrollController not attached to any scroll views. '
        'Cannot access position or offset before attachment.',
      );
    }
    return _position!;
  }

  /// The current scroll offset of the attached scroll position.
  ///
  /// Throws [StateError] if not attached or disposed.
  double get offset => position.pixels;

  /// Immediately updates the scroll offset to [value].
  ///
  /// [value] is clamped to the range 0.0 to the maximum scroll extent.
  /// [offset] and listeners update immediately; the native host moves when
  /// the change is committed. Any in-flight [animateTo] is cancelled and its
  /// future completes. On a `ListView` or `GridView`, the children at the
  /// destination are built before the jump is committed, and a non-finite
  /// [value] throws an [ArgumentError].
  ///
  /// Throws [StateError] if not attached or disposed.
  void jumpTo(double value) {
    position.jumpTo(value);
  }

  /// Animates the scroll offset from its current value to the given [offset] value.
  ///
  /// The animation runs natively: on iOS it is driven by a display link and
  /// on Android by a value animator. [offset] is clamped to the range 0.0 to
  /// the maximum scroll extent. A [duration] of zero behaves like [jumpTo].
  ///
  /// [curve] must be one of `Curves.linear`, `Curves.ease`, `Curves.easeIn`,
  /// `Curves.easeOut` or `Curves.easeInOut`.
  ///
  /// The returned future completes when the native animation finishes, when
  /// the user touches the scroll view (which stops the animation at its
  /// current position), when another [animateTo] or [jumpTo] replaces it, or
  /// when the controller is detached or disposed. It never completes with an
  /// error.
  ///
  /// Throws [StateError] if this controller is disposed or not attached to any scroll views.
  /// Throws [ArgumentError] if [offset] is not finite, if [duration] is negative
  /// or exceeds the native uint32-microsecond wire limit, or if [curve] is an
  /// unsupported curve.
  Future<void> animateTo(
    double offset, {
    required Duration duration,
    required Curve curve,
  }) {
    if (_isDisposed) {
      throw StateError('Cannot use a ScrollController that has been disposed.');
    }
    if (_position == null) {
      throw StateError(
        'ScrollController not attached to any scroll views. '
        'Cannot animate scroll offset before attachment.',
      );
    }
    if (offset.isNaN || offset.isInfinite) {
      throw ArgumentError.value(
        offset,
        'offset',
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
    curveToWireId(curve);
    return position.animateTo(offset, duration: duration, curve: curve);
  }

  /// Attaches [position] to this controller.
  ///
  /// Called by the scroll view when it mounts with this controller;
  /// applications do not normally call it. Attaching the same position again
  /// has no effect.
  ///
  /// Throws [StateError] if this controller is disposed or already attached to
  /// a different position.
  void attach(ScrollPosition position) {
    if (_isDisposed) {
      throw StateError(
        'Cannot attach a ScrollController that has been disposed.',
      );
    }
    if (_position != null && !identical(_position, position)) {
      throw StateError(
        'ScrollController is already attached to a scroll position. '
        'Phase 11 supports single-position attachment.',
      );
    }
    _position = position;
  }

  /// Detaches [position] from this controller.
  ///
  /// Called by the scroll view when it unmounts or its controller is
  /// replaced. Does nothing if [position] is not the attached position.
  void detach(ScrollPosition position) {
    if (identical(_position, position)) {
      _position = null;
    }
  }

  /// Registers a closure to be called when the scroll position changes.
  ///
  /// The closure runs for user scrolling reported by the native host and for
  /// programmatic changes. Adding the same closure twice registers it once.
  ///
  /// Throws [StateError] if this controller is disposed.
  void addListener(VoidCallback listener) {
    if (_isDisposed) {
      throw StateError('Cannot add listener to a disposed ScrollController.');
    }
    _listeners.add(listener);
  }

  /// Removes a previously registered closure.
  ///
  /// Does nothing if [listener] is not registered.
  void removeListener(VoidCallback listener) {
    _listeners.remove(listener);
  }

  /// Notifies all registered listeners.
  ///
  /// Called by the attached position when the offset changes. Listeners added
  /// or removed during notification take effect from the next notification.
  /// Does nothing after [dispose].
  @pragma('vm:notify-debugger-on-exception')
  void notifyListeners() {
    if (_isDisposed) return;
    for (final listener in List.of(_listeners)) {
      try {
        listener();
      } catch (error, stack) {
        reportFrameworkError(
          'scroll listener notification',
          error,
          stack,
          context: 'Controller: ${Error.safeToString(this)}',
        );
      }
    }
  }

  /// Discards any resources used by the controller.
  ///
  /// Detaches the attached position, completes any in-flight [animateTo]
  /// future, stops the native animation at the current offset without
  /// recreating the scroll view, and removes all listeners. Calling [dispose]
  /// again has no effect. After disposal, [isDisposed] is `true` and the
  /// controller cannot be attached or used.
  void dispose() {
    if (_isDisposed) return;
    final attachedPosition = _position;
    attachedPosition?.detachController(this);
    _position = null;
    _listeners.clear();
    _isDisposed = true;
  }
}

/// Page-unit operations on the existing mounted scroll position.
abstract interface class NativelyPagePosition implements ScrollPosition {
  bool get isPageViewport;
  double? get page;

  void jumpToPage(int page);

  Future<void> animateToPage(
    int page, {
    required Duration duration,
    required Curve curve,
  });
}

/// Controls one [PageView] in page units.
class PageController extends ScrollController {
  PageController({this.initialPage = 0}) {
    if (initialPage < 0) throw ArgumentError.value(initialPage, 'initialPage');
  }

  final int initialPage;

  /// Fractional progress through the current viewport, in logical page order.
  ///
  /// Returns null before the attached viewport has a positive extent.
  double? get page => (position as NativelyPagePosition).page;

  @override
  void attach(ScrollPosition position) {
    if (position is! NativelyPagePosition || !position.isPageViewport) {
      throw ArgumentError('A PageController attaches to a PageView.');
    }
    super.attach(position);
  }

  void jumpToPage(int page) {
    (position as NativelyPagePosition).jumpToPage(page);
  }

  Future<void> animateToPage(
    int page, {
    required Duration duration,
    required Curve curve,
  }) {
    return (position as NativelyPagePosition).animateToPage(
      page,
      duration: duration,
      curve: curve,
    );
  }

  Future<void> nextPage({required Duration duration, required Curve curve}) {
    return animateToPage(
      (page ?? initialPage).round() + 1,
      duration: duration,
      curve: curve,
    );
  }

  Future<void> previousPage({
    required Duration duration,
    required Curve curve,
  }) {
    return animateToPage(
      (page ?? initialPage).round() - 1,
      duration: duration,
      curve: curve,
    );
  }
}
