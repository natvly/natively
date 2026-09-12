// Native node identity and allocation strategy for Natively.
//
// Conforms to docs/NODE_MODEL.md, docs/MODULE_BOUNDARIES.md, and ARCHITECTURE.md.

/// Strongly typed immutable logical identifier for a native node.
///
/// A [NativeNodeId] represents a platform-neutral persistent native entity.
/// It is:
/// - strictly decoupled from Dart object identity and `hashCode`
/// - independent of host platform pointers (`UIView*`, `jobject`, etc.)
/// - deterministic in equality and hashing so it can be safely used in Sets and Maps
/// - ordered by its numerical value for deterministic mutation processing.
class NativeNodeId implements Comparable<NativeNodeId> {
  /// Creates a [NativeNodeId] with the given non-negative integer [value]
  /// and an optional [debugLabel].
  const NativeNodeId(this.value, {this.debugLabel})
    : assert(value >= 0, 'NativeNodeId value must be non-negative: $value');

  /// The underlying numerical identifier.
  final int value;

  /// An optional label used for diagnostics and debugging.
  ///
  /// Does not participate in equality or hashing.
  final String? debugLabel;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is NativeNodeId && other.value == value);

  @override
  int get hashCode => value.hashCode;

  @override
  int compareTo(NativeNodeId other) => value.compareTo(other.value);

  @override
  String toString() => debugLabel != null
      ? 'NativeNodeId($value, "$debugLabel")'
      : 'NativeNodeId($value)';
}

/// Explicit allocator for [NativeNodeId] instances.
///
/// NativeNodeId allocation is scoped to an engine or materialisation lifetime.
/// Allocator instances are independent, avoiding process-global static counters
/// that cause tests or concurrent engines to become order-dependent.
class NativeNodeIdAllocator {
  /// Creates an allocator starting at [initialId].
  NativeNodeIdAllocator({int initialId = 0})
    : assert(initialId >= 0, 'initialId must be non-negative: $initialId'),
      _nextId = initialId;

  int _nextId;

  /// Allocates the next unique [NativeNodeId] in this allocator's lifetime.
  NativeNodeId allocate({String? debugLabel}) {
    final id = NativeNodeId(_nextId++, debugLabel: debugLabel);
    return id;
  }

  /// The next integer value that will be allocated.
  int get nextIdValue => _nextId;

  /// Resets the counter back to [id].
  ///
  /// Should only be used when resetting the entire engine/host lifecycle (e.g. hot restart).
  void reset({int id = 0}) {
    assert(id >= 0, 'id must be non-negative: $id');
    _nextId = id;
  }
}
