// Platform-neutral listener and notifier abstractions for Natively.
//
// Conforms to docs/MODULE_BOUNDARIES.md, docs/API_FIDELITY.md, and the Flutter baseline.

import 'errors.dart';

/// Signature for callbacks that report changes without arguments.
typedef VoidCallback = void Function();

/// Signature for callbacks that report that an underlying value has changed.
typedef ValueChanged<T> = void Function(T value);

/// Signature for callbacks when a gesture tap occurs.
typedef GestureTapCallback = void Function();

/// An object that maintains a list of listeners.
abstract interface class Listenable {
  /// Registers a closure to be called when the object notifies its listeners.
  void addListener(VoidCallback listener);

  /// Removes a previously registered closure from the list of closures that the
  /// object notifies.
  void removeListener(VoidCallback listener);
}

/// An interface for subclasses of [Listenable] that expose a [value].
abstract interface class ValueListenable<T> implements Listenable {
  /// The current value of the object.
  T get value;
}

/// A class that can be extended or mixed in that provides a change notification
/// API using [VoidCallback] for notifications.
mixin class ChangeNotifier implements Listenable {
  final List<VoidCallback> _listeners = <VoidCallback>[];
  bool _isDisposed = false;

  /// Whether this notifier has been disposed.
  bool get isDisposed => _isDisposed;

  /// Whether any listeners are currently registered on this notifier.
  bool get hasListeners => _listeners.isNotEmpty;

  @override
  void addListener(VoidCallback listener) {
    if (_isDisposed) {
      throw StateError('Cannot add a listener to a disposed ChangeNotifier.');
    }
    // Flutter permits duplicate registrations. Each add must be paired with a
    // remove before the callback stops being observed.
    _listeners.add(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    final index = _listeners.indexOf(listener);
    if (index != -1) {
      _listeners.removeAt(index);
    }
  }

  /// Notifies all registered listeners.
  ///
  /// Call this method whenever the object changes, to notify any clients the
  /// object may have.
  @pragma('vm:notify-debugger-on-exception')
  void notifyListeners() {
    if (_isDisposed) {
      throw StateError('Cannot notify listeners on a disposed ChangeNotifier.');
    }
    if (_listeners.isEmpty) return;

    // Create a local snapshot in case listeners mutate the listener set.
    final localListeners = List<VoidCallback>.of(_listeners);
    for (final listener in localListeners) {
      if (_listeners.contains(listener)) {
        try {
          listener();
        } catch (error, stack) {
          reportFrameworkError(
            'listener notification',
            error,
            stack,
            context: 'Notifier: ${Error.safeToString(this)}',
          );
        }
      }
    }
  }

  /// Discards any resources used by the object.
  ///
  /// After this is called, the object is not in a usable state and should be
  /// discarded.
  void dispose() {
    _isDisposed = true;
    _listeners.clear();
  }
}

/// A [ChangeNotifier] that holds a single value.
///
/// When [value] is replaced with something that is not equal to the old
/// value as evaluated by the equality operator ==, this class notifies its
/// listeners.
class ValueNotifier<T> extends ChangeNotifier implements ValueListenable<T> {
  /// Creates a [ValueNotifier] that wraps this value.
  ValueNotifier(this._value);

  T _value;

  @override
  T get value => _value;

  /// Replaces the value and notifies listeners only when it compares unequal
  /// to the previous value. In-place mutations do not notify listeners.
  set value(T newValue) {
    if (_value == newValue) return;
    _value = newValue;
    notifyListeners();
  }

  @override
  String toString() => '${objectRuntimeType(this, 'ValueNotifier')}($value)';
}

/// Helper function to get an object's runtime type for toString.
String objectRuntimeType(Object object, String fallback) {
  try {
    return object.runtimeType.toString();
  } catch (_) {
    return fallback;
  }
}
