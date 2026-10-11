# ADR-0036: iOS keyboard-following retained geometry

- **Status:** Proposed — production implementation **BLOCKED** pending owner
  approval and the route-timing/scroll-lifecycle conditions below.
- **Date:** 2026-10-10
- **Scope:** Ordinary docked iOS keyboard show/hide; retained structural frames.
  No public animation API, Android motion admission or Phase 15E implementation.
- **Preserves:** [ADR-0001](0001-layout-in-dart-no-yoga.md),
  [ADR-0003](0003-single-mutation-pipeline.md),
  [ADR-0007](0007-native-animation-execution.md),
  [ADR-0016](0016-environment-viewport-insets-and-directionality.md),
  [ADR-0017](0017-native-backed-scrolling.md),
  [ADR-0023](0023-native-navigation-and-routing.md) and
  [ADR-0035](0035-layout-local-descendant-configuration.md).

## Context and verified boundary

The [focused spacing/motion review](../tasks/phase_15_scaffold_bottom_spacing_keyboard_motion_review.md)
traces the existing keyboard endpoint path. The host publishes positive target
occlusion at will-change, but applies retained frame mutations without keyboard
animation timing. On dismissal it restores the previous cached keyboard frame,
withholding Dart's zero inset until did-hide. UIKit animates native scroll-range
cleanup meanwhile. Endpoint correctness and identity evidence do not prove smooth
motion. Removing implicit bottom SafeArea corrects spacing independently.

Apple's [will-change notification](https://developer.apple.com/documentation/uikit/uiresponder/keyboardwillchangeframenotification)
is delivered on the main actor before the frame change. Its
[end frame](https://developer.apple.com/documentation/uikit/uiresponder/keyboardframeenduserinfokey)
is in screen coordinates; conversion and intersection with each actual view are
required. [Duration](https://developer.apple.com/documentation/uikit/uiresponder/keyboardanimationdurationuserinfokey)
and [raw curve](https://developer.apple.com/documentation/uikit/uiresponder/keyboardanimationcurveuserinfokey)
can time UIKit animation; Apple's conversion is `rawCurve << 16` into
`UIView.AnimationOptions`. [beginFromCurrentState](https://developer.apple.com/documentation/uikit/uiview/animationoptions/beginfromcurrentstate)
permits retargeting an in-flight animation. This establishes an ordinary native
transition mapping, not exact spring or interactive-keyboard parity.

Pinned Flutter **3.47.2 / Dart 3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, uses
[iOS inset interpolation](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/engine/src/flutter/shell/platform/darwin/ios/framework/Source/FlutterKeyboardInsetManager.mm)
and subsequent Scaffold layout. Copying intermediate viewport delivery would
contradict this bounded proposal. Flutter's FAB entrance/location animator is a
separate contract. No new Scaffold constructor member is proposed; the complete
pinned inventory remains in [API fidelity](../API_FIDELITY.md).

## Existing owners and concrete extension points

Existing abstractions inspected:

| Source / owner | Extension point; boundary retained |
|---|---|
| [NativelyIosHost](../../native/ios/Sources/NativelyIos/NativelyIosHost.swift) | `installEnvironmentObservers`: capture will-change endpoint/duration/raw curve; `sampleEnvironment(in:)`: measured local intersection; `updateEnvironment`: existing root packet/event; `applyMutations`: validated Phase A, single Phase B retained frame application. |
| iOS `NativelyScrollView` in that host | `ensureVisible`, `beginKeyboardRangeCleanup`, `clearKeyboardRangeWhenHidden`, `keyboardOcclusionEnded`, native drag/tracking/deceleration and cleanup interruption. These remain the range/offset owner. |
| [NativelyPageNavigation](../../native/ios/Sources/NativelyIos/NativelyPageNavigation.swift) | `refreshEnvironment`, `publishMetrics`, `viewDidLayoutSubviews`: actual route bounds and existing sheet layout handoff. Never derive sheet bounds from the root or notification endpoint. |
| [bootstrap](../../packages/natively/lib/src/bootstrap.dart) | `updateEnvironment` stages constraints and inherited media; `__natively_runtime_frame__` consumes already pending work after environment callbacks return. |
| [RuntimeSession](../../packages/natively_runtime/lib/src/runtime_adapter.dart) | `flushPendingNow`: idle-only, clears pending flag and invalidates older scheduled callback; `_flushEngine` retains `afterFlush`. |
| [NativelyEngine](../../packages/natively_engine/lib/src/engine.dart) | `flush`: Rebuild → Layout (ADR-0035 scoped completion) → Materialise → canonical Commit. Validation/failure semantics remain authoritative. |
| [Scaffold](../../packages/natively_widgets/lib/src/scaffold.dart) | Compute one body/bar/action endpoint using current local constraints and effective media. No Dart interpolation or keyboard scheduler. |
| [AppDelegate rotation handoff](../../example/counter/ios/Runner/AppDelegate.swift) | Precedent for environment callback return followed by idle runtime handoff inside native timing. Its two root/route flushes are not a keyboard recipe. |

Reason a new abstraction is necessary: **no separate abstraction is justified**.
A private synchronous host timing scope would extend the existing observer and
validated mutation application. It must expire before notification processing
returns; it is not a queued transition, transport field or application API.

Ownership analysis:

- Dart owns immutable configuration, inherited media, final structural rectangles
  and compatible Element/State identities.
- Natively owns environment adaptation, ordering, validated canonical mutations
  and endpoint model state.
- UIKit owns keyboard and sheet transitions, native presentation interpolation,
  focus, scroll offset/range, gestures and interruption.
- Platform requirement: retained content can follow an ordinary docked keyboard
  using its supplied transition timing. Existing endpoint ownership is sufficient;
  the missing mapping is native timing and a safe earlier hide endpoint.

## Proposed ordering within one canonical transaction

This is a conditional design, not implementation approval.

1. In the existing main-actor will-change observer, validate finite duration and
   end frame and preserve the raw curve. Convert the endpoint through existing
   local environment sampling. A missing/invalid duration or zero duration uses
   ordinary immediate endpoint application; do not invent a default transition.
2. For each participating root/route, require its measured bounds to be
   authoritative for the target transaction. Refresh root and live route snapshots
   through the existing channels. Let every synchronous Dart environment callback
   return. No mutation commit inside those callbacks.
3. Install the private, synchronous timing scope and invoke the existing runtime
   frame handoff **once**. `flushPendingNow` consumes pending work only when idle.
   Existing layout computes the endpoint, including measured-slot dependencies,
   then materialises one canonical batch. No extra global build/layout phase.
4. Inside `applyMutations`, complete existing Phase A validation first. In the
   existing Phase B, compatible, non-recycled retained `setFrame` assignments can
   join one `UIView.animate` closure using notification duration/raw curve and
   `beginFromCurrentState`. Assign final frames once. Keep unrelated properties,
   creation/removal/rebind and native scroll-offset operations outside this frame
   animation. Do not replay or diff intermediate presentation frames into Dart.
   Decoration geometry follows its retained frame as it already does.
5. The batch retains its normal success/ack boundary. Animation completion means
   native presentation has progressed; it is not a second framework commit or
   navigation acknowledgement. Clear the timing scope on every exit. The old
   runtime callback cannot duplicate consumed work because schedule generation
   advances in the existing adapter.

The engine's canonical batch may include coalesced application work. Admission
must establish that only eligible retained frame mutations receive native timing;
no blanket implicit animation of unrelated colour/text/control updates. A generic
host `UIView.animate` around all mutations is insufficient evidence of that rule.
No batch splitting, extra transport or alternate materialisation path is proposed.

## Dismissal and native scroll lifecycle

The proposed earlier target zero inset must not imply that the physical keyboard
is already hidden. `keyboardDidHide` remains the authoritative native hidden
boundary for keyboard-only scroll range. Current code already has a native
`keyboardOcclusionEnded` flag and pending/active cleanup paths; extend those owners
rather than deriving native lifecycle from the new target MediaQuery.

Concretely, `ensureVisible` currently calls `clearKeyboardRangeWhenHidden` whenever
its request has zero keyboard occlusion. That implication must be removed for an
in-flight dismissal. A zero target request may compute reveal against endpoint
geometry, but cannot independently set `keyboardOcclusionEnded` or retire range.
The will-change hide observer starts the existing cleanup; did-hide marks actual
hidden and retires keyboard-only space using its existing drag/inertia-preserving
path. A positive interrupted transition cancels stale cleanup through existing
scroll ownership before new target delivery. No gesture-owned offset replay.

The actual-hidden predicate must be supplied by the existing host notification
owner, including newly created scroll views during an active keyboard transition
and host reset. It must not be inferred from endpoint I=0. Exactly how existing
`keyboardOcclusionEnded` initialization and zero-request reveal interact with the
active cleanup must pass the finite tests below before motion is admitted. This
is an explicit native-lifecycle semantic amendment requiring owner approval;
spacing approval does not grant it.

## Sheet timing blocker, reentrancy and failure

The accepted smaller-sheet evidence records H≈469.667 hidden and H=812 with the
keyboard. `refreshEnvironment` samples **current** bounds; it does not predict
final presentation size. `viewDidLayoutSubviews` publishes changed actual metrics
and uses the existing frame handoff, but source inspection and settled endpoint
samples do not establish that this callback arrives early enough to join the
keyboard transition. A will-change screen endpoint alone cannot establish it.

**BLOCKED for a complete root-plus-sheet implementation:** establish notification,
authoritative route-measurement, canonical-commit and presentation-layer timing
with one narrow nonproduction trace before production code. If route bounds are
not authoritative within an existing UIKit timing opportunity, retain ordinary
measured route behaviour and stop for owner review. Do not open a second flush,
predict a sheet target, install a timer/display-link scheduler or delay navigation.
Any root-only admission would require an explicit scoped owner decision and
must not claim the existing smaller-sheet requirement passed.

- Reentrancy: never recursively flush. If the runtime is non-idle or no work is
  consumed, expire timing immediately; retain ordinary pending work. It may later
  apply as an immediate endpoint, without stale keyboard metadata.
- Termination: one synchronous handoff; no relayout/retry loop and no timing scope
  held across an asynchronous callback. Interruptions replace targets through
  ordinary subsequent notifications and UIKit's current presentation state.
- Cancellation: do not treat an animation completion boolean as keyboard hidden.
  Only current native lifecycle/notifications can terminate range ownership.
- Failure: framework/layout or Phase A validation failure cannot publish a stale
  geometry batch or start an animation. Existing commit retry semantics remain;
  timing expires even on failure. No new transactional rollback claim is made for
  failures already outside the existing atomic validation guarantee.
- Identity: normal compatible Element/State/native IDs remain; recycled rebinds
  keep suppression. Removal/restart cancels scope and leaves lifecycle cleanup to
  existing owners. No deferred references to retired views or ephemeral buffers.

## Alternatives rejected

| Alternative | Reason |
|---|---|
| Wrap the existing did-hide update in animation | Endpoint arrives after keyboard dismissal; cannot follow it. |
| Publish zero at will-hide with unchanged reveal cleanup | Zero request prematurely means actual hidden and can disturb native range/gesture authority. |
| Dart/vsync keyboard interpolation or Flutter's viewport approach | Additional frame layout/delivery excluded by scope; native interpolation is available. |
| UIKit keyboard-layout-guide constraints for Scaffold/FAB | Gives native constraints Dart structural-layout ownership; guide may be observational evidence only. |
| Copy rotation's two-flush sequence or add a layout phase | Does not prove sheet timing and adds ordering solely to conceal unmeasured bounds. |
| Persist timing for the next successful unrelated commit | Stale animation context and unclear interruption/lifecycle ownership. |
| Animate the whole batch or use a FAB entrance animator | Broad implicit animation; different public contract. |

## Finite acceptance before production admission

| Requirement | Evidence / stop condition |
|---|---|
| Environment callbacks unwind, idle handoff consumes once, previous scheduled callback does not duplicate commit | Existing runtime adapter/engine deterministic tests with fake scheduling; one canonical endpoint batch. Non-idle/no-work/failure clears timing; no recursion or extra phase. |
| Earlier hide target does not prematurely retire native range | Focused iOS scroll unit tests: zero target during hide, positive interruption, new scroll during transition, zero-duration hide, actual did-hide and active native drag/inertia. Keep ADR-0017 offset ownership. |
| Retained frames only; unrelated properties/recycled/removal behaviour | Existing iOS host mutation tests with recorded notification timing; no animation for unrelated properties or recycled rebinds; compatible identity unchanged. Failed validation starts neither frames nor animation. |
| Authoritative smaller-route timing | One nonproduction public-demo trace of will/did notifications, actual route measurement, commit and presentation samples. Stop if final route geometry cannot join through existing owners. Endpoint samples alone cannot pass. |
| Ordinary docked show/hide and one interruption | One real shared Dart demo on the accepted iOS simulator with full software keyboard; independent presentation-layer samples during notification interval and final root/smaller-sheet geometry, real focus/scroll, preserved identities and actual-hidden cleanup. No did-hide snap; zero-duration is immediate. |
| Architecture/API gate | One canonical mutation path, root NATE v3 **192 bytes**, route NATE v2 **176 bytes**, mutation ABI **v5**, unchanged navigation owners and no public member. Existing valid 15B–15D evidence retained. |

No Android motion, device/version cross-product, interactive drag/spring parity,
floating keyboard, app-defined FAB animation or new Stage 2 capability is admitted.

## Exact owner decisions

1. Accept or reject this narrow native timing/earlier-hide lifecycle direction
   after the actual-hidden initialization/cleanup tests and route timing evidence
   resolve the blockers. It is **Proposed**, not automatically accepted.
2. Approve a root-only limitation explicitly if sheet timing cannot fit existing
   owners; otherwise keep motion deferred. No implicit root-only fallback claim.
3. Confirm bounded ordinary docked transition admission, with interactive/spring
   parity deferred. Public APIs and ABI require no new member or field.

Ordered implementation, only after approval: obtain the timing evidence; resolve
native hidden/cleanup tests; implement scoped host frame timing and one existing
runtime handoff; run focused deterministic/mutation checks; run the one genuine
root/sheet motion flow; update experimental claims only after pass. A necessary
new owner/lifecycle or ABI change stops for a separate architectural review.
