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
- key identity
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
same key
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
mark/rebuild if required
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

Reconciliation produces desired logical state.

It does not emit transport calls directly.

```text
Element update
    |
    v
desired layout/native model
    |
    v
engine diff
    |
    v
MutationBatch
```

## Removed elements

Unmount order must be deterministic.

Before releasing native identity:

- deactivate/unmount descendants as specified
- unregister callbacks
- remove native logical state
- emit removal mutation
- release handles only after the host can no longer reference them

## Required tests

At minimum:

- compatible stateless update
- incompatible widget replacement
- StatefulWidget update uses new widget
- State persists across compatible update
- State is disposed exactly once
- keyed child reorder
- callback replacement
- text property update without forced recreation
- layout invalidation propagation
- native-sync-only update
