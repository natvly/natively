# Mutation Ordering Specification

## Purpose

This document defines the canonical deterministic semantic ordering of mutations within a `MutationBatch`.

Per ADR-0003, exactly one platform-neutral `MutationBatch` is produced by `natively_engine`, and all transports (FFI, development, fake host) consume this same batch.

To ensure host validity and avoid invalid intermediate states, mutation execution must adhere to strict sequencing invariants.

## Invariants

The mutation stream must satisfy these lifecycle invariants:

1. **Existence before Attachment**: A native node must be created before it can be inserted into any parent or have properties/events configured.
2. **Clean Event Teardown**: Event registrations must be unregistered before their owning node is removed or deleted.
3. **No Dangling Hierarchy References**: Every parent-child edge that disappears must be removed before either endpoint is deleted. This includes reparenting a retained child out of a parent that is itself being deleted.
4. **Bottom-Up Deletion**: When deleting a subtree of nodes, descendant nodes must be detached and deleted before their ancestors are deleted.
5. **Top-Down Creation**: When creating a subtree of nodes, ancestor nodes must be created before their children are inserted.
6. **Atomic Commit**: A `MutationConsumer` must apply a complete `MutationBatch` atomically. If consumption fails, observable host state must remain exactly as it was before the batch.
7. **Deterministic Order**: Given identical previous and next native logical snapshots, the emitted `MutationBatch` must be strictly identical in ordering and contents.

## Canonical Mutation Stages

Within a single `MutationBatch`, mutations are ordered across nine deterministic stages:

### Stage 1: UNREGISTER_EVENT
- `UnregisterEventMutation(nodeId, eventType)`
- Unregisters event listeners for:
  - events removed from persistent nodes
  - all events on nodes that are marked for deletion
- Ordered deterministically by `nodeId`, then by `eventType`.

### Stage 2: REMOVE_CHILD
- `RemoveChildMutation(parentId, childId)`
- Detaches every parent-child edge present in the previous snapshot but absent from the next snapshot, including:
  - children removed from persistent parents
  - edges owned by nodes marked for deletion
  - retained children being reparented out of deleted parents
- Ordered deterministically by `parentId`, then by `childId`.

### Stage 3: DELETE_NODE
- `DeleteNodeMutation(id)`
- Deletes nodes that exist in previous snapshot but not in next snapshot.
- Ordered in **reverse topological depth** (deepest nodes first, bottom-up), with ties broken by ascending `nodeId`.

### Stage 4: CREATE_NODE
- `CreateNodeMutation(id, viewType)`
- Creates nodes that exist in next snapshot but not in previous snapshot.
- Ordered in **topological depth** (shallowest nodes first, top-down), with ties broken by ascending `nodeId`.

### Stage 5: SET_FRAME
- `SetFrameMutation(id, frame)`
- Updates the geometry of:
  - newly created nodes
  - persistent nodes whose `frame` changed
- Ordered deterministically by ascending `nodeId`.

### Stage 6: SET_PROPERTY
- `SetPropertyMutation(id, name, value)`
- Applies properties to:
  - newly created nodes
  - persistent nodes with added or modified properties
  - persistent nodes with cleared/removed properties (emitted as `NativeNullValue()`)
- Ordered deterministically by ascending `nodeId`, then by alphabetical property `name`.

### Stage 7: REGISTER_EVENT
- `RegisterEventMutation(id, eventType)`
- Registers event listeners for:
  - newly created nodes with events
  - persistent nodes with newly added event types
- Ordered deterministically by ascending `nodeId`, then by alphabetical `eventType`.

### Stage 8: MOVE_CHILD
- `MoveChildMutation(parentId, childId, newIndex)`
- Reorders persistent children within a parent where relative positions changed.
- Ordered deterministically by `parentId`, then by `newIndex`.

### Stage 9: INSERT_CHILD
- `InsertChildMutation(parentId, childId, index)`
- Attaches every parent-child edge present in the next snapshot but absent from the previous snapshot, including newly created children and retained children being reparented.
- Ordered deterministically by `parentId`, then by ascending `index`.

## Property Clearing Semantics

`NativeNullValue` is a mutation-only clear sentinel. It is not valid desired `NativeNode.properties` state. Desired state represents an unset/default property by omitting that property key entirely.

When a property was present in the previous snapshot for a node, but is absent from the next snapshot, it is explicitly cleared by emitting:

```dart
SetPropertyMutation(
  id: nodeId,
  name: propertyName,
  value: const NativeNullValue(),
)
```

This guarantees explicit, unambiguous native host reset behaviour without requiring node deletion and recreation.


## Transaction Semantics

A `MutationBatch` is the semantic transaction boundary. Consumers must apply it atomically. If any mutation fails, the consumer must expose exactly the same host state it exposed before `consume(batch)` began. The engine advances its committed logical snapshot only after successful consumption.

## Navigation commands (Phase 14 / ABI v4)

Navigation is an additional command stage after the ordinary nine node-diff stages
(and queued control commands), through the existing additional-mutation pipeline.
Create the Navigator/route root registry nodes before preparing their containers.
Content-ready follows the complete ordinary node/frame/property/attachment batch
for the exact measured generation. Begin is permitted only when every incoming
presentation is ready; a new pre-visible-frame metric invalidates readiness.

Whole-batch validation includes navigation state and ownership before applying any
node mutation. Transport success accepts commands only. Native events emitted on
the commit stack use the existing deferred event queue; no nested engine flush.
At terminal settlement Dart validates identity, actual revision and projection,
adopts once, then queues acknowledgement. Native release proof precedes ordinary
unmount/removal/delete mutations. Until release arrives, exits and the active
transaction remain retained. A native committed pop produces acknowledgement and
cleanup, never a second prepare/pop command. Native cancellation preserves stack,
results, editing and mounted content.

Pure byte decoders validate framing and record-local constraints. Installed native
adapters must additionally validate shadow revisions/topology/owner edges and
full-batch atomicity. Hosts without an adapter reject navigation in validation with
-21, including batches that also contain otherwise valid ordinary node mutations.
