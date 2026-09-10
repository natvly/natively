# ADR-0006: Native-First Capability Model

**Status:** Accepted

## Context

Natively aims to render real native components.

Flutter exposes some concepts that map naturally to platform controls and others that depend on Flutter's custom painting/compositing stack.

If Natively attempts to force all such APIs into native views, it will accumulate approximations and platform-specific hacks.

## Decision

Natively classifies features into:

1. native control
2. native composition/platform layer
3. native platform subsystem
4. graphics-surface requirement
5. unsupported

When a real native control exists and satisfies the feature semantics, Natively uses that control.

Simple decoration may use native view/layer primitives.

Features requiring arbitrary custom graphics are not faked through ad-hoc native view hierarchies. They remain unsupported until an optional graphics surface is deliberately designed.

## Consequences

Positive:

- preserves the project's native identity
- prevents fake support
- reduces accidental renderer reimplementation
- makes platform-specific capabilities explicit
- keeps graphics concerns isolated

Cost:

- some Flutter APIs will remain unsupported initially
- feature coverage grows more slowly
- platform-specific behavioural differences must be documented

## Reversal conditions

A future graphics-surface architecture may expand supported capabilities through a separate ADR without removing the native-first rule.
