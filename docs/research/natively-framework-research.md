# Natively Framework Research Report

**Status:** Informational only  
**Authority:** Non-normative background research  
**Project:** Natively  
**Purpose:** Preserve research, reasoning, alternatives, and context that informed the initial architecture.

> This document is not an implementation specification.
>
> If this report conflicts with `AGENTS.md`, `ARCHITECTURE.md`, an accepted ADR, or a normative domain specification under `docs/`, the authoritative document wins.

## Authority hierarchy

Use this order when two documents disagree:

```text
1. AGENTS.md
2. ARCHITECTURE.md
3. Accepted ADRs
4. Normative domain specifications under docs/
5. QUALITY_BAR.md / SUPPORTED_SURFACE.md / ROADMAP.md
6. Research reports and background notes
```

Research documents explain **why ideas were explored**. They do not grant permission to bypass current architectural rules.

## Research question

How should an open-source Dart application framework be designed so developers can write Flutter-like Dart application code while rendering real native platform controls on iOS and Android?

The intended direction is:

```text
Dart application
    |
    v
declarative Natively framework
    |
    v
reconciliation + Dart-owned layout
    |
    v
platform-neutral native state
    |
    v
small FFI boundary
    |
    +---------------------+
    |                     |
    v                     v
UIKit                Android Views
```

The framework should remain understandable and maintainable by humans even when large portions are implemented with AI coding agents.

## Primary goals identified during research

Natively should prioritise:

1. real native platform controls
2. deterministic and testable framework semantics
3. Flutter-like developer ergonomics where intentionally supported
4. Dart-owned structural layout
5. direct native interop through a small C ABI
6. FFI to JNI on Android where JVM APIs are required
7. one canonical mutation pipeline
8. modular package boundaries
9. clean-room implementation
10. AI-assisted development governed by repository specifications rather than ad-hoc prompts

## Runtime/tooling direction

A major conclusion was that Natively should avoid rebuilding the entire application toolchain.

The initial strategy is to evaluate Flutter Zero as the runtime/tooling substrate for:

- Dart runtime integration
- debug/JIT execution
- release/AOT compilation
- build orchestration
- device launching
- VM service/debugging
- hot reload infrastructure
- hot restart infrastructure
- platform bootstrap

This remains a hypothesis until the mandatory feasibility spike passes.

The production framework must not depend directly on Flutter Zero internals throughout the codebase. Runtime-specific integration belongs behind a narrow adapter.

See:

- `docs/PRE_IMPLEMENTATION_GATE.md`
- `spikes/flutter_zero/`
- ADR-0005

## Layout research

The preferred layout direction is not Yoga and not native structural layout.

The core model is:

```text
Constraints go down.
Sizes go up.
Parents set positions.
```

The reasons include:

- closer semantic alignment with Flutter's box-constraint model
- one shared layout model across iOS and Android
- deterministic unit testing
- less platform drift
- better compatibility potential for Row, Column, Padding, Align, Stack, Flexible, Expanded, and similar primitives

Native controls may provide intrinsic measurement where platform metrics are required, especially text.

Native measurement should answer questions such as:

```text
"How large is this exact native text style under these constraints?"
```

It should not take ownership of structural layout.

See:

- `docs/LAYOUT.md`
- ADR-0001

## Native interop research

The preferred interop boundary is a small, versioned C ABI.

Conceptual platform paths:

```text
iOS:
Dart -> FFI -> C ABI -> Swift/Objective-C -> UIKit

Android:
Dart -> FFI -> C ABI -> C/C++ -> JNI -> Kotlin/Java -> Android Views
```

The ABI should carry platform-neutral mutations, measurements, events, and environment data.

It should not expose widget-specific layout semantics.

See:

- `docs/FFI_ABI.md`
- ADR-0002

## Mutation pipeline research

A single semantic mutation pipeline is important.

Correct direction:

```text
framework semantics
    |
    v
MutationBatch
    |
    +-------------------+
    |                   |
    v                   v
FFI transport       development transport
```

The development transport must not become an independent renderer with its own widget interpretation.

See ADR-0003.

## Node-model research

The architecture should distinguish:

```text
Widget
Element
LayoutNode
NativeNode
PlatformObject
```

These concepts are intentionally not one-to-one.

Layout-only constructs may have no native platform view at all.

Native controls should materialise real platform objects where appropriate.

See `docs/NODE_MODEL.md`.

## Platform capability research

Not every Flutter concept has a natural native-view equivalent.

Features should therefore be classified before implementation:

```text
A. Native control
B. Native composition/platform layer
C. Native platform subsystem
D. Graphics-surface requirement
E. Unsupported
```

This avoids fake support and prevents the framework from gradually becoming a custom renderer without an explicit architectural decision.

See:

- `docs/PLATFORM_CAPABILITIES.md`
- ADR-0006

## Text input research

Text input deserves its own subsystem because it includes:

- focus
- cursor
- selection
- composing regions
- IME behaviour
- keyboard integration
- secure entry
- autofill
- programmatic updates
- native-to-Dart synchronisation
- feedback-loop prevention

The preferred direction is to use real native editors and preserve native editing behaviour rather than reimplementing a complete text engine in Dart.

See `docs/TEXT_INPUT.md`.

## Animation research

The preferred architectural direction is:

```text
Dart owns animation intent.
Native platform executes supported animations.
```

This can reduce per-frame FFI traffic and preserve native compositing behaviour.

Layout-affecting animations may require more complex coordination and are intentionally deferred.

See:

- `docs/ANIMATIONS.md`
- ADR-0007

## Flutter compatibility research

Natively should never claim compatibility based only on familiar class names.

Compatibility should be measured against observable behaviour and pinned public API shapes.

The initial compatibility baseline is documented separately and must not float with "latest stable".

See:

- `docs/API_FIDELITY.md`
- `docs/COMPATIBILITY.md`
- `docs/COMPATIBILITY_BASELINE.md`
- `docs/TESTING.md`

## AI-assisted engineering findings

Framework development with AI benefits from strong repository-level constraints.

The most important guardrails identified were:

- architecture lives in Markdown specifications and ADRs
- AI must inspect existing abstractions before adding new ones
- architecture changes require ADRs
- unsupported APIs must fail loudly rather than pretend to work
- public compatibility claims require conformance tests
- expected values must be independent of the implementation being tested
- module dependency direction should eventually be enforced in CI
- vertical slices are preferred over wide but shallow feature coverage
- bugs should be traced to violated invariants rather than patched visually
- comments and examples must not overclaim compatibility
- conceptual pseudocode must not be mistaken for real Flutter-compatible API syntax

See:

- `AGENTS.md`
- `AI_WORKFLOW.md`
- `QUALITY_BAR.md`
- `docs/DEFINITION_OF_DONE.md`
- `docs/FEATURE_ADMISSION_TEMPLATE.md`

## Testing research

The test strategy should combine:

- unit tests
- property/invariant tests
- reconciliation lifecycle tests
- layout conformance fixtures
- mutation-diff tests
- ABI tests
- iOS native-view-tree integration tests
- Android native-view-tree integration tests
- end-to-end sample applications
- limited visual smoke testing

Where Flutter compatibility is claimed, Flutter may be used as a behavioural oracle for the pinned compatibility baseline.

The oracle should compare observable outputs, not copy Flutter implementation source.

See `docs/TESTING.md`.

## Clean-room position

Natively is intended to be independently designed.

Research may use:

- public documentation
- public APIs
- observable behaviour
- compatible open-source projects
- standards and platform documentation

Research must not be treated as permission to copy proprietary implementation code.

See ADR-0004.

## Open-source licence

The project is intended to be open source, but the final licence remains deliberately undecided.

Candidate licences include:

- Apache-2.0
- BSD-3-Clause
- MIT

The maintainer must make the final decision before public release or accepting external contributions.

See `docs/LICENSE_DECISION.md`.

## How AI agents should use this report

AI agents MAY use this report to:

- understand historical context
- understand why certain alternatives were explored
- identify relevant authoritative specifications
- avoid repeating already-resolved research

AI agents MUST NOT use this report to:

- override an ADR
- introduce an undocumented dependency
- infer unsupported public APIs
- reverse architectural decisions
- skip required tests
- treat exploratory ideas as approved implementation requirements

When this report and a normative specification disagree, follow the normative specification and mention the discrepancy in the task report if it matters.

## Final research conclusion

The most promising direction for Natively is a framework that is:

```text
Dart-first
declarative
Flutter-familiar
constraint-based
native-control-driven
FFI-first
modular
clean-room
testable
honest about unsupported features
```

The research phase should now be considered background context.

Implementation decisions should proceed through the authoritative specifications and ADR process.
