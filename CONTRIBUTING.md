# Contributing to Natively

## Before contributing

Read `AGENTS.md`, `ARCHITECTURE.md`, and the specification for the area you are changing.

## Change categories

### Behavioural change

Requires:

- specification alignment
- tests
- conformance update if public semantics change

### Architecture change

Requires an ADR.

### Public API addition

Requires:

- semantic specification
- supported-surface entry
- tests
- documentation
- compatibility classification

### Native boundary change

Requires:

- ABI review
- memory ownership review
- threading review
- Dart test
- native host test

## Pull request expectations

A pull request should state:

- problem
- root cause
- owning module
- affected invariants
- approach
- tests
- unsupported edge cases
- whether an ADR is required
- whether public API changed

## Style

Prefer simple, explicit code.

Avoid:

- speculative abstractions
- broad utility classes
- hidden global state
- dynamic maps for strongly typed internal protocols
- comments that overclaim compatibility
- platform branching in shared layout algorithms

## Public API

Public API is expensive.

If a type does not need to be public, keep it internal.

If an API is experimental, mark it clearly.

## Bugs

Regression tests are required for framework bugs when the bug can be reproduced deterministically.

## Breaking changes

Until Natively reaches a stable release, breaking changes are allowed when they materially improve architecture or semantics.

They must still be documented.


## Runtime feasibility gate

Until the Flutter Zero spike passes, contributions implementing production framework code should not be accepted.

## Licence status

Before external contributions are accepted, complete `docs/LICENSE_DECISION.md` and establish contribution licensing terms.
