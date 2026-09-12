// Platform-neutral native event descriptor for Natively.
//
// Conforms to docs/NODE_MODEL.md, docs/RUNTIME_LIFECYCLE.md, and ARCHITECTURE.md.

import 'id.dart';

/// Platform-neutral descriptor for an event registered on a native node.
///
/// A [NativeEventDescriptor] identifies that a particular native control
/// ([nodeId]) listens for a specific class of platform events ([eventType]).
///
/// Important architectural invariants:
/// - Stores NO Dart closures or function references.
/// - Stores NO native platform pointers or callback tokens.
/// - Deterministic equality and hashing.
/// - Ordered deterministically (by [nodeId], then by [eventType]).
class NativeEventDescriptor implements Comparable<NativeEventDescriptor> {
  /// Creates a [NativeEventDescriptor] for the given [nodeId] and [eventType].
  const NativeEventDescriptor({required this.nodeId, required this.eventType})
    : assert(eventType.length > 0, 'eventType must not be empty');

  /// The native node that owns this event registration.
  final NativeNodeId nodeId;

  /// The semantic event type identifier (e.g. 'tap', 'press', 'valueChange').
  final String eventType;

  @override
  int compareTo(NativeEventDescriptor other) {
    final nodeComparison = nodeId.compareTo(other.nodeId);
    if (nodeComparison != 0) {
      return nodeComparison;
    }
    return eventType.compareTo(other.eventType);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NativeEventDescriptor &&
          other.nodeId == nodeId &&
          other.eventType == eventType);

  @override
  int get hashCode => Object.hash(nodeId, eventType);

  @override
  String toString() => 'NativeEventDescriptor($nodeId, event: "$eventType")';
}
