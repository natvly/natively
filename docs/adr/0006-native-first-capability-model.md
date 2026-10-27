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


## Accepted amendment — native alternatives before rejection, 2026-10-27

**Approval:** owner, 2026-10-27, framework-wide policy; not a new renderer,
measurement, lifecycle or interaction approval.

A newer preferred API's availability alone does not make a feature unsupported
on an older supported runtime or another platform. Assess existing supported
native alternatives against the feature's essential semantics first. Prefer a
validated alternative preserving ownership, layout, identity, interaction,
accessibility, explicit supported requests and current native defaults. Native
appearance can differ; silently dropping content or materially changing behavior
cannot serve as a fallback.

The owner's same-day clarification explicitly admits intentional, documented and
tested no-ops as compatibility behavior. An absent newer API does not by itself
require an exception. Specify the boundary, effects and content/functional limits,
provide capability information where callers need it, and test both sides of the
boundary. No-ops cannot be invented to hide missing implementation or silently
remove essential functionality. See AGENTS.md's Public API policy.

When neither a native mapping nor declared compatibility behavior covers a
request, expose the limitation so applications can adapt and fail that unsupported
request clearly and actionably. Unverified alternatives remain unverified, not
impossible. Existing capability classes and approval gates continue to apply; native composition is not permission to emulate
an interaction or evade approved structural-layout ownership.

The normative decision process lives in
[COMPATIBILITY](../COMPATIBILITY.md#native-alternatives-across-platforms-and-runtime-versions).
[PLATFORM_CAPABILITIES](../PLATFORM_CAPABILITIES.md) references it in feature
admission. Existing feature-specific exceptions are not automatically rewritten.
The current joint AppBar audit must apply this process on both platforms before
proposing runtime exclusions.
