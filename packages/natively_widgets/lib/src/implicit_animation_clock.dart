import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';

/// Runtime composition and test harness hook for implicit layout widgets.
/// This file is internal to Natively and does not export an app-facing clock.
class ImplicitAnimationClock {
  ImplicitAnimationClock({
    required this._requestDisplayFrame,
    required this._scheduleTurn,
  });

  final VoidCallback? _requestDisplayFrame;
  final void Function(VoidCallback) _scheduleTurn;

  final _listeners = <void Function(Duration)>{};
  final _completions = <VoidCallback>{};
  Duration? _lastTimestamp;
  bool _frameRequested = false;
  bool _closed = false;

  bool get canAnimate => _requestDisplayFrame != null;

  void listen(void Function(Duration) listener) {
    if (_closed || !canAnimate || !_listeners.add(listener)) return;
    _requestFrame();
  }

  void unlisten(void Function(Duration) listener) {
    _listeners.remove(listener);
  }

  void _requestFrame() {
    if (_frameRequested || _listeners.isEmpty) return;
    _frameRequested = true;
    _requestDisplayFrame!();
  }

  /// A null sample consumes the pulse without ticking while the engine is busy.
  void advance(Duration? timestamp) {
    if (_closed || !_frameRequested) return;
    _frameRequested = false;
    final previous = _lastTimestamp;
    if (timestamp != null && (previous == null || timestamp > previous)) {
      _lastTimestamp = timestamp;
      for (final listener in _listeners.toList()) {
        if (_listeners.contains(listener)) listener(timestamp);
      }
    }
    _requestFrame();
  }

  void afterNextCommit(VoidCallback callback) {
    if (!_closed) _completions.add(callback);
  }

  void cancelCompletion(VoidCallback callback) {
    _completions.remove(callback);
  }

  void didCommit() {
    if (_closed || _completions.isEmpty) return;
    final committed = _completions.toList();
    _completions.clear();

    for (final callback in committed) {
      _scheduleTurn(() {
        if (!_closed) callback();
      });
    }
  }

  void close() {
    _closed = true;
    _listeners.clear();
    _completions.clear();
  }
}

/// Provides one frame clock to the whole runtime tree, including route scopes.
class ImplicitAnimationClockScope extends InheritedWidget {
  const ImplicitAnimationClockScope({
    required this.clock,
    required super.child,
  });

  final ImplicitAnimationClock clock;

  static ImplicitAnimationClock of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<ImplicitAnimationClockScope>();
    if (scope == null) {
      throw StateError('Implicit layout animation requires a runtime root.');
    }
    return scope.clock;
  }

  @override
  bool updateShouldNotify(ImplicitAnimationClockScope oldWidget) =>
      !identical(clock, oldWidget.clock);
}
