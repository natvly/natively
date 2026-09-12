// Native-state diffing engine for Natively.
//
// Conforms to ADR-0003, docs/MUTATION_ORDERING.md, docs/PERFORMANCE_ARCHITECTURE.md,
// and ARCHITECTURE.md.

import 'package:natively_native_model/natively_native_model.dart';

import 'metrics.dart';

/// Computes canonical [MutationBatch]es by diffing a previous committed
/// [NativeTreeSnapshot] against a next desired [NativeTreeSnapshot].
///
/// Supports both:
/// 1. Canonical full-tree diff (used as the correctness oracle, test reference,
///    and fallback when precise change information is unavailable).
/// 2. Incremental diff (executes work proportional to affected state when a
///    valid [NativeChangeSet] is provided).
class NativeDiffer {
  const NativeDiffer();

  /// Produces a deterministic [MutationBatch] that transforms [previous] into [next].
  ///
  /// If [changeSet] is non-null and not [NativeChangeSet.isFullRebuild], an incremental
  /// diff is performed visiting only affected nodes. Otherwise, the canonical full-tree
  /// diff is executed.
  ///
  /// If [metrics] is supplied, performance telemetry (nodes inspected, mutations produced)
  /// is recorded.
  MutationBatch diff({
    required NativeTreeSnapshot previous,
    required NativeTreeSnapshot next,
    NativeChangeSet? changeSet,
    EngineMetrics? metrics,
  }) {
    if (identical(previous, next) || previous == next) {
      metrics?.mutationsProduced = 0;
      return MutationBatch.empty;
    }

    final MutationBatch batch;
    if (changeSet != null && !changeSet.isFullRebuild) {
      batch = _diffIncremental(
        previous: previous,
        next: next,
        changeSet: changeSet,
        metrics: metrics,
      );
    } else {
      batch = _diffFull(previous: previous, next: next, metrics: metrics);
    }

    metrics?.mutationsProduced = batch.length;
    return batch;
  }

  // ---------------------------------------------------------------------------
  // INCREMENTAL DIFF PATH (PERF-001)
  // ---------------------------------------------------------------------------
  MutationBatch _diffIncremental({
    required NativeTreeSnapshot previous,
    required NativeTreeSnapshot next,
    required NativeChangeSet changeSet,
    EngineMetrics? metrics,
  }) {
    if (changeSet.isEmpty) {
      return MutationBatch.empty;
    }

    final unregisterEventMutations = <UnregisterEventMutation>[];
    final removeChildMutations = <RemoveChildMutation>[];
    final deleteNodeMutations = <DeleteNodeMutation>[];
    final createNodeMutations = <CreateNodeMutation>[];
    final setFrameMutations = <SetFrameMutation>[];
    final setPropertyMutations = <SetPropertyMutation>[];
    final registerEventMutations = <RegisterEventMutation>[];
    final moveChildMutations = <MoveChildMutation>[];
    final insertChildMutations = <InsertChildMutation>[];

    final prevNodes = previous.nodes;
    final nextNodes = next.nodes;

    final deletedIds = changeSet.removedNodeIds;
    final createdIds = changeSet.addedNodeIds;

    // Track inspected nodes for metrics
    final inspectedNodes = <NativeNodeId>{};

    // 1. Validate retained view types for any modified retained node
    final potentiallyModifiedRetainedIds = {
      ...changeSet.frameChangedNodeIds,
      ...changeSet.propertyChangedNodeIds,
      ...changeSet.eventChangedNodeIds,
    };

    for (final id in potentiallyModifiedRetainedIds) {
      if (prevNodes.containsKey(id) && nextNodes.containsKey(id)) {
        inspectedNodes.add(id);
        final previousType = prevNodes[id]!.viewType;
        final nextType = nextNodes[id]!.viewType;
        if (previousType != nextType) {
          throw StateError(
            'NativeViewType changed for retained node $id: '
            '$previousType -> $nextType. Allocate a new NativeNodeId for an '
            'incompatible native entity.',
          );
        }
      }
    }

    // 2. Stage 1: UNREGISTER_EVENT
    // Events on deleted nodes
    for (final id in deletedIds) {
      final node = prevNodes[id];
      if (node != null) {
        inspectedNodes.add(id);
        for (final event in node.eventTypes) {
          unregisterEventMutations.add(
            UnregisterEventMutation(id: id, eventType: event),
          );
        }
      }
    }

    // Events removed from retained nodes
    for (final id in changeSet.eventChangedNodeIds) {
      if (!deletedIds.contains(id)) {
        final prevNode = prevNodes[id];
        final nextNode = nextNodes[id];
        if (prevNode != null && nextNode != null) {
          inspectedNodes.add(id);
          for (final prevEvent in prevNode.eventTypes) {
            if (!nextNode.eventTypes.contains(prevEvent)) {
              unregisterEventMutations.add(
                UnregisterEventMutation(id: id, eventType: prevEvent),
              );
            }
          }
        }
      }
    }

    // 3. Stage 2: REMOVE_CHILD
    // Gather all parents whose children might have changed
    final affectedParents = <NativeNodeId>{
      ...changeSet.structureChangedParentIds,
    };
    for (final id in deletedIds) {
      final prevNode = prevNodes[id];
      if (prevNode != null) {
        if (prevNode.parentId != null) {
          affectedParents.add(prevNode.parentId!);
        }
        if (prevNode.children.isNotEmpty) {
          affectedParents.add(id);
        }
      }
    }
    for (final id in createdIds) {
      final nextNode = nextNodes[id];
      if (nextNode != null && nextNode.parentId != null) {
        affectedParents.add(nextNode.parentId!);
      }
    }

    for (final parentId in affectedParents) {
      final prevParent = prevNodes[parentId];
      final nextParent = nextNodes[parentId];
      if (prevParent != null) {
        inspectedNodes.add(parentId);
        for (final childId in prevParent.children) {
          if (nextParent == null || !nextParent.children.contains(childId)) {
            removeChildMutations.add(
              RemoveChildMutation(parentId: parentId, childId: childId),
            );
          }
        }
      }
    }

    // 4. Stage 3: DELETE_NODE (reverse topological depth)
    final prevDepths = _computeDepths(previous);
    final sortedDeletedIds = deletedIds.toList()
      ..sort((a, b) {
        final depthCompare = (prevDepths[b] ?? 0).compareTo(prevDepths[a] ?? 0);
        if (depthCompare != 0) return depthCompare;
        return a.compareTo(b);
      });

    for (final id in sortedDeletedIds) {
      inspectedNodes.add(id);
      deleteNodeMutations.add(DeleteNodeMutation(id: id));
    }

    // 5. Stage 4: CREATE_NODE (topological depth)
    final nextDepths = _computeDepths(next);
    final sortedCreatedIds = createdIds.toList()
      ..sort((a, b) {
        final depthCompare = (nextDepths[a] ?? 0).compareTo(nextDepths[b] ?? 0);
        if (depthCompare != 0) return depthCompare;
        return a.compareTo(b);
      });

    for (final id in sortedCreatedIds) {
      final node = nextNodes[id];
      if (node != null) {
        inspectedNodes.add(id);
        createNodeMutations.add(
          CreateNodeMutation(id: id, viewType: node.viewType),
        );

        if (node.frame != Rect.zero) {
          setFrameMutations.add(SetFrameMutation(id: id, frame: node.frame));
        }

        for (final prop in node.properties.entries) {
          setPropertyMutations.add(
            SetPropertyMutation(id: id, name: prop.key, value: prop.value),
          );
        }

        for (final event in node.eventTypes) {
          registerEventMutations.add(
            RegisterEventMutation(id: id, eventType: event),
          );
        }
      }
    }

    // 6. Stage 5: SET_FRAME on retained nodes
    for (final id in changeSet.frameChangedNodeIds) {
      if (!createdIds.contains(id) && !deletedIds.contains(id)) {
        final prevNode = prevNodes[id];
        final nextNode = nextNodes[id];
        if (prevNode != null && nextNode != null) {
          inspectedNodes.add(id);
          if (prevNode.frame != nextNode.frame) {
            setFrameMutations.add(
              SetFrameMutation(id: id, frame: nextNode.frame),
            );
          }
        }
      }
    }

    // 7. Stage 6: SET_PROPERTY on retained nodes
    for (final id in changeSet.propertyChangedNodeIds) {
      if (!createdIds.contains(id) && !deletedIds.contains(id)) {
        final prevNode = prevNodes[id];
        final nextNode = nextNodes[id];
        if (prevNode != null && nextNode != null) {
          inspectedNodes.add(id);
          for (final entry in nextNode.properties.entries) {
            final prevVal = prevNode.properties[entry.key];
            if (prevVal != entry.value) {
              setPropertyMutations.add(
                SetPropertyMutation(
                  id: id,
                  name: entry.key,
                  value: entry.value,
                ),
              );
            }
          }

          // NativeNullValue is mutation-only clear sentinel
          for (final prevKey in prevNode.properties.keys) {
            if (!nextNode.properties.containsKey(prevKey)) {
              setPropertyMutations.add(
                SetPropertyMutation(
                  id: id,
                  name: prevKey,
                  value: const NativeValue.nullValue(),
                ),
              );
            }
          }
        }
      }
    }

    // 8. Stage 7: REGISTER_EVENT on retained nodes
    for (final id in changeSet.eventChangedNodeIds) {
      if (!createdIds.contains(id) && !deletedIds.contains(id)) {
        final prevNode = prevNodes[id];
        final nextNode = nextNodes[id];
        if (prevNode != null && nextNode != null) {
          inspectedNodes.add(id);
          for (final nextEvent in nextNode.eventTypes) {
            if (!prevNode.eventTypes.contains(nextEvent)) {
              registerEventMutations.add(
                RegisterEventMutation(id: id, eventType: nextEvent),
              );
            }
          }
        }
      }
    }

    // 9. Stage 8: MOVE_CHILD
    for (final parentId in affectedParents) {
      final prevNode = prevNodes[parentId];
      final nextNode = nextNodes[parentId];
      if (prevNode != null && nextNode != null) {
        inspectedNodes.add(parentId);
        final prevChildren = prevNode.children;
        final nextChildren = nextNode.children;
        final prevChildSet = prevChildren.toSet();
        final nextChildSet = nextChildren.toSet();

        final desiredRetained = nextChildren
            .where((childId) => prevChildSet.contains(childId))
            .toList();
        final currentRetained = prevChildren
            .where((childId) => nextChildSet.contains(childId))
            .toList();

        for (var i = 0; i < desiredRetained.length; i++) {
          final desired = desiredRetained[i];
          if (currentRetained[i] != desired) {
            currentRetained.remove(desired);
            currentRetained.insert(i, desired);
            moveChildMutations.add(
              MoveChildMutation(
                parentId: parentId,
                childId: desired,
                newIndex: i,
              ),
            );
          }
        }
      }
    }

    // 10. Stage 9: INSERT_CHILD
    for (final parentId in affectedParents) {
      final prevParent = prevNodes[parentId];
      final nextParent = nextNodes[parentId];
      if (nextParent != null) {
        inspectedNodes.add(parentId);
        for (var index = 0; index < nextParent.children.length; index++) {
          final childId = nextParent.children[index];
          if (prevParent == null || !prevParent.children.contains(childId)) {
            insertChildMutations.add(
              InsertChildMutation(
                parentId: parentId,
                childId: childId,
                index: index,
              ),
            );
          }
        }
      }
    }

    metrics?.nativeNodesInspectedByDiff = inspectedNodes.length;

    return _buildCanonicalBatch(
      unregisterEventMutations: unregisterEventMutations,
      removeChildMutations: removeChildMutations,
      deleteNodeMutations: deleteNodeMutations,
      createNodeMutations: createNodeMutations,
      setFrameMutations: setFrameMutations,
      setPropertyMutations: setPropertyMutations,
      registerEventMutations: registerEventMutations,
      moveChildMutations: moveChildMutations,
      insertChildMutations: insertChildMutations,
    );
  }

  // ---------------------------------------------------------------------------
  // CANONICAL FULL DIFF PATH (CORRECTNESS ORACLE / FALLBACK)
  // ---------------------------------------------------------------------------
  MutationBatch _diffFull({
    required NativeTreeSnapshot previous,
    required NativeTreeSnapshot next,
    EngineMetrics? metrics,
  }) {
    final unregisterEventMutations = <UnregisterEventMutation>[];
    final removeChildMutations = <RemoveChildMutation>[];
    final deleteNodeMutations = <DeleteNodeMutation>[];
    final createNodeMutations = <CreateNodeMutation>[];
    final setFrameMutations = <SetFrameMutation>[];
    final setPropertyMutations = <SetPropertyMutation>[];
    final registerEventMutations = <RegisterEventMutation>[];
    final moveChildMutations = <MoveChildMutation>[];
    final insertChildMutations = <InsertChildMutation>[];

    final prevNodes = previous.nodes;
    final nextNodes = next.nodes;

    final prevIds = prevNodes.keys.toSet();
    final nextIds = nextNodes.keys.toSet();

    final deletedIds = prevIds.difference(nextIds);
    final createdIds = nextIds.difference(prevIds);
    final retainedIds = prevIds.intersection(nextIds);

    metrics?.nativeNodesInspectedByDiff = prevIds.union(nextIds).length;

    // Retained type check
    for (final id in retainedIds) {
      final previousType = prevNodes[id]!.viewType;
      final nextType = nextNodes[id]!.viewType;
      if (previousType != nextType) {
        throw StateError(
          'NativeViewType changed for retained node $id: '
          '$previousType -> $nextType. Allocate a new NativeNodeId for an '
          'incompatible native entity.',
        );
      }
    }

    // 1. DELETED NODES: unregister events
    for (final id in deletedIds) {
      final node = prevNodes[id]!;
      for (final event in node.eventTypes) {
        unregisterEventMutations.add(
          UnregisterEventMutation(id: id, eventType: event),
        );
      }
    }

    final prevDepths = _computeDepths(previous);
    final sortedDeletedIds = deletedIds.toList()
      ..sort((a, b) {
        final depthCompare = (prevDepths[b] ?? 0).compareTo(prevDepths[a] ?? 0);
        if (depthCompare != 0) return depthCompare;
        return a.compareTo(b);
      });

    for (final id in sortedDeletedIds) {
      deleteNodeMutations.add(DeleteNodeMutation(id: id));
    }

    // 2. CREATED NODES: create, frame, properties, events
    final nextDepths = _computeDepths(next);
    final sortedCreatedIds = createdIds.toList()
      ..sort((a, b) {
        final depthCompare = (nextDepths[a] ?? 0).compareTo(nextDepths[b] ?? 0);
        if (depthCompare != 0) return depthCompare;
        return a.compareTo(b);
      });

    for (final id in sortedCreatedIds) {
      final node = nextNodes[id]!;
      createNodeMutations.add(
        CreateNodeMutation(id: id, viewType: node.viewType),
      );

      if (node.frame != Rect.zero) {
        setFrameMutations.add(SetFrameMutation(id: id, frame: node.frame));
      }

      for (final prop in node.properties.entries) {
        setPropertyMutations.add(
          SetPropertyMutation(id: id, name: prop.key, value: prop.value),
        );
      }

      for (final event in node.eventTypes) {
        registerEventMutations.add(
          RegisterEventMutation(id: id, eventType: event),
        );
      }
    }

    // 3. RETAINED NODES: frame, properties, events, reorder
    for (final id in retainedIds) {
      final prevNode = prevNodes[id]!;
      final nextNode = nextNodes[id]!;

      if (prevNode.frame != nextNode.frame) {
        setFrameMutations.add(SetFrameMutation(id: id, frame: nextNode.frame));
      }

      for (final entry in nextNode.properties.entries) {
        final prevVal = prevNode.properties[entry.key];
        if (prevVal != entry.value) {
          setPropertyMutations.add(
            SetPropertyMutation(id: id, name: entry.key, value: entry.value),
          );
        }
      }

      for (final prevKey in prevNode.properties.keys) {
        if (!nextNode.properties.containsKey(prevKey)) {
          setPropertyMutations.add(
            SetPropertyMutation(
              id: id,
              name: prevKey,
              value: const NativeValue.nullValue(),
            ),
          );
        }
      }

      for (final prevEvent in prevNode.eventTypes) {
        if (!nextNode.eventTypes.contains(prevEvent)) {
          unregisterEventMutations.add(
            UnregisterEventMutation(id: id, eventType: prevEvent),
          );
        }
      }

      for (final nextEvent in nextNode.eventTypes) {
        if (!prevNode.eventTypes.contains(nextEvent)) {
          registerEventMutations.add(
            RegisterEventMutation(id: id, eventType: nextEvent),
          );
        }
      }

      final prevChildren = prevNode.children;
      final nextChildren = nextNode.children;
      final prevChildSet = prevChildren.toSet();
      final nextChildSet = nextChildren.toSet();

      final desiredRetained = nextChildren
          .where((childId) => prevChildSet.contains(childId))
          .toList();
      final currentRetained = prevChildren
          .where((childId) => nextChildSet.contains(childId))
          .toList();

      for (var i = 0; i < desiredRetained.length; i++) {
        final desired = desiredRetained[i];
        if (currentRetained[i] != desired) {
          currentRetained.remove(desired);
          currentRetained.insert(i, desired);
          moveChildMutations.add(
            MoveChildMutation(parentId: id, childId: desired, newIndex: i),
          );
        }
      }
    }

    // 4. STRUCTURAL EDGE DIFF
    for (final prevParent in prevNodes.values) {
      final nextParent = nextNodes[prevParent.id];
      for (final childId in prevParent.children) {
        if (nextParent == null || !nextParent.children.contains(childId)) {
          removeChildMutations.add(
            RemoveChildMutation(parentId: prevParent.id, childId: childId),
          );
        }
      }
    }

    for (final nextParent in nextNodes.values) {
      final prevParent = prevNodes[nextParent.id];
      for (var index = 0; index < nextParent.children.length; index++) {
        final childId = nextParent.children[index];
        if (prevParent == null || !prevParent.children.contains(childId)) {
          insertChildMutations.add(
            InsertChildMutation(
              parentId: nextParent.id,
              childId: childId,
              index: index,
            ),
          );
        }
      }
    }

    return _buildCanonicalBatch(
      unregisterEventMutations: unregisterEventMutations,
      removeChildMutations: removeChildMutations,
      deleteNodeMutations: deleteNodeMutations,
      createNodeMutations: createNodeMutations,
      setFrameMutations: setFrameMutations,
      setPropertyMutations: setPropertyMutations,
      registerEventMutations: registerEventMutations,
      moveChildMutations: moveChildMutations,
      insertChildMutations: insertChildMutations,
    );
  }

  // ---------------------------------------------------------------------------
  // CANONICAL ORDERING ASSEMBLY (docs/MUTATION_ORDERING.md)
  // ---------------------------------------------------------------------------
  MutationBatch _buildCanonicalBatch({
    required List<UnregisterEventMutation> unregisterEventMutations,
    required List<RemoveChildMutation> removeChildMutations,
    required List<DeleteNodeMutation> deleteNodeMutations,
    required List<CreateNodeMutation> createNodeMutations,
    required List<SetFrameMutation> setFrameMutations,
    required List<SetPropertyMutation> setPropertyMutations,
    required List<RegisterEventMutation> registerEventMutations,
    required List<MoveChildMutation> moveChildMutations,
    required List<InsertChildMutation> insertChildMutations,
  }) {
    unregisterEventMutations.sort((a, b) {
      final nodeComp = a.id.compareTo(b.id);
      if (nodeComp != 0) return nodeComp;
      return a.eventType.compareTo(b.eventType);
    });

    removeChildMutations.sort((a, b) {
      final parentComp = a.parentId.compareTo(b.parentId);
      if (parentComp != 0) return parentComp;
      return a.childId.compareTo(b.childId);
    });

    setFrameMutations.sort((a, b) => a.id.compareTo(b.id));

    setPropertyMutations.sort((a, b) {
      final nodeComp = a.id.compareTo(b.id);
      if (nodeComp != 0) return nodeComp;
      return a.name.compareTo(b.name);
    });

    registerEventMutations.sort((a, b) {
      final nodeComp = a.id.compareTo(b.id);
      if (nodeComp != 0) return nodeComp;
      return a.eventType.compareTo(b.eventType);
    });

    moveChildMutations.sort((a, b) {
      final parentComp = a.parentId.compareTo(b.parentId);
      if (parentComp != 0) return parentComp;
      return a.newIndex.compareTo(b.newIndex);
    });

    insertChildMutations.sort((a, b) {
      final parentComp = a.parentId.compareTo(b.parentId);
      if (parentComp != 0) return parentComp;
      return a.index.compareTo(b.index);
    });

    return MutationBatch([
      ...unregisterEventMutations,
      ...removeChildMutations,
      ...deleteNodeMutations,
      ...createNodeMutations,
      ...setFrameMutations,
      ...setPropertyMutations,
      ...registerEventMutations,
      ...moveChildMutations,
      ...insertChildMutations,
    ]);
  }

  Map<NativeNodeId, int> _computeDepths(NativeTreeSnapshot tree) {
    final depths = <NativeNodeId, int>{};
    if (tree.rootId == null) return depths;

    void traverse(NativeNodeId id, int depth) {
      depths[id] = depth;
      final node = tree[id];
      if (node != null) {
        for (final child in node.children) {
          traverse(child, depth + 1);
        }
      }
    }

    traverse(tree.rootId!, 0);
    return depths;
  }
}
