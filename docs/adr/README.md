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
- ADR-0008: Canonical Application Package and Composition Root (`package:natively`)
- ADR-0009: Pinned Runtime Toolchain Provisioning and Cache Architecture

- ADR-0010: Pre-release source distribution and stable host handshake (accepted 2026-09-13)
- ADR-0011: Atomic runtime generation activation (accepted 2026-09-13)
- ADR-0012: Native Text Measurement and Foundational Styling Architecture (accepted 2026-09-14)
- ADR-0013: Flex Layout, Multi-Child LayoutNode, and ParentData Architecture (accepted 2026-09-14)
- ADR-0014: Stack Layout, Positioned Virtualization, and Overlapping Child Architecture (accepted 2026-09-16)
- ADR-0015: Box Decoration, Container Composition, and Visual Box Transformation Architecture (accepted 2026-09-16)
- ADR-0016: Environment Propagation, Viewport Insets, Granular MediaQuery, and Directionality Architecture (accepted 2026-09-18)
- ADR-0017: Native-Backed Scrolling with Dart-Owned Structural Layout (accepted 2026-09-19)
- ADR-0018: Lazy Viewport Virtualisation, Bounded Child Materialisation, and Cache Ranges (proposed; developer verification pending)
- ADR-0022: Reconcile against observed native editing state (accepted 2026-09-25)

- ADR-0023: Native navigation and routing (accepted 2026-09-26)
- ADR-0024: iOS no-chrome interactive page pop (accepted 2026-10-01)
