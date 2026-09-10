# ADR-0007: Prefer Native Animation Execution

**Status:** Accepted as architectural direction

## Context

Natively renders real native controls.

Driving all animations frame-by-frame from Dart would increase runtime/FFI traffic and can undermine the benefit of native platform compositing and control behaviour.

At the same time, Dart must retain declarative application-state ownership.

## Decision

For supported properties/subsystems, Dart specifies animation intent and the native host performs the animation.

Structural layout animations that affect broader layout may require Dart participation and must be designed separately.

Native animation state must never silently become the application's source of truth.

## Consequences

- native animation performance can be preserved
- FFI traffic can remain low
- interruption/completion contracts become important
- not every Flutter animation primitive maps directly
- deterministic fake clocks are required for framework tests

## Reversal conditions

Specific animation categories may use a Dart-driven strategy if profiling or semantics require it, but that decision must be documented.
