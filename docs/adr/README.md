# Architecture Decision Records

Architecture Decision Records capture decisions that should not be rediscovered or silently reversed.

## Format

Each ADR contains:

- status
- context
- decision
- consequences
- alternatives considered
- reversal conditions

## Status

Use:

- proposed
- accepted
- superseded
- rejected

## Rule

A code change may not silently contradict an accepted ADR.

If a decision needs to change:

1. write a new ADR
2. reference the old ADR
3. explain why assumptions changed
4. approve the new decision
5. then change code


## Current accepted decisions

- ADR-0001: Structural Layout Lives in Dart, No Yoga
- ADR-0002: Use a Small Stable C ABI for Native Interop
- ADR-0003: One Canonical Mutation Pipeline
- ADR-0004: Clean-Room Development
- ADR-0005: Flutter Zero as the Initial Runtime and Tooling Substrate
- ADR-0006: Native-First Capability Model
- ADR-0007: Prefer Native Animation Execution
