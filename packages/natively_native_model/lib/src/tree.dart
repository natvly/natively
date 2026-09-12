// Platform-neutral native tree snapshot for Natively.
//
// Conforms to docs/NODE_MODEL.md and ARCHITECTURE.md.

import 'id.dart';
import 'node.dart';

/// Immutable snapshot of the platform-neutral desired native logical tree.
///
/// Used as the input and output for native-state diffing. Previous committed
/// snapshots are compared against next desired snapshots to produce
/// canonical [MutationBatch]es.
class NativeTreeSnapshot {
  /// Creates an immutable [NativeTreeSnapshot].
  NativeTreeSnapshot({this.rootId, Map<NativeNodeId, NativeNode>? nodes})
    : nodes = nodes == null ? const {} : Map.unmodifiable(Map.from(nodes)) {
    validateInvariants();
  }

  /// Creates an empty native tree snapshot.
  const NativeTreeSnapshot.empty() : rootId = null, nodes = const {};

  /// The root node identifier of this tree, or `null` if the tree is empty.
  final NativeNodeId? rootId;

  /// All native nodes contained in this snapshot, keyed by [NativeNodeId].
  final Map<NativeNodeId, NativeNode> nodes;

  /// Whether this tree contains no nodes.
  bool get isEmpty => rootId == null || nodes.isEmpty;

  /// Whether this tree contains at least one node.
  bool get isNotEmpty => !isEmpty;

  /// Total number of native nodes in this snapshot.
  int get nodeCount => nodes.length;

  /// The root [NativeNode] if present.
  NativeNode? get rootNode => rootId != null ? nodes[rootId] : null;

  /// Retrieves the [NativeNode] with the given [id], or `null` if absent.
  NativeNode? operator [](NativeNodeId id) => nodes[id];

  /// Returns whether a node with [id] exists in this snapshot.
  bool contains(NativeNodeId id) => nodes.containsKey(id);

  /// Creates a new [NativeTreeSnapshot] sharing unchanged nodes with this snapshot,
  /// replacing or inserting [upsertNodes] and removing [removeNodeIds].
  ///
  /// Unchanged [NativeNode] instances from this snapshot are preserved by reference
  /// (structural sharing), avoiding full-tree node reallocation.
  NativeTreeSnapshot update({
    Iterable<NativeNode>? upsertNodes,
    Iterable<NativeNodeId>? removeNodeIds,
    NativeNodeId? newRootId,
  }) {
    final nextNodes = Map<NativeNodeId, NativeNode>.of(nodes);
    if (removeNodeIds != null) {
      for (final id in removeNodeIds) {
        nextNodes.remove(id);
      }
    }
    if (upsertNodes != null) {
      for (final node in upsertNodes) {
        nextNodes[node.id] = node;
      }
    }
    return NativeTreeSnapshot(
      rootId: newRootId ?? (nextNodes.isEmpty ? null : rootId),
      nodes: nextNodes,
    );
  }

  /// Validates structural integrity invariants of this snapshot.
  ///
  /// Throws [StateError] or [ArgumentError] if an invariant is violated:
  /// - root node must exist if [rootId] is specified
  /// - empty tree cannot specify a [rootId]
  /// - all child IDs must reference nodes that exist in this snapshot
  /// - child [parentId] must match parent [id]
  /// - no cyclic relationships
  void validateInvariants() {
    if (rootId == null) {
      if (nodes.isNotEmpty) {
        throw StateError(
          'NativeTreeSnapshot has null rootId but contains ${nodes.length} nodes.',
        );
      }
      return;
    }

    if (!nodes.containsKey(rootId)) {
      throw StateError(
        'NativeTreeSnapshot rootId ($rootId) is not present in nodes map.',
      );
    }

    final visited = <NativeNodeId>{};
    for (final entry in nodes.entries) {
      final key = entry.key;
      final node = entry.value;

      if (key != node.id) {
        throw StateError(
          'NativeTreeSnapshot node key $key does not match node.id ${node.id}.',
        );
      }

      // Validate parent relationship
      if (node.id == rootId) {
        if (node.parentId != null) {
          throw StateError(
            'Root node (${node.id}) must have null parentId, but had: ${node.parentId}',
          );
        }
      } else {
        if (node.parentId == null) {
          throw StateError(
            'Non-root node (${node.id}) must specify a parentId.',
          );
        }
        if (!nodes.containsKey(node.parentId)) {
          throw StateError(
            'Node (${node.id}) references unknown parentId: ${node.parentId}',
          );
        }
        final parent = nodes[node.parentId]!;
        if (!parent.children.contains(node.id)) {
          throw StateError(
            'Node (${node.id}) has parentId ${node.parentId}, but parent does not contain it in its children list.',
          );
        }
      }

      // Validate child relationships
      final childSet = <NativeNodeId>{};
      for (final childId in node.children) {
        if (!childSet.add(childId)) {
          throw StateError(
            'Node (${node.id}) contains duplicate child id: $childId',
          );
        }
        if (!nodes.containsKey(childId)) {
          throw StateError(
            'Node (${node.id}) references non-existent child: $childId',
          );
        }
      }
    }

    // Cycle detection from root
    void traverse(NativeNodeId current) {
      if (!visited.add(current)) {
        throw StateError(
          'Cycle detected in NativeTreeSnapshot at node $current',
        );
      }
      final currentObj = nodes[current]!;
      for (final child in currentObj.children) {
        traverse(child);
      }
    }

    traverse(rootId!);

    if (visited.length != nodes.length) {
      final disconnected = nodes.keys.toSet().difference(visited);
      throw StateError(
        'NativeTreeSnapshot contains disconnected nodes not reachable from root: $disconnected',
      );
    }
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! NativeTreeSnapshot) return false;
    if (other.rootId != rootId) return false;
    if (other.nodes.length != nodes.length) return false;
    for (final entry in nodes.entries) {
      if (other.nodes[entry.key] != entry.value) return false;
    }
    return true;
  }

  @override
  int get hashCode {
    var nodesHash = 0;
    for (final entry in nodes.entries) {
      nodesHash ^= Object.hash(entry.key, entry.value);
    }
    return Object.hash(rootId, nodesHash);
  }

  @override
  String toString() =>
      'NativeTreeSnapshot(root: $rootId, nodeCount: ${nodes.length})';
}
