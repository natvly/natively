import 'package:natively_foundation/natively_foundation.dart';

/// A predicate over a control's style states, independent of native focus/contact.
mixin WidgetStatesConstraint {
  bool isSatisfiedBy(Set<WidgetState> states);

  WidgetStatesConstraint operator &(WidgetStatesConstraint other) =>
      _StateCombination(this, other, true);

  WidgetStatesConstraint operator |(WidgetStatesConstraint other) =>
      _StateCombination(this, other, false);

  WidgetStatesConstraint operator ~() => _StateNegation(this);
}

class _StateCombination with WidgetStatesConstraint {
  const _StateCombination(this.first, this.second, this.conjunction);

  final WidgetStatesConstraint first;
  final WidgetStatesConstraint second;
  final bool conjunction;

  @override
  bool isSatisfiedBy(Set<WidgetState> states) => conjunction
      ? first.isSatisfiedBy(states) && second.isSatisfiedBy(states)
      : first.isSatisfiedBy(states) || second.isSatisfiedBy(states);

  @override
  bool operator ==(Object other) =>
      other is _StateCombination &&
      first == other.first &&
      second == other.second &&
      conjunction == other.conjunction;

  @override
  int get hashCode => Object.hash(first, second, conjunction);
}

class _StateNegation with WidgetStatesConstraint {
  const _StateNegation(this.constraint);

  final WidgetStatesConstraint constraint;

  @override
  bool isSatisfiedBy(Set<WidgetState> states) =>
      !constraint.isSatisfiedBy(states);

  @override
  bool operator ==(Object other) =>
      other is _StateNegation && constraint == other.constraint;

  @override
  int get hashCode => constraint.hashCode;
}

class _AnyState with WidgetStatesConstraint {
  const _AnyState();

  @override
  bool isSatisfiedBy(Set<WidgetState> states) => true;
}

/// Native controls report intrinsic interaction states through existing events.
enum WidgetState with WidgetStatesConstraint {
  hovered,
  focused,
  pressed,
  dragged,
  selected,
  scrolledUnder,
  disabled,
  error;

  static const WidgetStatesConstraint any = _AnyState();

  @override
  bool isSatisfiedBy(Set<WidgetState> states) => states.contains(this);
}

typedef WidgetPropertyResolver<T> = T Function(Set<WidgetState> states);
typedef WidgetStateMap<T> = Map<WidgetStatesConstraint, T>;

abstract class WidgetStateProperty<T> {
  const WidgetStateProperty();

  const factory WidgetStateProperty.fromMap(WidgetStateMap<T> map) =
      WidgetStateMapper<T>;

  T resolve(Set<WidgetState> states);

  static T resolveAs<T>(T value, Set<WidgetState> states) =>
      value is WidgetStateProperty<T> ? value.resolve(states) : value;

  static WidgetStateProperty<T> resolveWith<T>(
    WidgetPropertyResolver<T> callback,
  ) => _ResolvedStateProperty(callback);

  static WidgetStateProperty<T> all<T>(T value) =>
      WidgetStatePropertyAll(value);

  static WidgetStateProperty<T?>? lerp<T>(
    WidgetStateProperty<T>? a,
    WidgetStateProperty<T>? b,
    double t,
    T? Function(T?, T?, double) lerpFunction,
  ) {
    if (a == null && b == null) return null;
    return resolveWith(
      (states) => lerpFunction(a?.resolve(states), b?.resolve(states), t),
    );
  }
}

class _ResolvedStateProperty<T> extends WidgetStateProperty<T> {
  const _ResolvedStateProperty(this.resolver);

  final WidgetPropertyResolver<T> resolver;

  @override
  T resolve(Set<WidgetState> states) => resolver(states);
}

class WidgetStateMapper<T> extends WidgetStateProperty<T> {
  const WidgetStateMapper(this._map);

  final WidgetStateMap<T> _map;

  @override
  T resolve(Set<WidgetState> states) {
    for (final entry in _map.entries) {
      if (entry.key.isSatisfiedBy(states)) return entry.value;
    }
    if (null is T) return null as T;
    throw ArgumentError('No WidgetStateMap entry matches $states.');
  }

  @override
  bool operator ==(Object other) =>
      other is WidgetStateMapper<T> &&
      _map.length == other._map.length &&
      _map.entries.every(
        (entry) =>
            other._map.containsKey(entry.key) &&
            other._map[entry.key] == entry.value,
      );

  @override
  int get hashCode => Object.hashAllUnordered(
    _map.entries.map((entry) => Object.hash(entry.key, entry.value)),
  );
}

class WidgetStatePropertyAll<T> extends WidgetStateProperty<T> {
  const WidgetStatePropertyAll(this.value);

  final T value;

  @override
  T resolve(Set<WidgetState> states) => value;

  @override
  bool operator ==(Object other) =>
      other.runtimeType == runtimeType &&
      other is WidgetStatePropertyAll<T> &&
      value == other.value;

  @override
  int get hashCode => value.hashCode;
}

/// Caller-owned style state; adding focused does not request native focus.
class WidgetStatesController extends ValueNotifier<Set<WidgetState>> {
  WidgetStatesController([Set<WidgetState>? value]) : super({...?value});

  void update(WidgetState state, bool add) {
    if (add ? value.add(state) : value.remove(state)) notifyListeners();
  }
}
