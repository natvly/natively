# AI-Assisted Engineering Workflow

This document describes how Natively should be built with AI coding agents without allowing the repository to drift into an unmaintainable architecture.

## Principle

AI is an implementation accelerator, not the architecture authority.

Architecture lives in repository specifications and ADRs.

## Mandatory first implementation task

Before any production framework task, the AI must execute the Flutter Zero feasibility spike.

Prompt:

```text
Read AGENTS.md and docs/PRE_IMPLEMENTATION_GATE.md.
Work only inside spikes/flutter_zero/.
Execute the feasibility plan and complete RESULTS.md.
Do not create Natively framework production code.
```

Only after the gate passes may Phase 0/1 implementation begin.

## Work unit

The preferred work unit is a small vertical slice with a written task specification.

Good:

```text
Implement SizedBox width/height constraint semantics with unit,
property, and Flutter-conformance tests.
```

Bad:

```text
Implement the layout engine.
```

## Task preparation

Before giving a coding agent a task, prepare:

1. goal
2. owning module
3. files/specs to read
4. semantic requirements
5. non-goals
6. invariants
7. examples
8. required tests
9. definition of done

Use `docs/TASK_SPEC_TEMPLATE.md`.

### Mandatory API-fidelity clause in coding prompts

If a task touches a Flutter-like public API, the prompt given to the coding agent must explicitly require the full pinned-baseline API-fidelity audit from `docs/API_FIDELITY.md` **before implementation and again before completion**. It is not sufficient for the repository documents to imply this requirement.

The prompt must require every constructor parameter and relevant public property to be classified as:

- admitted now,
- deferred to a named later subsystem/phase with a concrete native implementation path, or
- not admitted with a native-capability reason.

No agent prompt may describe a Flutter-like surface or phase as complete while any baseline parameter/property remains unaudited.

## Context given to the AI

For most tasks, give the agent:

- `AGENTS.md`
- the relevant architecture/spec document
- the owning module
- neighbouring abstractions
- relevant tests
- relevant ADRs
- the task specification

Do not dump the entire repository into context unless necessary.

Too much unrelated context encourages pattern imitation from code that may not own the problem.

## Mandatory first response from an agent

Before editing code, the agent should report:

```text
Task owner:
- natively_layout

Existing abstractions inspected:
- BoxConstraints
- LayoutNode
- SingleChildLayoutNode

Invariants affected:
- LAYOUT-001
- LAYOUT-004

Files expected to change:
- ...

Architecture change required:
- no
```

This forces the agent to understand the existing system before generating code.


## Runtime work

Treat runtime/tooling integration as a separate workstream from framework semantics.

When an AI task touches Flutter Zero, it must state whether the change belongs to:

```text
runtime bootstrap
frame scheduling
hot reload/reassemble
hot restart/reset
environment ingress
build/tooling integration
```

It must not use a runtime task as justification to modify layout or reconciliation semantics.

For hot reload tasks, require tests proving:

- compatible State survives
- Element identity survives where expected
- native control identity survives where expected
- affected code rebuilds
- layout only reruns where invalidated
- native mutations reflect the new configuration

For hot restart tasks, require tests proving:

- old State is not retained
- native callbacks are removed
- native NodeId registry is reset
- old native application hierarchy is removed/reset
- a fresh `main()`/root bootstrap produces a clean application tree


## Milestone method

Build from complete vertical slices.

### Milestone 0: repository constitution

Create specs, boundaries, tests, CI, ADRs, formatting, lints.

No widgets beyond the minimum test scaffolding.

### Milestone 1: framework lifecycle

Prove:

```text
Widget -> Element -> State -> rebuild -> compatible update
```

with no native host required.

### Milestone 2: layout kernel

Implement:

- geometry
- constraints
- leaf sizing
- single-child layout
- multi-child positioning

No native controls yet except test doubles.

### Milestone 3: canonical mutation pipeline

Prove:

```text
desired native state -> diff -> mutation batch
```

using an in-memory fake host.

### Milestone 4: iOS first vertical slice

Implement a tiny application using:

- Text
- Button
- Column
- Padding

with real UIKit controls.

### Milestone 5: Android parity

Run the same semantic fixture through Android Views.

### Milestone 6: text measurement

Introduce native measurement as a narrow service.

Do not let measurement architecture leak into structural layout.

### Milestone 7: flex

Implement Row/Column/Flexible/Expanded with exhaustive bounded and unbounded tests.

### Milestone 8: stack and positioning

### Milestone 9: scrolling and lazy lists

### Milestone 10: navigation and platform containers

## Review checkpoints

Stop feature work at each milestone and review:

- module boundaries
- public API creep
- duplicate abstractions
- platform-specific leakage
- test independence
- unsupported behaviours
- performance only after correctness

## Rule for fixes

When a bug is found, ask:

```text
Is this:
1. wrong specification?
2. wrong abstraction?
3. wrong implementation?
4. wrong test?
5. missing invalidation?
6. platform mismatch?
```

Do not immediately patch the visible symptom.

## Rule for AI-generated fixes

An AI fix must include:

- root cause
- violated invariant
- why the chosen module owns the fix
- regression test
- explanation of why no new abstraction was needed, or justification if one was added

## Preventing monoliths

Enforce:

- narrow packages
- explicit dependency graph
- no wildcard "utils" package
- no "Manager" classes that accumulate unrelated ownership
- no bridge object that knows widget semantics
- no layout object that knows FFI
- no native host object that knows Element lifecycle
- no global service locator for framework internals

## Preventing duplication

Before new code:

```text
search exact concept
search neighbouring names
inspect base classes
inspect interfaces
inspect tests
```

If two abstractions overlap by more than one responsibility, stop and reconcile them.

## Preventing silent architecture changes

Any change to a dependency arrow or lifecycle sequence requires an ADR.

CI should eventually validate dependency boundaries automatically.

## Preventing superficial layout correctness

Every layout feature needs:

- examples
- invariant tests
- bounded constraints
- unbounded constraints where relevant
- min-only constraints
- max-only constraints
- tight constraints
- zero-size constraints
- nested composition
- invalid-case behaviour
- Flutter conformance where compatibility is claimed

## Avoiding huge AI tasks

Never ask an agent to:

- implement all widgets
- port Flutter
- build all native hosts
- "fix layout"
- "make it production ready"

Break the request until one human can review the resulting conceptual change.

## Commit discipline

Prefer one semantic change per commit.

A useful commit should answer:

```text
What invariant became true after this commit?
```

## AI self-review prompt

Before accepting an AI task, require it to answer:

```text
1. What existing abstraction did you reuse?
2. What architectural boundary could this change accidentally violate?
3. Which edge case is most likely still wrong?
4. Which test is independent of your implementation?
5. Did you expose any API that is not fully supported?
6. Did you add any magic constants?
7. Did you change any dependency direction?
8. Did you change memory ownership or threading assumptions?
9. What would a human maintainer find surprising here?
```
