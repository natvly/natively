// ScrollController and ScrollPosition abstraction for Natively.
//
// Conforms to docs/MODULE_BOUNDARIES.md, ADR-0017, and the Flutter baseline.

import 'curves.dart';

/// Signature for callbacks that report changes without arguments.
typedef VoidCallback = void Function();

/// Largest duration representable by the native animated-scroll wire record.
const int maxNativeScrollAnimationDurationMicros = 0xFFFFFFFF;

/// Abstract representation of the scroll position of a single scrollable widget.
abstract interface class ScrollPosition {
  /// The current scroll offset in logical units.
  double get pixels;

  /// The maximum in-bounds scroll offset in logical units.
  double get maxScrollExtent;

  /// Jumps the scroll offset immediately to [value] without animation.
  void jumpTo(double value);

  /// Animates the scroll offset from its current value to the given [to] value.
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
/// In Phase 11, [ScrollController] manages a single attached [ScrollPosition].
/// Accessing [offset] or invoking [jumpTo]/[animateTo] before attachment throws a [StateError].
class ScrollController {
  /// Creates a [ScrollController].
  ScrollController({this.initialScrollOffset = 0.0});

  /// The initial scroll offset to use when first attaching.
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
  /// Throws [StateError] if not attached or disposed.
  void jumpTo(double value) {
    position.jumpTo(value);
  }

  /// Animates the scroll offset from its current value to the given [offset] value.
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
  void detach(ScrollPosition position) {
    if (identical(_position, position)) {
      _position = null;
    }
  }

  /// Registers a closure to be called when the scroll position changes.
  void addListener(VoidCallback listener) {
    if (_isDisposed) {
      throw StateError('Cannot add listener to a disposed ScrollController.');
    }
    _listeners.add(listener);
  }

  /// Removes a previously registered closure.
  void removeListener(VoidCallback listener) {
    _listeners.remove(listener);
  }

  /// Notifies all registered listeners.
  void notifyListeners() {
    if (_isDisposed) return;
    for (final listener in List.of(_listeners)) {
      listener();
    }
  }

  /// Discards any resources used by the controller.
  void dispose() {
    if (_isDisposed) return;
    final attachedPosition = _position;
    attachedPosition?.detachController(this);
    _position = null;
    _listeners.clear();
    _isDisposed = true;
  }
}
