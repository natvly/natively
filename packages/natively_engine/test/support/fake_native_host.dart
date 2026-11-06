import 'package:natively_native_model/natively_native_model.dart';

/// Mutable representation of a native node as held in the fake host registry.
class FakeHostNode {
  FakeHostNode({
    required this.id,
    required this.viewType,
    this.frame = Rect.zero,
  });

  final NativeNodeId id;
  final NativeViewType viewType;
  Rect frame;
  final Map<String, NativeValue> properties = {};
  final Set<String> events = {};
  final List<NativeNodeId> children = [];
  NativeNodeId? parentId;
  double scrollOffset = 0.0;

  FakeHostNode copy() {
    final result = FakeHostNode(id: id, viewType: viewType, frame: frame)
      ..parentId = parentId
      ..scrollOffset = scrollOffset;
    result.properties.addAll(properties);
    result.events.addAll(events);
    result.children.addAll(children);
    return result;
  }

  NativeNode toNativeNode() {
    return NativeNode(
      id: id,
      viewType: viewType,
      frame: frame,
      properties: properties,
      eventTypes: events,
      children: children,
      parentId: parentId,
    );
  }
}

/// An in-memory fake native host that consumes the canonical [MutationBatch].
///
/// Validates host-level lifecycle invariants and maintains a registry of
/// platform-neutral native objects to verify that mutation batches produce the
/// exact desired native logical state.
///
/// Batch application is atomic. Mutations are first validated against a deep
/// working copy. Only after the complete batch succeeds there are the same
/// mutations applied to the live registry, preserving retained fake-control
/// object identity across successful property/frame/event updates.
class FakeNativeHost implements MutationConsumer {
  final Map<NativeNodeId, FakeHostNode> _nodes = {};

  @override
  void consume(MutationBatch batch) => apply(batch);

  /// All nodes currently registered in the fake host.
  Map<NativeNodeId, FakeHostNode> get nodes => Map.unmodifiable(_nodes);

  /// Number of active nodes in the host registry.
  int get nodeCount => _nodes.length;

  /// Retrieves the host node for [id], or `null` if not registered.
  FakeHostNode? operator [](NativeNodeId id) => _nodes[id];

  /// Whether a node with [id] exists in the host registry.
  bool contains(NativeNodeId id) => _nodes.containsKey(id);

  /// Clears all host state (simulating a hot restart or test teardown).
  void reset() {
    _nodes.clear();
  }

  /// Applies a canonical [MutationBatch] atomically to this host.
  ///
  /// Throws [StateError] or [ArgumentError] if any mutation violates host invariants:
  /// - Duplicate node creation
  /// - Operating on unknown nodes
  /// - Deleting a node with active parents, children, or events
  /// - Duplicate or invalid event registrations
  /// - Invalid parent/child references or indices
  ///
  /// If any mutation fails, the observable host state remains unchanged.
  void apply(MutationBatch batch) {
    final validationState = <NativeNodeId, FakeHostNode>{
      for (final entry in _nodes.entries) entry.key: entry.value.copy(),
    };

    // Preflight the complete transaction without touching observable host state.
    for (final mutation in batch.mutations) {
      _applyMutation(validationState, mutation);
    }

    // The deterministic preflight succeeded, so apply the same transaction to
    // the live registry. Retained FakeHostNode instances stay intact.
    for (final mutation in batch.mutations) {
      _applyMutation(_nodes, mutation);
    }
  }

  void _applyMutation(
    Map<NativeNodeId, FakeHostNode> nodes,
    NativeMutation mutation,
  ) {
    switch (mutation) {
      case PublicationOpenMutation() ||
          PublicationStageMutation() ||
          PublicationPublishMutation() ||
          PublicationAbortMutation() ||
          PublicationQueryStatusMutation():
        throw StateError('Publication adapter is not installed');
      case NavigationMutation():
        throw StateError('Navigation adapter is not installed');
      case CreateNodeMutation(:final id, :final viewType):
        if (nodes.containsKey(id)) {
          throw StateError(
            'FakeNativeHost: Cannot create duplicate node with id $id',
          );
        }
        nodes[id] = FakeHostNode(id: id, viewType: viewType);

      case DeleteNodeMutation(:final id):
        final node = _getNode(nodes, id, 'delete');
        if (node.parentId != null) {
          throw StateError(
            'FakeNativeHost: Cannot delete node $id while still attached to parent ${node.parentId}',
          );
        }
        if (node.children.isNotEmpty) {
          throw StateError(
            'FakeNativeHost: Cannot delete node $id while still having children ${node.children}',
          );
        }
        if (node.events.isNotEmpty) {
          throw StateError(
            'FakeNativeHost: Cannot delete node $id while still having registered events ${node.events}',
          );
        }
        nodes.remove(id);

      case SetFrameMutation(:final id, :final frame):
        final node = _getNode(nodes, id, 'setFrame');
        node.frame = frame;

      case SetPropertyMutation(:final id, :final name, :final value):
        final node = _getNode(nodes, id, 'setProperty');
        if (value.isNull) {
          node.properties.remove(name);
        } else {
          node.properties[name] = value;
        }

      case RegisterEventMutation(:final id, :final eventType):
        final node = _getNode(nodes, id, 'registerEvent');
        if (!node.events.add(eventType)) {
          throw StateError(
            'FakeNativeHost: Event "$eventType" is already registered on node $id',
          );
        }

      case UnregisterEventMutation(:final id, :final eventType):
        final node = _getNode(nodes, id, 'unregisterEvent');
        if (!node.events.remove(eventType)) {
          throw StateError(
            'FakeNativeHost: Event "$eventType" was not registered on node $id',
          );
        }

      case InsertChildMutation(:final parentId, :final childId, :final index):
        final parent = _getNode(nodes, parentId, 'insertChild parent');
        final child = _getNode(nodes, childId, 'insertChild child');

        if (child.parentId != null) {
          throw StateError(
            'FakeNativeHost: Child $childId is already attached to parent ${child.parentId}',
          );
        }
        if (parent.children.contains(childId)) {
          throw StateError(
            'FakeNativeHost: Parent $parentId already contains child $childId',
          );
        }
        if (index < 0 || index > parent.children.length) {
          throw RangeError.range(
            index,
            0,
            parent.children.length,
            'insertChild index',
          );
        }

        parent.children.insert(index, childId);
        child.parentId = parentId;

      case MoveChildMutation(:final parentId, :final childId, :final newIndex):
        final parent = _getNode(nodes, parentId, 'moveChild parent');
        final child = _getNode(nodes, childId, 'moveChild child');

        if (child.parentId != parentId || !parent.children.contains(childId)) {
          throw StateError(
            'FakeNativeHost: Child $childId is not currently a child of parent $parentId',
          );
        }
        if (newIndex < 0 || newIndex >= parent.children.length) {
          throw RangeError.range(
            newIndex,
            0,
            parent.children.length - 1,
            'moveChild newIndex',
          );
        }

        parent.children.remove(childId);
        parent.children.insert(newIndex, childId);

      case RemoveChildMutation(:final parentId, :final childId):
        final parent = _getNode(nodes, parentId, 'removeChild parent');
        final child = _getNode(nodes, childId, 'removeChild child');

        if (child.parentId != parentId || !parent.children.contains(childId)) {
          throw StateError(
            'FakeNativeHost: Child $childId is not currently attached to parent $parentId',
          );
        }

        parent.children.remove(childId);
        child.parentId = null;

      case ScrollToMutation(:final id, :final offset):
        final node = _getNode(nodes, id, 'scrollTo');
        node.scrollOffset = offset;

      case MenuActiveMutation(:final id):
        _getNode(nodes, id, 'menuActive');

      case SearchActiveMutation(:final id):
        _getNode(nodes, id, 'searchActive');

      case CorrectScrollOffsetMutation(:final id, :final delta):
        final node = _getNode(nodes, id, 'correctScrollOffset');
        node.scrollOffset += delta;

      case EnsureVisibleMutation(:final id):
        _getNode(nodes, id, 'ensureVisible');
    }
  }

  /// Converts the current host state into a [NativeTreeSnapshot].
  ///
  /// If [rootId] is omitted, finds the unique node with `parentId == null`.
  NativeTreeSnapshot toTreeSnapshot({NativeNodeId? rootId}) {
    if (_nodes.isEmpty) {
      return const NativeTreeSnapshot.empty();
    }

    final effectiveRootId =
        rootId ??
        _nodes.values
            .where((n) => n.parentId == null)
            .map((n) => n.id)
            .singleOrNull;

    if (effectiveRootId == null) {
      throw StateError(
        'FakeNativeHost: Cannot determine root node. Multiple or zero root nodes exist.',
      );
    }

    final snapshotNodes = <NativeNodeId, NativeNode>{};
    for (final entry in _nodes.entries) {
      snapshotNodes[entry.key] = entry.value.toNativeNode();
    }

    return NativeTreeSnapshot(rootId: effectiveRootId, nodes: snapshotNodes);
  }

  FakeHostNode _getNode(
    Map<NativeNodeId, FakeHostNode> nodes,
    NativeNodeId id,
    String operation,
  ) {
    final node = nodes[id];
    if (node == null) {
      throw StateError('FakeNativeHost: Unknown node $id during $operation');
    }
    return node;
  }
}
