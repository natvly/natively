// Key abstractions for Natively.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

/// A [Key] is an identifier for widgets and elements.
///
/// A new widget will only be used to update an existing element if its key is
/// the same as the key of the current widget associated with the element.
abstract class Key {
  /// Construct a [ValueKey<String>] with the given [String].
  const factory Key(String value) = ValueKey<String>;

  /// Default constructor, used by subclasses.
  const Key.empty();
}

/// A key that is not a global key.
///
/// Keys must be unique amongst the elements with the same parent.
abstract class LocalKey extends Key {
  /// Default constructor for subclasses.
  const LocalKey() : super.empty();
}

/// A key that uses a value of a particular type to identify itself.
///
/// A [ValueKey<T>] is equal to another [ValueKey<T>] if, and only if, their
/// values are equal according to [operator ==].
class ValueKey<T> extends LocalKey {
  /// Creates a key that delegates its [operator ==] to the given [value].
  const ValueKey(this.value);

  /// The value to which this key delegates its [operator ==].
  final T value;

  @override
  bool operator ==(Object other) {
    if (other.runtimeType != runtimeType) {
      return false;
    }
    return other is ValueKey<T> && other.value == value;
  }

  @override
  int get hashCode => Object.hash(runtimeType, value);

  @override
  String toString() {
    final valueString = T == String ? "<'$value'>" : '<$value>';
    if (runtimeType == _TypeOf<ValueKey<T>>) {
      return '[$valueString]';
    }
    return '[$T $valueString]';
  }
}

typedef _TypeOf<T> = T;
