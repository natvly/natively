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
- ADR-0006: Native-First Capability Model (accepted native-alternative/no-op compatibility amendment, owner 2026-10-27; framework-wide policy in COMPATIBILITY)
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
- ADR-0037: [Lifecycle-preserving button-content projection and synchronous native fitting](0037-button-content-projection-and-native-fitting.md) (A–F and narrow UIKit fitting amendment accepted; first direct-plain-Text slice passes G1–G7. H1 styled-text v4 and H2 ordinary component wrappers accepted, H3 styling/interactions approved 2026-10-11; both expanded native flows pass after the approved coupled-removal correction, with later native appearance, quick-tap and text-scale checks recorded separately. H4 resource/v5, composed-content and remaining public semantics Proposed/unapproved; full TextButton production readiness is not claimed. Native-default Android button typography amendment accepted by owner 2026-10-27: independent capability 1, v13 and marked properties implemented; bounded native/Dart/JNI acceptance recorded, broader migration remains open.)
- ADR-0038: [Explicit adaptive icons (Material on Android, SF Symbols on iOS)](0038-adaptive-native-icons.md) (Accepted; experimental implementation. Explicit pairing and native SF Symbol measurement; iOS icons are SF Symbols only. Shared two-mode AppBar.leading/actions button hosting, UIKit-owned overflow with semantic menu representations, shared iOS button configuration and Android native IF_ROOM are owner-approved. Focused corrections preserve prominent isolation, adaptive hosted press foreground and crowded Android input. Owner visual acceptance, already-open menu refresh/removal and comprehensive narrow/large-text containment remain open; see the ADR and focused evidence for runtime limits. Phase 15 remains open.)

- ADR-0039: [Reproducible wireless-debugger toolchain correction](0039-wireless-debugger-runtime-correction.md) (Accepted by owner 2026-10-23; specific CoreDevice tunnel binding and matching discovery, with authentication and origin checks unchanged.)

- ADR-0045: [Reusable native subtree hosting for AppBar composition](0045-native-subtree-hosting-for-appbar-composition.md) (Accepted by scoped owner approval 2026-11-03: independent hosting protocol, passive leading/compact title and passive content in native buttons, with explicit foreground-feedback limitation. Experimental implementation; runtime and acceptance limits remain recorded separately. Phase 15 remains open.)
- ADR-0053: [Scaffold navigation shell and retained tab ownership](0053-scaffold-navigation-shell.md) (scoped implementation authorized, experimental under the support matrix).
- ADR-0054: [Semantic native color schemes](0054-semantic-native-color-schemes.md) (scoped implementation approved. See the [Android system-colors amendment](0054-android-system-color-schemes.md)).
- ADR-0055: [Grouped navigation and compact routing](0055-grouped-navigation-and-compact-routing.md) (one paired route-first group approved for scoped implementation).
- ADR-0056: [Hosting a standalone primary scroll in the selected UIKit pane](0056-standalone-hosted-primary-scroll.md) (bounded implementation approved in coordinating review).
- ADR-0057: [Coherent standalone accessory geometry during detached Search](0057-coherent-standalone-accessory-geometry.md) (bounded implementation approved in coordinating review; runtime acceptance pending).
- ADR-0058: [Retained accessory above the legacy iOS tab bar](0058-legacy-ios-bottom-accessory.md) (bounded implementation approved in coordinating review; runtime acceptance pending).
- ADR-0059: [Native NavigationBar appearance and customization](0059-native-navigation-bar-appearance-and-customization.md) (scoped Android and UIKit decisions, with remaining feasibility separate).

- ADR-0060: [Application NavigationBar theme](0060-navigation-bar-application-theme.md) (approved 2026-11-26)
- ADR-0065: [Native Liquid Glass surfaces](0065-native-glass-surfaces.md) (approved for experimental implementation)


## Proposed decisions awaiting review

- ADR-0040: [iOS sheet navigation containment and recovery](0040-sheet-navigation-containment-and-recovery.md) (Accepted, owner 2026-10-23: per-sheet UIKit containment mapping; recovery liveness gate closed under option 2 for the tested iOS 27.0 scope, with recovery liveness on iOS 16–26 recorded as an unverified, accepted exception.)

None for Phase 14E.

- ADR-0041: [AppBar leading and native up navigation](0041-appbar-leading-and-native-up-navigation.md) (Accepted, owner 2026-10-23: one hosted leading IconButton, UIKit back replacement, Android native up through Dart; future pop veto must also govern implied up. Implementation follows the hidesBackButton probe.)

- ADR-0042: [Native AppBar large titles — staged Android mapping](0042-native-appbar-large-titles.md) (Accepted for stage 1, owner 2026-10-23: UIKit large titles and static expanded Android medium/large bars within Dart layout, verified on iOS 26.4/27.0 and Pixel_9_Pro_Fold. Android collapsing ownership and nested scrolling were initially deferred to stage 2; stage-2 decisions 1–6 were subsequently accepted by the owner 2026-10-24, decisions 1–2 amended by accepted amendment C and implemented. Owner-approved MDC 1.14.0 Expressive migration in progress; cache-first intrinsic capability 2 / NATM-NATR v12 implements native standard/static-expanded/pinned-row sizing; legacy capability 1 retains static medium/large. Owner direction and acceptance recorded 2026-10-27; separate static/generated and five collapsing AppBar acceptance checks pass on the API 37 Fold after independent native diagnosis of the fling expectation. Full migration acceptance remains open.)

- ADR-0043: [Synchronous lazy-layout preparation](0043-synchronous-lazy-layout-preparation.md) (Accepted for status-bar scroll-to-top only, owner 2026-10-24. Optional v1 request/result boundary implemented; general synchronous touch preparation and release performance gates remain deferred.)


- ADR-0042 follow-up: shared subtitle/native title-placement and intrinsic extension
  amendment **Accepted**, owner 2026-10-27. Android native subtitle and nullable
  compact/expanded alignment; iOS 26+ managed subtitles and explicit iOS 16–25
  content/style no-op, with availability exposed separately from protocol support.
  Capability 3/v15 uses fixed v14 nested buttons; mounted content capability 1.
  First slice implemented with scoped native/rendered checks; owner accepts the
  exact documented iOS 26.4 transition-legibility limitation while preserving
  native defaults, without a hard-edge workaround (2026-10-27). Older-runtime,
  accessibility and generated integration coverage remain open.
- ADR-0044: [Adaptive native AppBar search](0044-adaptive-native-appbar-search.md)
  (**Proposed**, 2026-10-27; focused native probes support required retained results,
  native containment and terminal activity semantics. Public API, results-local
  environment and independent capability/wire approval remain required).
- ADR-0050: [iOS Text paints with UILabel](0050-ios-text-paints-with-uilabel.md)
  (**Accepted**, 2026-11-09; owner-approved after on-device frame measurements).
- ADR-0052: [Lazy rows without State are reused](0052-lazy-row-reuse-for-stateless-rows.md)
  (**Accepted**, 2026-11-17; owner-approved with the iOS scroll-parity measurements).
  The same day, ADR-0018 gained an accepted learned-estimate amendment and
  ADR-0043 an accepted tracked-relocation amendment.

- [ADR-0063 · AppBar component theme](0063-appbar-component-theme.md)
- [ADR-0070 · Stock native Switch](0070-stock-native-switch.md)
- [ADR-0071 · Continuous native Slider](0071-continuous-native-slider.md)
- [ADR-0072 · Adaptive native LinearProgressIndicator](0072-adaptive-linear-progress.md)
- [ADR-0073 · Stock single-selection SegmentedButton](0073-stock-single-selection-segmented-button.md)
- [ADR-0074 · Native pull-to-refresh on an ordinary scroll](0074-native-scroll-refresh.md)
- [ADR-0075 · Native time picker](0075-native-time-picker.md)
- [ADR-0076 · Native civil-date picker](0076-native-date-picker.md)
- [ADR-0077 · Native retained-content dialogs](0077-native-retained-dialog.md)
- [ADR-0078 · Color values and native resolution](0078-color-values-and-native-resolution.md)
- [ADR-0079 · Hosted framework and remote SDK distribution (transition)](0079-hosted-framework-distribution.md)
