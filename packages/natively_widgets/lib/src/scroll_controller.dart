// ScrollController and ScrollPosition abstraction for Natively.
//
// Conforms to docs/MODULE_BOUNDARIES.md, ADR-0017, and the Flutter baseline.

/// Signature for callbacks that report changes without arguments.
typedef VoidCallback = void Function();

/// Abstract representation of the scroll position of a single scrollable widget.
abstract interface class ScrollPosition {
  /// The current scroll offset in logical units.
  double get pixels;

  /// The maximum in-bounds scroll offset in logical units.
  double get maxScrollExtent;

  /// Jumps the scroll offset immediately to [value] without animation.
  void jumpTo(double value);

  /// Notifies attached listeners that the scroll position has changed.
  void notifyListeners();
}

/// Controls a scrollable widget.
///
/// In Phase 11, [ScrollController] manages a single attached [ScrollPosition].
/// Accessing [offset] or invoking [jumpTo] before attachment throws a [StateError].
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
    _isDisposed = true;
    _listeners.clear();
    _position = null;
  }
}
