# Reconciliation Specification

## Purpose

This document defines how immutable widget configuration becomes a persistent Element tree and how updates propagate into layout and native state.

## Core model

```text
Widget
  immutable configuration
       |
       v
Element
  persistent identity/lifecycle
       |
       +--> layout attachment
       |
       +--> native logical attachment
```

## Widget rules

Widgets are immutable.

A widget object may be discarded after an update.

Do not store runtime identity in the widget object.

## Element rules

Elements persist across compatible widget updates.

Each Element has:

- current widget
- parent
- lifecycle state
- key/equality-based identity
- dirty-build flag
- optional state
- child relationships
- optional layout attachment
- optional native logical attachment

## Compatibility

Two widget configurations may update the same Element only when compatibility rules allow it.

Default rule:

```text
same runtime widget type
AND
oldWidget.key == newWidget.key
```

Special framework APIs may refine this rule only through an explicit specification.

## Update order

For a compatible StatefulWidget update:

```text
receive new widget
    |
    v
replace element.widget
    |
    v
replace state.widget reference
    |
    v
didUpdateWidget(oldWidget)
    |
    v
schedule/rebuild according to framework update semantics
```

State MUST see the new widget before rebuild.

## setState

`setState`:

- must validate mounted state
- runs the supplied state mutation synchronously
- marks the owning Element dirty
- schedules framework work

It does not:

- directly perform layout
- directly call FFI
- directly mutate UIKit/Android views

## Invalidation domains

Natively distinguishes:

```text
needsBuild
needsLayout
needsNativeSync
```

A change may affect one or more.

Examples:

### Background colour only

```text
needsBuild      maybe
needsLayout     no
needsNativeSync yes
```

### Text content changes

```text
needsBuild      yes
needsLayout     maybe, because measurement may change
needsNativeSync yes
```

### Button callback changes

```text
needsBuild      yes
needsLayout     no
needsNativeSync yes
```

### Padding changes

```text
needsBuild      yes
needsLayout     yes
needsNativeSync maybe
```

## Identity preservation

Compatible updates should preserve native identity where the conceptual native control persists.

Avoid destroy/recreate for ordinary property changes.

## Key rules

Duplicate sibling keys are an error.

Global-key-like semantics, if introduced, require a dedicated ADR because they affect tree movement and identity.

## Parent data

Parent-specific layout metadata belongs to the relationship between child layout node and parent layout algorithm.

Examples:

- flex
- flex fit
- stack position

Do not store these as unrelated global maps keyed by child objects.

## Reconciliation and native state

Phase 1 reconciliation produces and updates the logical Element tree. It stops at framework state and does not create layout or native state directly. Later phases consume that logical tree to derive layout and platform-neutral native state.
Reconciliation does not emit transport calls directly.

When the compatible prefix and suffix leave one incompatible unkeyed child
on each side, reconcile that child-list slot through a single
`updateChild(oldChild, newWidget, slot)`. The old lifetime ends before the new
one mounts. Observing both sides together lets the existing publication
owner distinguish a direct replacement from a slot that actually emptied
and subsequently refilled.

A single active layout-only branch can occupy the vacated logical slot
without supplying a native replacement. The existing no-slot publication
validates local reflow and promotes it on exact PUBLISHED. An unopened
standalone deletion that also resizes a retained ancestor can instead use
one acknowledged ordinary native commit after the topology and ownership
checks in ADR-0026. Detached presentation roots retain their separate
native ownership.

If mounting a replacement fails after the old layout child has been
unmounted, the layout parent drops the retired child from its logical
traversal. The failed build retains the last committed native projection.
Fresh input can mount the corrected child alongside the surviving Elements.

```text
Widget update
    |
    v
Element reconciliation
    |
    v
logical Element tree
    |
    v
layout phase (Phase 2+)
    |
    v
platform-neutral native logical state (Phase 3+)
    |
    v
engine diff
    |
    v
MutationBatch
```

## Removed elements

Unmount order must be deterministic.

Phase 1 removal is limited to framework lifecycle teardown. The following native teardown responsibilities apply only once the native model and host pipeline exist in later phases.

Before releasing native identity:

- deactivate/unmount descendants as specified
- unregister callbacks
- remove native logical state
- emit removal mutation
- release handles only after the host can no longer reference them

### Retained native search results roots

Under ADR-0044, a measured NativePresentationRoot may retain its Element/native
identity and environment with no application child. A child still requires a
positive local environment. This does not relax navigation readiness/release.
Search results reconcile to empty only after native completed dismissal; normal
unmount invokes dispose and unregisters results-owned listeners. Reopening creates
a fresh application lifetime even with identical keys/bounds. Cached hidden
geometry cannot mount results. Public onActiveChanged is not a disposal-completion
callback; application-owned controllers/data and arbitrary asynchronous work remain
application responsibilities. ADR-0026 bounds pending replacement and hidden native
cleanup; exact PUBLISHED, ordinary guards and native interaction ownership remain.

## Required tests

- compatible stateless update (implemented in Phase 1: `packages/natively_framework/test/stateless_lifecycle_test.dart`)
- incompatible widget replacement (implemented in Phase 1: `packages/natively_framework/test/widget_compatibility_test.dart`)
- StatefulWidget update uses new widget (implemented in Phase 1: `packages/natively_framework/test/stateful_lifecycle_test.dart`)
- State persists across compatible update (implemented in Phase 1: `packages/natively_framework/test/stateful_lifecycle_test.dart`)
- State is disposed exactly once (implemented in Phase 1: `packages/natively_framework/test/stateful_lifecycle_test.dart`)
- keyed child reorder (implemented in Phase 1: `packages/natively_framework/test/keyed_movement_test.dart`)
- callback replacement (planned for native event model phase)
- text property update without forced recreation (planned for native control phase)
- layout invalidation propagation (planned for Phase 2: Layout kernel)
- native-sync-only update (planned for Phase 3: Engine/native model)

## Observed native property baseline (ADR-0022)

A materializer may supply an observed diff base: the last successfully committed
desired snapshot with authoritative native property observations overlaid.
Desired materialization remains independent. Every reconciliation captures an
immutable observation generation; success acknowledges only that capture,
including an empty mutation batch, while failure acknowledges nothing. Newer
observations remain pending for a subsequent pass. Removing a native node
invalidates its observations; they never migrate to a replacement lifetime.
