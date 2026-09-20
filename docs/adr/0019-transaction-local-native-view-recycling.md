# ADR-0019: Transaction-local Native View Recycling

- Status: Accepted for Phase 11C
- Scope: `ListView`, `GridView`, native host object lifetime
- Supersedes: ADR-0018 section "No Native Platform View Recycling" for Phase 11C and later

## Context

Phase 11B established bounded lazy materialisation, native scrolling, predictive
runway preparation, prepared-viewport gating, and direct large relocation. Logical
children that leave the retained range are still unmounted normally. Their native
logical nodes are deleted and entering children receive new logical node IDs.

That lifecycle is correct, but a non-overlapping range change can still cause the
platform hosts to destroy and allocate a similar set of `UIView` / Android `View`
objects even though the number of live objects remains bounded.

Natively must improve that allocation behaviour without transferring Dart `State`
from one logical item to another, surrendering structural layout to native collection
widgets, or creating a second mutation pipeline.

## Decision

Natively recycles compatible platform objects **inside one already-validated canonical
mutation transaction**.

The logical pipeline remains unchanged:

```text
old logical child leaves range
        |
        v
Element/State teardown
        |
        v
DELETE_NODE(old NativeNodeId)
        |
        |  host detaches + scrubs compatible platform object
        v
transaction-local recycle pool
        |
        v
CREATE_NODE(new NativeNodeId, same admitted native type)
        |
        v
same physical platform object rebound to new logical ID
```

The recycle pool exists only while the current mutation batch is being applied. It is
keyed by the exact admitted host family (`UIView`, `UILabel`, `UIButton` and Android
equivalents). Objects that are not rebound before the batch ends are released.

`UIScrollView` / `NativelyScrollView` is explicitly excluded because it owns gesture,
scroll-position, animation, callback, and prepared-viewport state whose lifecycle is
not equivalent to a normal cell leaf/container.

## Identity contract

These identities remain distinct:

```text
Widget configuration
Element / State
LayoutNode
NativeNodeId
physical UIView / Android View
```

Phase 11C reuses only the final physical object. A recycled platform object does **not**
carry Dart Element or State identity to another list item. Keys and normal framework
reconciliation continue to decide logical identity.

## Why transaction-local instead of a persistent cache

The canonical native diff already emits teardown before creation for replaced nodes:
events are unregistered, children are removed, old nodes are deleted, then entering
nodes are created and inserted. The host can therefore reuse objects without a new
wire opcode or a parallel renderer.

A transaction-local pool has three useful properties:

1. memory remains bounded by the current replacement batch;
2. stale offscreen objects are never retained merely in case they may be useful later;
3. failed Phase-A validation still performs zero live-host mutation and zero recycling.

## Sanitisation requirement

Before rebinding, the host must restore admitted mutable state to fresh-object
semantics. This includes, where applicable:

- parent/hierarchy attachment and layout params;
- opacity, visibility, interaction/enabled state;
- transforms, pivots, masks, clipping and outline state;
- Natively decoration layers/drawables and image state;
- text/title content, text metrics/style defaults;
- click/gesture registrations;
- platform theme background/foreground state on Android.

Android stores an identity-keyed baseline snapshot for recyclable objects so themed
`Button`/`TextView` defaults can be restored instead of replaced with guessed colours
or drawables. The baseline is retained only while the physical object is live and is
removed if a detached object is not reused.

## Native collection widgets remain out of scope

This does not introduce `UITableView`, `UICollectionView`, or `RecyclerView` as the
owner of Natively list geometry or data. Dart continues to own retained ranges,
ordering, layout, keys, and logical lifecycle. UIKit/Android remain the physical
controls and scrolling hosts.

## Instrumentation

Each host exposes test/benchmark counters for the most recently committed mutation
batch:

- newly allocated platform views;
- transaction-local recycled platform views.

A non-overlapping compatible range replacement should therefore be able to report
new logical nodes while allocating zero replacement platform objects for compatible
host families.

## Acceptance criteria

Phase 11C is complete when:

- compatible `UIView`/label/button replacements reuse the identical physical object;
- cross-type replacement does not reuse an incompatible object;
- scroll containers are never recycled;
- stale visual, text, transform, clip, decoration, or event state cannot leak;
- recycling remains transaction-local and bounded;
- existing ListView/GridView logical lifecycle and keyed identity tests still pass;
- iOS and Android native recycling acceptance tests pass;
- the existing prepared-viewport and scrollbar correctness guarantees remain intact.
