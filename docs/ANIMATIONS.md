# Animation Architecture

## Status

ADR-0067 admits experimental implicit layout animation on iOS and Android.
See the [app guide](IMPLICIT_LAYOUT_ANIMATIONS.md) and
[display-driven layout contract](adr/0067-implicit-layout-animation.md).
This document describes the broader design for other animation categories.

## Goal

Natively should use native animation capabilities when doing so preserves the declarative semantics of the Natively API.

Natively should not default to sending one FFI geometry/property mutation for every animation frame when the native platform can perform the animation correctly itself.

## Principle

Dart owns **declarative animation intent**.

The native host may own **animation execution**.

Example:

```text
Dart:
animate opacity from current -> 0
duration: 300 ms
curve: easeInOut

        |
        v

Mutation / animation command

        |
        v

UIKit / Android executes native animation
```

## Why

Native execution can provide:

- lower Dart/FFI traffic
- platform-integrated timing
- smooth native compositing
- native interruption behaviour
- better alignment with native UI

## Animation classes

### Native property animation

Preferred for properties the native platform can animate correctly:

- opacity
- frame/position/size where safe
- transform
- native colour properties
- certain decoration properties

### Layout-affecting animation

Requires special care.

If animation changes structural layout that affects siblings/ancestors, Dart may need to participate in intermediate geometry or provide an explicit native-layout animation plan.

Do not assume every layout animation can be delegated independently to one native view.

### Native subsystem animation

Examples:

- navigation transitions
- sheet presentation
- scrolling
- native control state animations

Prefer the native subsystem.

### Graphics-surface animation

Belongs to the future graphics-surface architecture, not the native-control core.

## State ownership

The declarative application state remains in Dart.

A native animation must report completion/interruption where application semantics require it.

Do not make the native host the hidden source of application truth.

## Interruption

Every animation API must define:

- what happens when target changes mid-animation
- current-value semantics
- cancellation
- completion callback behaviour
- removal of the animated node
- hot reload
- hot restart

## Identity

Animation should not require recreating the native control.

## Mutation model

If animation support is added to the canonical mutation protocol, it must be transport-neutral.

Possible conceptual operation:

```text
ANIMATE_PROPERTIES(
  nodeId,
  changes,
  duration,
  curve,
  generation
)
```

Exact ABI/wire design is deferred.

The development transport must consume the same semantic animation command as production.

## Flutter compatibility

Do not promise that Flutter's animation internals are reproduced.

Compatibility should be defined at public observable behaviour for supported APIs.

## Testing

Required:

- start/end values
- completion
- cancellation
- retargeting
- node removal
- event ordering
- native identity preservation
- iOS integration
- Android integration
- hot reload
- hot restart
- deterministic fake animation clock for framework tests

## Guardrail

An AI must not implement `Animated*` widgets by adding a timer and firing FFI updates every few milliseconds unless an accepted ADR explicitly chooses that strategy for a specific case.
