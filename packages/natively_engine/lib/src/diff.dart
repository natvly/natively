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
    if (identical(previous, next)) {
      metrics?.nativeNodesInspectedByDiff = 0;
      metrics?.mutationsProduced = 0;
      return MutationBatch.empty;
    }

    final MutationBatch batch;
    if (changeSet != null && !changeSet.isFullRebuild) {
      if (changeSet.isEmpty) {
        metrics?.nativeNodesInspectedByDiff = 0;
        metrics?.mutationsProduced = 0;
        return MutationBatch.empty;
      }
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
        final nextChildIds =
            nextParent?.children.toSet() ?? const <NativeNodeId>{};
        for (final childId in prevParent.children) {
          if (!nextChildIds.contains(childId)) {
            removeChildMutations.add(
              RemoveChildMutation(parentId: parentId, childId: childId),
            );
          }
        }
      }
    }

    // 4. Stage 3: DELETE_NODE (reverse topological depth). Compute only
    // depths needed by changed nodes instead of traversing the full tree.
    final prevDepths = <NativeNodeId, int>{};
    final sortedDeletedIds = deletedIds.toList()
      ..sort((a, b) {
        final depthCompare = _depthOf(
          previous,
          b,
          prevDepths,
          inspectedNodes,
        ).compareTo(_depthOf(previous, a, prevDepths, inspectedNodes));
        if (depthCompare != 0) return depthCompare;
        return a.compareTo(b);
      });

    for (final id in sortedDeletedIds) {
      inspectedNodes.add(id);
      deleteNodeMutations.add(DeleteNodeMutation(id: id));
    }

    // 5. Stage 4: CREATE_NODE (topological depth). As above, depth work
    // is bounded by changed nodes and their ancestor paths.
    final nextDepths = <NativeNodeId, int>{};
    final sortedCreatedIds = createdIds.toList()
      ..sort((a, b) {
        final depthCompare = _depthOf(
          next,
          a,
          nextDepths,
          inspectedNodes,
        ).compareTo(_depthOf(next, b, nextDepths, inspectedNodes));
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

        if (node.dartFrame != null && node.dartFrame != Rect.zero) {
          setFrameMutations.add(
            SetFrameMutation(id: id, frame: node.dartFrame!),
          );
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
          if (nextNode.dartFrame != null &&
              prevNode.dartFrame != nextNode.dartFrame) {
            setFrameMutations.add(
              SetFrameMutation(id: id, frame: nextNode.dartFrame!),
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
    final sortedAffectedParents = affectedParents.toList()..sort();
    for (final parentId in sortedAffectedParents) {
      final prevNode = prevNodes[parentId];
      final nextNode = nextNodes[parentId];
      if (prevNode != null && nextNode != null) {
        inspectedNodes.add(parentId);
        _appendMoveMutations(
          parentId: parentId,
          previousChildren: prevNode.children,
          nextChildren: nextNode.children,
          output: moveChildMutations,
        );
      }
    }

    // 10. Stage 9: INSERT_CHILD
    for (final parentId in sortedAffectedParents) {
      final prevParent = prevNodes[parentId];
      final nextParent = nextNodes[parentId];
      if (nextParent != null) {
        inspectedNodes.add(parentId);
        final previousChildIds =
            prevParent?.children.toSet() ?? const <NativeNodeId>{};
        for (var index = 0; index < nextParent.children.length; index++) {
          final childId = nextParent.children[index];
          if (!previousChildIds.contains(childId)) {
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

    final prevDepths = <NativeNodeId, int>{};
    final sortedDeletedIds = deletedIds.toList()
      ..sort((a, b) {
        final depthCompare = _depthOf(
          previous,
          b,
          prevDepths,
          null,
        ).compareTo(_depthOf(previous, a, prevDepths, null));
        if (depthCompare != 0) return depthCompare;
        return a.compareTo(b);
      });

    for (final id in sortedDeletedIds) {
      deleteNodeMutations.add(DeleteNodeMutation(id: id));
    }

    // 2. CREATED NODES: create, frame, properties, events
    final nextDepths = <NativeNodeId, int>{};
    final sortedCreatedIds = createdIds.toList()
      ..sort((a, b) {
        final depthCompare = _depthOf(
          next,
          a,
          nextDepths,
          null,
        ).compareTo(_depthOf(next, b, nextDepths, null));
        if (depthCompare != 0) return depthCompare;
        return a.compareTo(b);
      });

    for (final id in sortedCreatedIds) {
      final node = nextNodes[id]!;
      createNodeMutations.add(
        CreateNodeMutation(id: id, viewType: node.viewType),
      );

      if (node.dartFrame != null && node.dartFrame != Rect.zero) {
        setFrameMutations.add(SetFrameMutation(id: id, frame: node.dartFrame!));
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

      if (nextNode.dartFrame != null &&
          prevNode.dartFrame != nextNode.dartFrame) {
        setFrameMutations.add(
          SetFrameMutation(id: id, frame: nextNode.dartFrame!),
        );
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

      _appendMoveMutations(
        parentId: id,
        previousChildren: prevNode.children,
        nextChildren: nextNode.children,
        output: moveChildMutations,
      );
    }

    // 4. STRUCTURAL EDGE DIFF
    for (final prevParent in prevNodes.values) {
      final nextParent = nextNodes[prevParent.id];
      final nextChildIds =
          nextParent?.children.toSet() ?? const <NativeNodeId>{};
      for (final childId in prevParent.children) {
        if (!nextChildIds.contains(childId)) {
          removeChildMutations.add(
            RemoveChildMutation(parentId: prevParent.id, childId: childId),
          );
        }
      }
    }

    for (final nextParent in nextNodes.values) {
      final prevParent = prevNodes[nextParent.id];
      final previousChildIds =
          prevParent?.children.toSet() ?? const <NativeNodeId>{};
      for (var index = 0; index < nextParent.children.length; index++) {
        final childId = nextParent.children[index];
        if (!previousChildIds.contains(childId)) {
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

  int _depthOf(
    NativeTreeSnapshot tree,
    NativeNodeId id,
    Map<NativeNodeId, int> cache,
    Set<NativeNodeId>? inspectedNodes,
  ) {
    final cached = cache[id];
    if (cached != null) return cached;

    final path = <NativeNodeId>[];
    var current = id;
    var baseDepth = 0;
    while (true) {
      final knownDepth = cache[current];
      if (knownDepth != null) {
        baseDepth = knownDepth;
        break;
      }
      inspectedNodes?.add(current);
      path.add(current);
      final node = tree[current];
      if (node == null) {
        throw StateError(
          'Cannot compute native depth for missing node $current.',
        );
      }
      final parentId = node.parentId;
      if (parentId == null) {
        baseDepth = -1;
        break;
      }
      current = parentId;
    }

    for (var index = path.length - 1; index >= 0; index--) {
      baseDepth++;
      cache[path[index]] = baseDepth;
    }
    return cache[id]!;
  }

  void _appendMoveMutations({
    required NativeNodeId parentId,
    required List<NativeNodeId> previousChildren,
    required List<NativeNodeId> nextChildren,
    required List<MoveChildMutation> output,
  }) {
    final previousIds = previousChildren.toSet();
    final nextIds = nextChildren.toSet();
    final desiredRetained = <NativeNodeId>[
      for (final id in nextChildren)
        if (previousIds.contains(id)) id,
    ];
    final currentRetained = <NativeNodeId>[
      for (final id in previousChildren)
        if (nextIds.contains(id)) id,
    ];

    if (desiredRetained.length < 2) return;
    final order = _MutableOrderSequence(currentRetained);
    for (var index = 0; index < desiredRetained.length; index++) {
      final desired = desiredRetained[index];
      if (order.at(index) == desired) continue;
      order.move(desired, index);
      output.add(
        MoveChildMutation(
          parentId: parentId,
          childId: desired,
          newIndex: index,
        ),
      );
    }
  }
}

/// Mutable implicit treap used only while deriving canonical child moves.
///
/// It exactly mirrors the previous list remove/insert algorithm while reducing
/// each lookup/move from O(C) to expected O(log C), avoiding O(C^2) sibling
/// reorder diffing for large child lists.
class _MutableOrderSequence {
  _MutableOrderSequence(List<NativeNodeId> ids) {
    for (var index = 0; index < ids.length; index++) {
      final node = _OrderNode(
        ids[index],
        priority: _priority(ids[index], index),
        serial: index,
      );
      _nodes[ids[index]] = node;
      _root = _merge(_root, node);
    }
  }

  _OrderNode? _root;
  final Map<NativeNodeId, _OrderNode> _nodes = {};

  NativeNodeId at(int index) {
    if (index < 0 || index >= (_root?.size ?? 0)) {
      throw RangeError.index(index, this, 'index');
    }
    var node = _root!;
    var remaining = index;
    while (true) {
      final leftSize = node.left?.size ?? 0;
      if (remaining < leftSize) {
        node = node.left!;
      } else if (remaining == leftSize) {
        return node.id;
      } else {
        remaining -= leftSize + 1;
        node = node.right!;
      }
    }
  }

  void move(NativeNodeId id, int newIndex) {
    final node = _nodes[id];
    if (node == null) {
      throw StateError('Cannot move unknown retained child $id.');
    }
    final oldIndex = _indexOf(node);
    if (oldIndex == newIndex) return;

    final firstSplit = _split(_root, oldIndex);
    final secondSplit = _split(firstSplit.right, 1);
    final detached = secondSplit.left;
    if (detached == null || detached.id != id) {
      throw StateError('Order sequence lost child $id during move.');
    }
    _root = _merge(firstSplit.left, secondSplit.right);

    final targetSplit = _split(_root, newIndex);
    _root = _merge(_merge(targetSplit.left, detached), targetSplit.right);
  }

  int _indexOf(_OrderNode node) {
    var index = node.left?.size ?? 0;
    var current = node;
    while (current.parent != null) {
      final parent = current.parent!;
      if (identical(parent.right, current)) {
        index += 1 + (parent.left?.size ?? 0);
      }
      current = parent;
    }
    return index;
  }

  static int _priority(NativeNodeId id, int serial) {
    var value = (id.value ^ (serial * 0x9e3779b9)) & 0x7fffffff;
    value = ((value ^ (value >> 16)) * 0x45d9f3b) & 0x7fffffff;
    value = ((value ^ (value >> 16)) * 0x45d9f3b) & 0x7fffffff;
    return (value ^ (value >> 16)) & 0x7fffffff;
  }
}

class _OrderNode {
  _OrderNode(this.id, {required this.priority, required this.serial});

  final NativeNodeId id;
  final int priority;
  final int serial;
  _OrderNode? left;
  _OrderNode? right;
  _OrderNode? parent;
  int size = 1;
}

class _OrderSplit {
  const _OrderSplit(this.left, this.right);
  final _OrderNode? left;
  final _OrderNode? right;
}

bool _higherPriority(_OrderNode a, _OrderNode b) {
  if (a.priority != b.priority) return a.priority > b.priority;
  return a.serial < b.serial;
}

void _recalculate(_OrderNode node) {
  node.size = 1 + (node.left?.size ?? 0) + (node.right?.size ?? 0);
  node.left?.parent = node;
  node.right?.parent = node;
}

_OrderNode? _merge(_OrderNode? left, _OrderNode? right) {
  if (left == null) {
    right?.parent = null;
    return right;
  }
  if (right == null) {
    left.parent = null;
    return left;
  }

  if (_higherPriority(left, right)) {
    left.right = _merge(left.right, right);
    _recalculate(left);
    left.parent = null;
    return left;
  }

  right.left = _merge(left, right.left);
  _recalculate(right);
  right.parent = null;
  return right;
}

_OrderSplit _split(_OrderNode? root, int leftCount) {
  if (root == null) return const _OrderSplit(null, null);
  final leftSize = root.left?.size ?? 0;
  if (leftCount <= leftSize) {
    final split = _split(root.left, leftCount);
    root.left = split.right;
    _recalculate(root);
    root.parent = null;
    split.left?.parent = null;
    return _OrderSplit(split.left, root);
  }

  final split = _split(root.right, leftCount - leftSize - 1);
  root.right = split.left;
  _recalculate(root);
  root.parent = null;
  split.right?.parent = null;
  return _OrderSplit(root, split.right);
}
