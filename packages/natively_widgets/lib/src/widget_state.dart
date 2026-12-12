import 'package:natively_foundation/natively_foundation.dart';

/// A predicate over a control's style states, independent of native focus/contact.
mixin WidgetStatesConstraint {
  /// Whether this predicate matches the supplied style states.
  bool isSatisfiedBy(Set<WidgetState> states);

  /// Matches only when both constraints match.
  WidgetStatesConstraint operator &(WidgetStatesConstraint other) =>
      _StateCombination(this, other, true);

  /// Matches when either constraint matches.
  WidgetStatesConstraint operator |(WidgetStatesConstraint other) =>
      _StateCombination(this, other, false);

  /// Matches when this constraint does not match.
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

/// Style states a control may report or an application may supply.
///
/// Availability depends on the consuming control; declaring a state does not
/// imply that every native control emits it or lets Dart drive the interaction.
enum WidgetState with WidgetStatesConstraint {
  /// A pointer is over the control.
  hovered,

  /// The control has focus; setting this style state does not request focus.
  focused,

  /// The control is being activated.
  pressed,

  /// The control is being dragged.
  dragged,

  /// The control represents the selected choice.
  selected,

  /// Content has scrolled beneath the control.
  scrolledUnder,

  /// The control cannot be activated.
  disabled,

  /// The control represents an error condition.
  error;

  /// Matches every state set, including the empty set; use last in ordered maps.
  static const WidgetStatesConstraint any = _AnyState();

  @override
  bool isSatisfiedBy(Set<WidgetState> states) => states.contains(this);
}

/// Resolves a style value for the supplied set of control states.
///
/// The callback computes configuration; it does not request native focus or
/// synthesize a pressed/hovered interaction.
typedef WidgetPropertyResolver<T> = T Function(Set<WidgetState> states);

/// Ordered constraints and values consumed by [WidgetStateMapper].
///
/// The first matching entry wins. Put specific constraints before a
/// [WidgetState.any] fallback.
typedef WidgetStateMap<T> = Map<WidgetStatesConstraint, T>;

/// A style value resolved from a set of [WidgetState] values.
///
/// Use [WidgetStatePropertyAll] for a constant, [resolveWith] for a callback,
/// or [WidgetStateProperty.fromMap] for ordered constraints. A consuming native
/// control still validates its admitted style fields and state mappings; this
/// value abstraction does not imply every state is emitted by every control.
abstract class WidgetStateProperty<T> {
  const WidgetStateProperty();

  /// Resolves the first matching constraint in the retained map's iteration order.
  /// See [WidgetStateMapper] for unmatched-state behavior.
  const factory WidgetStateProperty.fromMap(WidgetStateMap<T> map) =
      WidgetStateMapper<T>;

  /// Computes a value for the current state set without changing native state.
  T resolve(Set<WidgetState> states);

  /// Resolves a state property, or returns an ordinary value unchanged.
  static T resolveAs<T>(T value, Set<WidgetState> states) =>
      value is WidgetStateProperty<T> ? value.resolve(states) : value;

  /// Calls the resolver whenever a consumer requests a value for its state set.
  static WidgetStateProperty<T> resolveWith<T>(
    WidgetPropertyResolver<T> callback,
  ) => _ResolvedStateProperty(callback);

  /// Returns the same value regardless of the state set.
  static WidgetStateProperty<T> all<T>(T value) =>
      WidgetStatePropertyAll(value);

  /// Resolves each endpoint for the same states, then calls [lerpFunction].
  /// Returns null when both properties are null; does not clamp [t].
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

/// Resolves the first matching entry in a [WidgetStateMap], in iteration order.
///
/// If nothing matches, nullable T returns null; non-nullable T throws
/// [ArgumentError]. Supply a final [WidgetState.any] entry for a total mapping.
/// The map is retained, not copied; keep it stable while the style is in use.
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

/// Returns the same [value] for every state set, including the empty set.
///
/// Use this when a style field does not vary with control state. This describes
/// a value only; it does not disable the native control's own interaction.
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
  /// Copies the initial states, or starts empty. The caller owns disposal.
  WidgetStatesController([Set<WidgetState>? value]) : super({...?value});

  /// Adds or removes one state and notifies only if membership changed.
  /// Prefer this to mutating [value] directly, which does not notify listeners.
  void update(WidgetState state, bool add) {
    if (add ? value.add(state) : value.remove(state)) notifyListeners();
  }
}
