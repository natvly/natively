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
- ADR-0025: Scoped Navigator retirement (accepted 2026-10-02)
- ADR-0026: [Coherent Native Replacement Publication](0026-coherent-native-replacement-publication.md) (accepted by project-owner approval 2026-10-03; Android recreated-A coherent-handoff slice proven, broader rollout open)
- ADR-0027: [Native Staging and Publication ABI for Coherent Replacement](0027-native-staging-and-publication-abi.md) (accepted by project-owner approval 2026-10-03; Android OPEN/STAGE/DRAWABLE/PUBLISH/PUBLISHED slice proven; iOS OPEN/STAGE/DRAWABLE passed, PUBLISH stopped; interaction-terminal rule narrowed by ADR-0028)
- ADR-0028: [Platform-Native Terminal Outcomes During Coherent Publication](0028-platform-native-terminal-outcomes-during-publication.md) (accepted by explicit project-owner approval 2026-10-04; narrows only ADR-0027's ordinary structural-publication interaction-terminal rule)
- ADR-0029: [NativeApp application API naming](0029-native-app-api-naming.md) (accepted by explicit project-owner approval 2026-10-05; amends ADR-0023 naming only)
- ADR-0030: [Router location and public driver contract](0030-router-location-and-driver-contract.md) (accepted by explicit project-owner approval 2026-10-05; `NativeRoute.presentation` amendment approved 2026-10-06; authorises Phase 14C only)
- ADR-0031: [Router policy and redirect continuation](0031-router-policy-and-redirect-continuation.md) (accepted by explicit project-owner architecture approval 2026-10-06; public nullable-string guard API, direct `NativeRouteState` parameter and reactive `refreshListenable` corrected/accepted 2026-10-06; automatic original-intent reevaluation and removal of public continuation plumbing approved 2026-10-07; Phase 14D COMPLETE by project-owner approval 2026-10-07)
- ADR-0032: [Native URI ingress and deep-link delivery](0032-native-uri-ingress-and-deep-link-delivery.md) (accepted by explicit project-owner approval 2026-10-07; Phase 14E COMPLETE by project-owner approval 2026-10-08, subject to ADR-0033's N02 deferral)
- ADR-0033: [Defer physical iOS Universal Link association proof](0033-deferred-physical-ios-universal-link-association.md) (accepted by explicit project-owner approval 2026-10-08; amends only ADR-0032's Phase 14E acceptance timing)
- ADR-0034: [Configuration-only navigation transactions](0034-configuration-only-navigation-transactions.md) (accepted by explicit project-owner ADR/ABI approval 2026-10-08)
- ADR-0037: [Lifecycle-preserving button-content projection and synchronous native fitting](0037-button-content-projection-and-native-fitting.md) (A–F and narrow UIKit fitting amendment accepted; first direct-plain-Text slice passes G1–G7. H1 styled-text v4 and H2 ordinary component wrappers accepted, H3 styling/interactions approved 2026-10-11; both expanded native flows pass after the approved coupled-removal correction, with later native appearance, quick-tap and text-scale checks recorded separately. H4 resource/v5, composed-content and remaining public semantics Proposed/unapproved; full TextButton production readiness is not claimed.)

## Proposed decisions awaiting review

None for Phase 14E.
