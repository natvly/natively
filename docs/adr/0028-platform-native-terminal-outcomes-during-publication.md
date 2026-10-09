# ADR-0028: Platform-Native Terminal Outcomes During Coherent Publication

- **Status:** accepted by explicit project-owner approval on 2026-10-04
- **Date:** 2026-10-04
- **Scope:** native interaction terminal semantics at the coherent publication handoff
- **Related:** [ADR-0023](0023-native-navigation-and-routing.md), [ADR-0024](0024-ios-no-chrome-interactive-page-pop.md), [ADR-0025](0025-scoped-navigator-retirement.md), [ADR-0026](0026-coherent-native-replacement-publication.md), [ADR-0027](0027-native-staging-and-publication-abi.md)
- **Implementation:** iOS Gate D remains stopped; this decision alone does not implement `PUBLISH` or `PUBLISHED`

## Context

ADR-0027 was accepted with a requirement to preserve an interaction accepted before `OPEN` under native ownership. Its interaction-priority section says to defer an ownership transition that would cancel or corrupt an active interaction until its terminal boundary, and that an active gesture's recognizer/controller must finish before its owner is disabled or released. Those restrictions remain at `OPEN` and for independently owned native lifecycles. Applied without qualification to **real structural removal at `PUBLISH`**, the deferral rule assumes an ordinary touch on the removed view must finish before the view can leave the hierarchy, even when removal itself would make UIKit cancel that touch.

The iOS `OPEN`, `STAGE`, and `DRAWABLE` gates passed. At the Gate D stop, a scene-backed UIKit control accepted a real `UIButton` drag, removed its old `UIView` branch from the hierarchy, and observed UIKit's `Touch cancelled` outcome on both targeted runs. The temporary control was removed afterward. This is a native terminal outcome of genuine structural removal, unlike Natively proactively cancelling a touch to make the retained old projection inert at `OPEN`. The [Phase 14B acceptance record](../tasks/phase_14b_scoped_retirement_acceptance.md) preserves the stop and its evidence.

UIKit exposes lifecycle information for particular controls and recognizers, but the completed review found no general public query for whether any arbitrary responder in a `UIView` subtree currently owns an active touch. Maintaining the prior absolute wait for every old subtree would therefore require Natively to track arbitrary touch lifecycles itself. That would duplicate platform interaction ownership to protect a terminal-outcome assumption the Gate D evidence disproved. This is a change to the accepted semantic guarantee, not a repair of the stopped implementation, so repository ADR governance requires this successor decision before implementation resumes.

Existing abstractions inspected:

- ADR-0027's scope-local publication lease, native boundary barrier, canonical mutation path, and one host registry;
- ADR-0023/0024 native navigation ownership and ADR-0025 scoped retirement/terminal release;
- the iOS Gate A–C acceptance evidence and the Gate D scene-backed UIKit control.

Reason a new abstraction is necessary:

- None is introduced. This ADR narrows one terminal-outcome rule for an existing publication operation.

Ownership analysis:

- **Dart owns:** current logical Elements, route state/results, and rejection of old application callbacks.
- **Natively owns:** publication identity, local admission barrier, exact-revision handoff, and stale-event validation.
- **Native platform owns:** accepted touch, gesture, transition, focus, editing, and IME interactions and their valid terminal outcomes.

Platform requirement being satisfied: genuine removal of an ordinary UIKit view may cause UIKit to cancel a touch owned by that view. Natively must accept that native terminal outcome while preserving separate terminal contracts for navigation, presentation, and editing owners.

## Decision

### `OPEN` and structural `PUBLISH` have different effects

`OPEN` is a retention and inertness operation. The removed Dart subtree has no application authority, but its old native projection remains visible at its published geometry. The local barrier rejects **new** application interaction without passing it through to unrelated content. Natively MUST NOT manufacture, proactively force, synthesize, or replay a terminal outcome for an interaction already accepted by the native platform. It MUST NOT remove the old projection or disable an active owner merely to make `OPEN` inert. Passing Gate A evidence remains valid. `STAGE` and `DRAWABLE` retain their ADR-0027 semantics: the candidate remains unpublished and noninteractive.

`PUBLISH` is genuine structural replacement. A successful, exact-revision handoff may remove the old native projection from the published hierarchy. If an ordinary interaction is owned by the view actually removed, the platform may produce its documented native terminal outcome, including cancellation. Such platform-originated cancellation is valid terminal evidence; it is not Natively-synthesized cancellation. Terminal does not mean a successful touch-up: the native owner determines whether the outcome is end, cancel, commit, dismissal, hidden state, or failure as appropriate to that owner.

Natively MUST NOT call cancellation to unblock publication, inject or replay terminal events, force a control, recognizer, or scroll owner to end, or infer ownership/terminal state from elapsed time, frame counts, transforms, or pixels. The successful handoff still requires ADR-0027's exact `DRAWABLE` revalidation, canonical staged-object adoption, coherent next eligible display traversal, and `PUBLISHED` evidence before the Dart published snapshot advances. The old projection remains logically retired throughout; an old touch, focus, navigation, or other callback cannot restore Dart State, route/result authority, focus authority, or application input eligibility. Whole-session reset supersedes ordinary publication and invalidates its identities without waiting indefinitely for an arbitrary touch.

### Terminal rule follows the actual native owner

For ordinary `UIButton`, `UIControl`, and `UIView` touch ownership, UIKit may naturally end **or cancel** an accepted interaction when its owning view is genuinely removed by successful structural `PUBLISH`. This permits the established ordinary-touch case without a generic subtree-active-touch tracker. It does not authorize cancellation at `OPEN` or stale application callbacks after removal.

A view-local `UIGestureRecognizer` may use that structural-removal rule only where the public platform contract or focused platform proof establishes its terminal behavior when its actual owner is removed. The `UIButton` proof does not establish all recognizers. Natively must not set recognizer state or disable an active recognizer just to publish. Active `UIScrollView` pan, tracking, dragging, and deceleration likewise require focused evidence for each claimed removal behavior; ordinary-touch evidence does not prove their terminal or visual continuity. If a required case cannot reach a safe native terminal outcome under public mechanisms, Gate D stops rather than introducing forced drag termination, polling, or a custom tracker.

First responder, text editing, selection, focus, and IME have separate native ownership and readiness. The old editor loses Dart editing authority at logical replacement, and the staged candidate cannot take focus. Failed or delayed native focus/IME release is **non-readiness**, not permission to destroy the owner or force resignation merely to unblock `PUBLISH`. Gate D must prove this separately; ordinary touch cancellation does not establish it.

Independently owned lifecycles are not equivalent to a child view's ordinary touch. UIKit page, modal, and sheet transitions; ADR-0024 interactive Back; Android FragmentManager and predictive Back; and Material sheet dragging, dismissal, `STATE_HIDDEN`, and predictive Back retain their native terminal-release contracts. The native owner reaches commit, cancel, dismissal, hidden, or other documented terminal state **before** dependent structural release. Where ADR-0025 leases a Navigator or presentation owner, its terminal proof wins. This ADR does not supersede ADR-0024 or ADR-0025.

### Relationship to ADR-0027 and other platforms

This ADR supersedes **only** ADR-0027's instruction to defer an ownership transition that would cancel an active interaction until a prior terminal boundary, together with its finish-before-release sentence, **as applied to an ordinary view-owned touch when successful real structural `PUBLISH` itself produces UIKit's native cancellation**. It does not change the rule at `OPEN` or for an independently owned lifecycle. ADR-0027 remains accepted and authoritative for the scope-local lease, `OPEN`/`STAGE`/`DRAWABLE`/`PUBLISH`/`PUBLISHED`, publication identity and generation, stage revisions, canonical mutations and one registry, staged `CREATE` adoption, published-snapshot advancement, duplicate/stale handling, nested ownership, abort/supersession, route-transaction separation, and its ABI-v5 wire contract. No second renderer, tree, public navigation API, or custom publication animation follows from this decision.

The `PUBLICATION` opcode and every action/event, field, identity, revision, generation, error code, and wire length in ADR-0027 are unchanged. Android's proven publication slice is unchanged; this ADR does not claim that every Android `View` removal emits `ACTION_CANCEL`. The iOS host remains ABI v4 until the later gate admits the complete matched v5 implementation. No public `waitForTouches`, publication policy, touch lease, or cancellation callback is introduced.

## Consequences

- Native interaction remains native-owned without a second Natively pointer or touch state machine. `OPEN` still protects the visible old projection, and real publication can follow UIKit's structural lifecycle for ordinary controls without mandatory global tracking of arbitrary native subtrees.
- Gate D must prove view-local recognizer and scroll cases individually where ordinary-touch evidence is insufficient, and must independently prove first-responder/IME readiness and ADR-0024/0025 transition release. Platforms may have different legitimate terminal mechanics; no blanket cross-platform cancellation claim follows.
- Structural native cancellation must be distinguished from framework-forced cancellation. The exact publication identity, stale-callback gate, native release ordering, and coherent first-frame acceptance remain required. Phase 14B remains in progress; this decision does not close Gate D or begin Phase 14C.

## Alternatives considered

- **Strict global wait with a generic interaction tracker — rejected.** UIKit has no general public arbitrary-subtree active-touch query. Intercepting `UIWindow.sendEvent` or `UIApplication.sendEvent`, swizzling, a global `UITouch` registry or gesture recognizer, a pointer router, a root event proxy, tracking every `UIResponder`, polling control/recognizer states, timer/frame/pixel quiescence, and snapshot camouflage would duplicate or infer native ownership, remain incomplete for arbitrary third-party views, and impose a permanent framework cost. These mechanisms are rejected for this publication guarantee, not declared universally forbidden for unrelated future work.
- **Allow structural cancellation to end every native lifecycle — rejected.** This would mistake an ordinary removed-view touch for a navigation, presentation, editing, or IME owner and weaken ADR-0024/0025 terminal release.
- **Classify by actual native owner — accepted.** The platform's terminal outcome is admissible for a genuinely removed ordinary view owner; independent lifecycles keep their own terminal gates. These are internal ownership distinctions, not public API types.

## Reversal conditions

Return for a new ADR if a target platform cannot publish coherently without Natively forcing an interaction outcome; a required native owner cannot be classified without a second interaction state machine; structural removal causes platform corruption rather than a valid terminal outcome; focus/IME proof requires incompatible ownership; a simpler authoritative public platform mechanism materially changes this model; or Gate D still cannot prove canonical coherent publication under this decision. Do not silently widen native ownership or fall back to blank content.
