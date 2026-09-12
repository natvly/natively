// Native-state diffing engine for Natively.
//
// Conforms to ADR-0003, docs/MUTATION_ORDERING.md, and ARCHITECTURE.md.

import 'package:natively_native_model/natively_native_model.dart';

/// Computes canonical [MutationBatch]es by diffing a previous committed
/// [NativeTreeSnapshot] against a next desired [NativeTreeSnapshot].
class NativeDiffer {
  const NativeDiffer();

  /// Produces a deterministic [MutationBatch] that transforms [previous] into [next].
  MutationBatch diff({
    required NativeTreeSnapshot previous,
    required NativeTreeSnapshot next,
  }) {
    if (identical(previous, next) || previous == next) {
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

    final prevIds = prevNodes.keys.toSet();
    final nextIds = nextNodes.keys.toSet();

    final deletedIds = prevIds.difference(nextIds);
    final createdIds = nextIds.difference(prevIds);
    final retainedIds = prevIds.intersection(nextIds);

    // A retained NativeNodeId represents the same conceptual native entity.
    // Changing its semantic native type would require replacing the native
    // control, so materialisation must allocate a new ID instead.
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

    // -------------------------------------------------------------------------
    // 1. DELETED NODES: unregister all events. Structural edge removals are
    //    derived independently below so retained children can be reparented out
    //    of a deleted parent before that parent is deleted.
    // -------------------------------------------------------------------------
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

    // -------------------------------------------------------------------------
    // 2. CREATED NODES: create, set frame, properties, events. Child
    //    attachments are derived from edge differences below.
    // -------------------------------------------------------------------------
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

    // -------------------------------------------------------------------------
    // 3. RETAINED NODES: diff frame, properties, events, and sibling order.
    // -------------------------------------------------------------------------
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

      // NativeNullValue is mutation-only. Omission from desired state means
      // reset the host property to its default/unset state.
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

      // MOVE_CHILD is only for edges that remain attached to the same parent.
      // Removed/reparented edges are detached before this stage and newly
      // attached edges are inserted afterwards, so indices are computed over
      // the retained sibling set.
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

    // -------------------------------------------------------------------------
    // 4. STRUCTURAL EDGE DIFF: derive removals and insertions from parent-child
    //    edge differences, independently of node creation/deletion identity.
    //    This is required for retained children that move out of deleted
    //    parents, as well as ordinary reparenting between retained parents.
    // -------------------------------------------------------------------------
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

    // -------------------------------------------------------------------------
    // 5. SORT MUTATIONS INTO CANONICAL ORDER (docs/MUTATION_ORDERING.md)
    // -------------------------------------------------------------------------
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

    // deleteNodeMutations are already sorted in reverse topological order.
    // createNodeMutations are already sorted in topological order.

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
