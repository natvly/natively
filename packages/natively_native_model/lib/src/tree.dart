// Platform-neutral native tree snapshot for Natively.
//
// Conforms to docs/NODE_MODEL.md and ARCHITECTURE.md.

import 'dart:collection';

import 'id.dart';
import 'node.dart';

/// Immutable snapshot of the platform-neutral desired native logical tree.
///
/// Used as the input and output for native-state diffing. Previous committed
/// snapshots are compared against next desired snapshots to produce canonical
/// mutation batches.
class NativeTreeSnapshot {
  /// Creates an immutable [NativeTreeSnapshot].
  ///
  /// Initial snapshot construction validates the complete tree. Subsequent
  /// [update] calls use a persistent map and validate only the changed
  /// structural neighbourhood when the root is unchanged.
  factory NativeTreeSnapshot({
    NativeNodeId? rootId,
    Map<NativeNodeId, NativeNode>? nodes,
    Set<NativeNodeId> presentationRootIds = const {},
  }) {
    final snapshot = NativeTreeSnapshot._persistent(
      rootId: rootId,
      presentationRootIds: Set.unmodifiable(presentationRootIds),
      nodes: _PersistentNativeNodeMap.fromMap(nodes ?? const {}),
    );
    snapshot.validateInvariants();
    return snapshot;
  }

  /// Creates an empty native tree snapshot.
  const NativeTreeSnapshot.empty()
    : rootId = null,
      presentationRootIds = const {},
      nodes = const {};

  NativeTreeSnapshot._persistent({
    required this.rootId,
    required this.presentationRootIds,
    required _PersistentNativeNodeMap this.nodes,
  });

  /// The application root identifier, or `null` if the snapshot is empty.
  final NativeNodeId? rootId;

  /// Detached content roots reserved for native presentation containers.
  ///
  /// These share the application registry and diff pipeline. Their parent edge
  /// is owned by native presentation associations, never ordinary child mutations. Declaring
  /// a root does not itself prepare a presentation or prove native release.
  final Set<NativeNodeId> presentationRootIds;

  /// All native nodes contained in this snapshot, keyed by [NativeNodeId].
  ///
  /// The production implementation is an immutable persistent AVL map. Local
  /// updates therefore reuse the unchanged map structure instead of cloning the
  /// complete node map.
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

  /// Creates a new snapshot by applying localized node changes.
  ///
  /// Unchanged native nodes and unchanged persistent-map branches are shared
  /// with this snapshot. With an unchanged root, applying `k` localized changes
  /// costs `O(k log N + k*h)` where `h` is affected ancestor depth, rather than
  /// copying and validating all `N` nodes.
  ///
  /// If [newRootId] changes the root or [presentationRootIds] is supplied, full
  /// validation is used because the reachable subtrees may have changed.
  NativeTreeSnapshot update({
    Iterable<NativeNode>? upsertNodes,
    Iterable<NativeNodeId>? removeNodeIds,
    NativeNodeId? newRootId,
    Set<NativeNodeId>? presentationRootIds,
  }) {
    final upserts = upsertNodes == null
        ? const <NativeNode>[]
        : List<NativeNode>.unmodifiable(upsertNodes);
    final removals = removeNodeIds == null
        ? const <NativeNodeId>[]
        : List<NativeNodeId>.unmodifiable(removeNodeIds);

    if (upserts.isEmpty &&
        removals.isEmpty &&
        newRootId == null &&
        presentationRootIds == null) {
      return this;
    }

    final persistent = nodes is _PersistentNativeNodeMap
        ? nodes as _PersistentNativeNodeMap
        : _PersistentNativeNodeMap.fromMap(nodes);
    final nextNodes = persistent.updated(
      upsertNodes: upserts,
      removeNodeIds: removals,
    );

    final nextRootId = newRootId ?? (nextNodes.isEmpty ? null : rootId);
    final next = NativeTreeSnapshot._persistent(
      rootId: nextRootId,
      presentationRootIds: presentationRootIds == null
          ? this.presentationRootIds
          : Set.unmodifiable(presentationRootIds),
      nodes: nextNodes,
    );

    if (nextRootId != rootId || presentationRootIds != null) {
      next.validateInvariants();
    } else {
      _validateIncrementalUpdate(
        previous: this,
        next: next,
        upserts: upserts,
        removals: removals,
      );
    }
    return next;
  }

  /// Validates structural integrity invariants of this snapshot.
  ///
  /// Throws [StateError] if an invariant is violated:
  /// - root node must exist if [rootId] is specified
  /// - empty tree cannot specify a [rootId]
  /// - all child IDs must reference nodes that exist in this snapshot
  /// - child [NativeNode.parentId] must match parent [NativeNode.id]
  /// - no cyclic relationships
  /// - all nodes are reachable from the application or declared presentation roots
  void validateInvariants() {
    if (presentationRootIds.contains(rootId)) {
      throw StateError('Application root cannot also be a presentation root.');
    }
    for (final id in presentationRootIds) {
      if (!nodes.containsKey(id) || rootId == null) {
        throw StateError(
          'Presentation root $id requires an application root and a node.',
        );
      }
    }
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

    final incomingChildren = <NativeNodeId>{};
    for (final entry in nodes.entries) {
      final key = entry.key;
      final node = entry.value;

      _validateGeometryAuthority(node, this);

      if (key != node.id) {
        throw StateError(
          'NativeTreeSnapshot node key $key does not match node.id ${node.id}.',
        );
      }

      if (node.id == rootId || presentationRootIds.contains(node.id)) {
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
      }

      final childSet = <NativeNodeId>{};
      for (final childId in node.children) {
        if (!childSet.add(childId)) {
          throw StateError(
            'Node (${node.id}) contains duplicate child id: $childId',
          );
        }
        final child = nodes[childId];
        if (child == null) {
          throw StateError(
            'Node (${node.id}) references non-existent child: $childId',
          );
        }
        if (child.parentId != node.id) {
          throw StateError(
            'Node (${node.id}) references child $childId, but child.parentId is '
            '${child.parentId}.',
          );
        }
        if (!incomingChildren.add(childId)) {
          throw StateError(
            'Native node $childId is referenced by more than one parent.',
          );
        }
      }
    }

    for (final id in nodes.keys) {
      if (id == rootId || presentationRootIds.contains(id)) continue;
      if (!incomingChildren.contains(id)) {
        throw StateError(
          'Non-root node $id is not present in its parent child list.',
        );
      }
    }

    final visited = <NativeNodeId>{};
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
    for (final id in presentationRootIds) {
      traverse(id);
    }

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
    if (other.presentationRootIds.length != presentationRootIds.length ||
        !other.presentationRootIds.containsAll(presentationRootIds)) {
      return false;
    }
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
    return Object.hash(
      rootId,
      nodesHash,
      Object.hashAllUnordered(presentationRootIds),
    );
  }

  @override
  String toString() =>
      'NativeTreeSnapshot(root: $rootId, nodeCount: ${nodes.length})';
}

void _validateIncrementalUpdate({
  required NativeTreeSnapshot previous,
  required NativeTreeSnapshot next,
  required List<NativeNode> upserts,
  required List<NativeNodeId> removals,
}) {
  if (next.rootId == null) {
    if (next.nodes.isNotEmpty) {
      throw StateError(
        'NativeTreeSnapshot has null rootId but contains ${next.nodes.length} nodes.',
      );
    }
    return;
  }

  if (!next.nodes.containsKey(next.rootId)) {
    throw StateError(
      'NativeTreeSnapshot rootId (${next.rootId}) is not present in nodes map.',
    );
  }

  for (final id in removals) {
    if (next.presentationRootIds.contains(id)) {
      throw StateError(
        'Presentation root $id must remain until its declaration is removed.',
      );
    }
  }
  final removalIds = removals.toSet();

  for (final node in upserts) {
    final oldNode = previous[node.id];
    final structureChanged =
        oldNode == null ||
        oldNode.parentId != node.parentId ||
        oldNode.viewType != node.viewType ||
        oldNode.hasNativeOwnedGeometry != node.hasNativeOwnedGeometry ||
        !identical(oldNode.children, node.children);
    if (structureChanged) {
      _validateNodeRelationships(node, next);
      _validateReachableParentChain(node.id, next);
    }

    if (oldNode != null && oldNode.parentId != node.parentId) {
      final oldParentId = oldNode.parentId;
      if (oldParentId != null) {
        final oldParentInNext = next[oldParentId];
        if (oldParentInNext != null &&
            oldParentInNext.children.contains(node.id)) {
          throw StateError(
            'Node (${node.id}) changed parent from $oldParentId to '
            '${node.parentId}, but the old parent still references it.',
          );
        }
      }
    }

    if (oldNode != null && oldNode.children != node.children) {
      final nextChildIds = node.children.toSet();
      for (final oldChildId in oldNode.children) {
        if (!nextChildIds.contains(oldChildId)) {
          final retainedChild = next[oldChildId];
          if (retainedChild != null && retainedChild.parentId == node.id) {
            throw StateError(
              'Parent (${node.id}) removed child $oldChildId, but the retained '
              'child still references that parent.',
            );
          }
        }
      }
    }
  }

  for (final removedId in removalIds) {
    if (next.contains(removedId)) {
      throw StateError(
        'Removed node $removedId is still present in next snapshot.',
      );
    }

    final oldNode = previous[removedId];
    if (oldNode == null) continue;

    final oldParentId = oldNode.parentId;
    if (oldParentId != null && !removalIds.contains(oldParentId)) {
      final retainedParent = next[oldParentId];
      if (retainedParent != null &&
          retainedParent.children.contains(removedId)) {
        throw StateError(
          'Removed node $removedId is still referenced by retained parent '
          '$oldParentId.',
        );
      }
    }

    for (final oldChildId in oldNode.children) {
      if (removalIds.contains(oldChildId)) continue;
      final retainedChild = next[oldChildId];
      if (retainedChild != null && retainedChild.parentId == removedId) {
        throw StateError(
          'Retained child $oldChildId still references removed parent $removedId.',
        );
      }
    }
  }
}

void _validateNodeRelationships(NativeNode node, NativeTreeSnapshot snapshot) {
  _validateGeometryAuthority(node, snapshot);
  final rootId = snapshot.rootId;
  final nodes = snapshot.nodes;

  if (node.id == rootId || snapshot.presentationRootIds.contains(node.id)) {
    if (node.parentId != null) {
      throw StateError(
        'Root node (${node.id}) must have null parentId, but had: ${node.parentId}',
      );
    }
  } else {
    if (node.parentId == null) {
      throw StateError('Non-root node (${node.id}) must specify a parentId.');
    }
    final parent = nodes[node.parentId];
    if (parent == null) {
      throw StateError(
        'Node (${node.id}) references unknown parentId: ${node.parentId}',
      );
    }
    if (!parent.children.contains(node.id)) {
      throw StateError(
        'Node (${node.id}) has parentId ${node.parentId}, but parent does not '
        'contain it in its children list.',
      );
    }
  }

  final childSet = <NativeNodeId>{};
  for (final childId in node.children) {
    if (!childSet.add(childId)) {
      throw StateError(
        'Node (${node.id}) contains duplicate child id: $childId',
      );
    }
    final child = nodes[childId];
    if (child == null) {
      throw StateError(
        'Node (${node.id}) references non-existent child: $childId',
      );
    }
    if (child.parentId != node.id) {
      throw StateError(
        'Node (${node.id}) references child $childId, but child.parentId is '
        '${child.parentId}.',
      );
    }
  }
}

void _validateGeometryAuthority(NativeNode node, NativeTreeSnapshot snapshot) {
  final type = node.viewType.value;
  final parentType = snapshot.nodes[node.parentId]?.viewType.value;
  final isSearch = type == 'AppBarSearch';
  final isItemType = type == 'AppBarIconButton' || isSearch;
  final parentIsTabBar =
      parentType == 'NavigationShell' || parentType == 'NavigationBar';
  if (type != 'AppBar' && isItemType != node.hasNativeOwnedGeometry) {
    throw StateError(
      'Node ${node.id} type ${node.viewType} has incompatible geometry authority.',
    );
  }
  if (isItemType &&
      ((parentType != 'AppBar' && !(isSearch && parentIsTabBar)) ||
          node.children.isNotEmpty)) {
    throw StateError(
      'Native item ${node.id} requires a compatible parent and no children.',
    );
  }
  if (node.viewType.value == 'AppBar') {
    for (final childId in node.children) {
      final type = snapshot[childId]?.viewType.value;
      if (type != 'AppBarIconButton' && type != 'AppBarSearch') {
        throw StateError(
          'AppBar ${node.id} accepts only hosted items and search.',
        );
      }
    }
    if (node.children
            .where((id) => snapshot[id]?.viewType.value == 'AppBarSearch')
            .length >
        1) {
      throw StateError(
        'AppBar ${node.id} accepts at most one search association.',
      );
    }
  } else if (type == 'NavigationShell' || type == 'NavigationBar') {
    if (node.children.length > 1 ||
        node.children.any(
          (id) => snapshot[id]?.viewType.value != 'AppBarSearch',
        )) {
      throw StateError('$type ${node.id} accepts one managed search item.');
    }
  } else {
    for (final childId in node.children) {
      if (snapshot[childId]?.hasNativeOwnedGeometry == true &&
          snapshot[childId]?.viewType.value != 'AppBar') {
        throw StateError('Native item $childId requires an AppBar parent.');
      }
    }
  }
}

void _validateReachableParentChain(
  NativeNodeId startId,
  NativeTreeSnapshot snapshot,
) {
  final rootId = snapshot.rootId;
  if (rootId == null) {
    throw StateError(
      'Non-empty changed node $startId cannot exist without a root.',
    );
  }

  final seen = <NativeNodeId>{};
  NativeNodeId? current = startId;
  while (current != null) {
    if (!seen.add(current)) {
      throw StateError(
        'Cycle detected in NativeTreeSnapshot while validating node $startId at $current.',
      );
    }
    if (current == rootId || snapshot.presentationRootIds.contains(current)) {
      return;
    }
    final node = snapshot[current];
    if (node == null) {
      throw StateError(
        'Changed node $startId reaches missing ancestor $current.',
      );
    }
    current = node.parentId;
  }

  throw StateError('Changed node $startId is disconnected from root $rootId.');
}

/// Immutable persistent AVL map specialized for native node snapshots.
///
/// Updating one key allocates only the `O(log N)` AVL path that changes. The
/// unchanged branches are shared between snapshots.
class _PersistentNativeNodeMap extends MapBase<NativeNodeId, NativeNode> {
  _PersistentNativeNodeMap._(this._root);

  factory _PersistentNativeNodeMap.fromMap(
    Map<NativeNodeId, NativeNode> source,
  ) {
    if (source is _PersistentNativeNodeMap) return source;
    _AvlNode? root;
    for (final entry in source.entries) {
      root = _avlInsert(root, entry.key, entry.value);
    }
    return _PersistentNativeNodeMap._(root);
  }

  final _AvlNode? _root;

  _PersistentNativeNodeMap updated({
    required Iterable<NativeNode> upsertNodes,
    required Iterable<NativeNodeId> removeNodeIds,
  }) {
    var root = _root;
    for (final id in removeNodeIds) {
      root = _avlRemove(root, id);
    }
    for (final node in upsertNodes) {
      root = _avlInsert(root, node.id, node);
    }
    if (identical(root, _root)) return this;
    return _PersistentNativeNodeMap._(root);
  }

  @override
  NativeNode? operator [](Object? key) {
    if (key is! NativeNodeId) return null;
    var current = _root;
    while (current != null) {
      final comparison = key.compareTo(current.key);
      if (comparison == 0) return current.value;
      current = comparison < 0 ? current.left : current.right;
    }
    return null;
  }

  @override
  bool containsKey(Object? key) => this[key] != null;

  @override
  Iterable<NativeNodeId> get keys sync* {
    final stack = <_AvlNode>[];
    var current = _root;
    while (current != null || stack.isNotEmpty) {
      while (current != null) {
        stack.add(current);
        current = current.left;
      }
      current = stack.removeLast();
      yield current.key;
      current = current.right;
    }
  }

  @override
  Iterable<MapEntry<NativeNodeId, NativeNode>> get entries sync* {
    final stack = <_AvlNode>[];
    var current = _root;
    while (current != null || stack.isNotEmpty) {
      while (current != null) {
        stack.add(current);
        current = current.left;
      }
      current = stack.removeLast();
      yield MapEntry(current.key, current.value);
      current = current.right;
    }
  }

  @override
  Iterable<NativeNode> get values sync* {
    for (final entry in entries) {
      yield entry.value;
    }
  }

  @override
  int get length => _root?.size ?? 0;

  @override
  void operator []=(NativeNodeId key, NativeNode value) {
    throw UnsupportedError('NativeTreeSnapshot.nodes is immutable.');
  }

  @override
  void clear() {
    throw UnsupportedError('NativeTreeSnapshot.nodes is immutable.');
  }

  @override
  NativeNode? remove(Object? key) {
    throw UnsupportedError('NativeTreeSnapshot.nodes is immutable.');
  }
}

class _AvlNode {
  _AvlNode({
    required this.key,
    required this.value,
    required this.left,
    required this.right,
  }) : height =
           1 +
           ((_heightOf(left) > _heightOf(right))
               ? _heightOf(left)
               : _heightOf(right)),
       size = 1 + _sizeOf(left) + _sizeOf(right);

  final NativeNodeId key;
  final NativeNode value;
  final _AvlNode? left;
  final _AvlNode? right;

  static int _heightOf(_AvlNode? node) => node?.height ?? 0;
  static int _sizeOf(_AvlNode? node) => node?.size ?? 0;

  int get leftHeight => _heightOf(left);
  int get rightHeight => _heightOf(right);
  int get leftSize => _sizeOf(left);
  int get rightSize => _sizeOf(right);

  final int height;
  final int size;
}

_AvlNode _node(
  NativeNodeId key,
  NativeNode value,
  _AvlNode? left,
  _AvlNode? right,
) => _AvlNode(key: key, value: value, left: left, right: right);

_AvlNode? _avlInsert(_AvlNode? root, NativeNodeId key, NativeNode value) {
  if (root == null) return _node(key, value, null, null);
  final comparison = key.compareTo(root.key);
  if (comparison == 0) {
    if (identical(root.value, value)) return root;
    return _node(key, value, root.left, root.right);
  }
  if (comparison < 0) {
    final nextLeft = _avlInsert(root.left, key, value);
    if (identical(nextLeft, root.left)) return root;
    return _balance(_node(root.key, root.value, nextLeft, root.right));
  }
  final nextRight = _avlInsert(root.right, key, value);
  if (identical(nextRight, root.right)) return root;
  return _balance(_node(root.key, root.value, root.left, nextRight));
}

_AvlNode? _avlRemove(_AvlNode? root, NativeNodeId key) {
  if (root == null) return null;
  final comparison = key.compareTo(root.key);
  if (comparison < 0) {
    final nextLeft = _avlRemove(root.left, key);
    if (identical(nextLeft, root.left)) return root;
    return _balance(_node(root.key, root.value, nextLeft, root.right));
  }
  if (comparison > 0) {
    final nextRight = _avlRemove(root.right, key);
    if (identical(nextRight, root.right)) return root;
    return _balance(_node(root.key, root.value, root.left, nextRight));
  }

  if (root.left == null) return root.right;
  if (root.right == null) return root.left;

  var successor = root.right!;
  while (successor.left != null) {
    successor = successor.left!;
  }
  final nextRight = _avlRemove(root.right, successor.key);
  return _balance(_node(successor.key, successor.value, root.left, nextRight));
}

_AvlNode _balance(_AvlNode root) {
  final balance = root.leftHeight - root.rightHeight;
  if (balance > 1) {
    final left = root.left!;
    if (left.leftHeight < left.rightHeight) {
      final rotatedLeft = _rotateLeft(left);
      return _rotateRight(_node(root.key, root.value, rotatedLeft, root.right));
    }
    return _rotateRight(root);
  }
  if (balance < -1) {
    final right = root.right!;
    if (right.rightHeight < right.leftHeight) {
      final rotatedRight = _rotateRight(right);
      return _rotateLeft(_node(root.key, root.value, root.left, rotatedRight));
    }
    return _rotateLeft(root);
  }
  return root;
}

_AvlNode _rotateLeft(_AvlNode root) {
  final pivot = root.right!;
  final movedRoot = _node(root.key, root.value, root.left, pivot.left);
  return _node(pivot.key, pivot.value, movedRoot, pivot.right);
}

_AvlNode _rotateRight(_AvlNode root) {
  final pivot = root.left!;
  final movedRoot = _node(root.key, root.value, pivot.right, root.right);
  return _node(pivot.key, pivot.value, pivot.left, movedRoot);
}
