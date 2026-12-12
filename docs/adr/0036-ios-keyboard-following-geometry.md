# ADR-0036: iOS keyboard-following retained geometry

## Accepted replacement of the blocked candidate — 7 November 2026

The owner approved K's actual-observation contract in
[framework contract](../tasks/interactive_keyboard_geometry_2026-11-07/README.md).
This supersedes the endpoint/timing handoff proposed below, not native interaction
ownership. Observe UIKeyboardLayoutGuide in native layout and publish actual local
occlusion through ADR-0016's existing environment path and normal deferred runtime
frame service. Keep non-idle/reentrancy guards. Do not animate Dart frames from
notification targets, cache animation timing for replay, or introduce display-link
sampling. Existing native focused-scroll cleanup is independently retained.
Fresh integrated recordings must establish edge following through show, slow drag,
cancel/reversal and hide at newest end and older history. A growing strip or lag
is a concrete scheduler boundary to report and resolve before acceptance, not a
license for another synchronization mechanism. The historical blocked proposal
below remains provenance and is not the production design.

- **Status:** Proposed — production implementation **BLOCKED**. The bounded
  probe demonstrates sheet-show timing, but ordinary root/sheet dismissal nests
  inside an active native commit; the existing idle handoff cannot consume it.
- **Date:** 2026-10-10
- **Investigation update:** 2026-10-11; [trace and decision record](../tasks/phase_15_ios_keyboard_motion_investigation.md).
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

The authorized disposable probe uses the unchanged public Dart Scaffold demo
at spacing checkpoint `4c1bd71a77f4fc4eaf2feadda4fd818e56b0150f`. It adds tracing
and test-only sampling, without changing runtime ordering or frame application.
Passing characterization tests prove observation/input, **not motion acceptance**.
No keyboard-motion production implementation is authorized.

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
| [AppDelegate rotation handoff](../../examples/counter/ios/Runner/AppDelegate.swift) | Precedent for environment callback return followed by idle runtime handoff inside native timing. Its two root/route flushes are not a keyboard recipe. |

Reason a new abstraction is necessary: **no separate abstraction is justified**.
The probe shows that the existing sheet layout handoff already joins UIKit's
animation context on show. A notification-only private scope would expire before
that later measured callback and cannot solve dismissal during a native commit.
Do not implement or persist such a scope as if it resolved the complete contract.

Ownership analysis:

- Dart owns immutable configuration, inherited media, final structural rectangles
  and compatible Element/State identities.
- Natively owns environment adaptation, ordering, validated canonical mutations
  and endpoint model state.
- UIKit owns keyboard and sheet transitions, native presentation interpolation,
  focus, scroll offset/range, gestures and interruption.
- Platform requirement: retained content can follow an ordinary docked keyboard
  using its supplied transition timing. Existing endpoint owners are reusable,
  but source-level focus application can synchronously initiate UIKit dismissal
  while the engine is committing. An idle notification handoff is insufficient.

## Proposed ordering within one canonical transaction

This is the original conditional candidate, **not a sufficient implementation
plan or approval**. The dismissal sequence below prevents Step 3; resolving that
ordering within existing owners requires further owner review.

1. In the existing main-actor will-change observer, validate finite duration and
   end frame and preserve the raw curve. Convert the endpoint through existing
   local environment sampling. A missing/invalid duration or zero duration uses
   ordinary immediate endpoint application; do not invent a default transition.
2. For each participating root/route, require its measured bounds to be
   authoritative for the target transaction. Refresh root and live route snapshots
   through the existing channels. Let every synchronous Dart environment callback
   return. No mutation commit inside those callbacks.
3. Where the transaction is idle, install a private, synchronous timing scope
   and invoke the existing runtime frame handoff **once**. `flushPendingNow`
   consumes pending work only when idle.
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
is already hidden. `keyboardDidHide` remains the authoritative native
actual-hidden notification. Current code already has a native
`keyboardOcclusionEnded` flag and pending/active cleanup paths; extend those owners
rather than deriving native lifecycle from the new target MediaQuery.

Concretely, `ensureVisible` currently calls `clearKeyboardRangeWhenHidden` whenever
its request has zero keyboard occlusion. The focused characterization proves
that this sets `keyboardOcclusionEnded` and retires extra range without did-hide;
during an active cleanup, subsequent reveal movement cancels cleanup and uses
that premature flag to retire range. A resized body's reveal can also have zero
residual occlusion while the physical keyboard is visible. Thus request-local
geometry cannot establish native actual-hidden state.

Minimum proposed correction in the existing scroll owner: gate the zero-request
hidden cleanup on host-supplied actual-hidden state, preserve that state during
will-hide, and prevent reveal from cancelling an active native keyboard cleanup
merely because an endpoint/residual request is zero. Preserve positive-occlusion
interruption and user-owned drag/inertia paths. Reveal still uses its actual
local viewport; do not restore already consumed keyboard insets.

The will-change hide observer already starts cleanup. Its native completion, or
an offset already inside normal range, can legitimately finalize temporary range
before did-hide under the accepted contract. This proposal does **not** require
keeping all extra range until did-hide or changing that completion rule. Did-hide
supplies actual-hidden truth and invokes the existing cleanup/gesture-preserving
path. Any stronger range-retention policy is a separate owner decision.

The actual-hidden predicate must be supplied by the existing host notification
owner to existing and newly registered scroll views, including during a
transition and host reset. Currently a fresh scroll starts with the same false
flag irrespective of host state; no host initialization mapping exists. Proposed
minimum: existing will-positive marks not hidden; will-zero preserves actual
state; did-hide marks hidden. Initialize/reset from that host lifecycle, not
endpoint I=0. This internal state uses the existing event owner and needs no new
environment packet or ABI. The finite tests below and explicit owner approval
are required; spacing approval does not grant this lifecycle correction.

## Sheet timing blocker, reentrancy and failure

The probe resolves the prior sheet-show uncertainty. Times below are milliseconds
from each `keyboardWillChangeFrame` entry, using one monotonic clock:

| Transition | Authoritative geometry and existing transaction result |
|---|---|
| Root show | Root 402×874 / I=345 available inside UIKit's 383.3 ms context. Observer returns at +1.689; ordinary action frame applies at +24.752 outside it. No synchronous root handoff was added or proven. |
| Root hide | Will-change is nested inside the existing focus commit. It returns +0.213; that commit returns +2.466. Zero arrives only at did-hide +15.161; final frame applies +25.947 outside UIKit timing. |
| Sheet show | Will-change samples current H=469.667 / I≈347.252. At +5.202, measured layout is H=812 / I=345 inside UIKit's context; idle handoff consumes pending work and action frames apply +8.924/+9.154 within it. 23 of 29 sampled sheet frames in the first 500 ms differ from their final model frames. |
| Sheet hide | Measured H=469.667 arrives +4.904 inside UIKit timing, with previous cached I≈347.252. Handoff at +5.436 sees no pending session flush and `EngineState.committingNative`, returns false. Focus commit returns +7.931. Ordinary geometry +14.378 combines smaller bounds and old I; did-hide +22.310 then yields final frames +30.909/+30.977 outside timing. |

The measured sheet callbacks have no `transitionCoordinator`; they do have
nonzero [inherited animation duration](https://developer.apple.com/documentation/uikit/uiview/inheritedanimationduration).
A nil [controller coordinator](https://developer.apple.com/documentation/uikit/uiviewcontroller/transitioncoordinator)
does not rule out UIKit's current UIView animation block. Sheet show needs no
saved notification metadata to demonstrate native interpolation. Its later
127-byte reveal batch contains no action geometry; it is not a duplicate endpoint
commit. The probe does not prove eligibility isolation for arbitrary coalesced
mutations.

Concrete dismissal execution in the existing owners:

1. Public Done/unfocus changes `TextField` focus configuration through ordinary
   rebuild/layout/materialisation and enters the canonical native commit.
2. `NativelyIosHost.applyProperty(isFocused: false)` calls UIKit
   `resignFirstResponder()` inside Phase B. UIKit synchronously enters will-change;
   root and sheet notification processing run inside that still-active commit.
3. The host starts native scroll cleanup and retains the old cached keyboard
   frame until did-hide. UIKit lays out the smaller live sheet; its controller
   publishes actual metrics, then invokes the existing runtime-frame event.
4. `RuntimeSession.flushPendingNow` refuses the non-idle handoff. Reentrantly
   flushing here would violate the engine guard and single canonical transaction.
5. The original focus commit returns; deferred/scheduled ordinary work can then
   materialise. UIKit's measured animation callback has already returned. No
   current synchronous timing handoff remains demonstrated for that geometry.
6. Did-hide publishes actual zero through the existing root/route channels;
   subsequent ordinary geometry reaches the correct final endpoint.

**BLOCKED for complete ordinary root-plus-sheet show/hide.** Root show has a
concrete idle-handoff candidate; sheet show is empirically demonstrated. Neither
establishes ordinary hide. Recommend leaving motion deferred, with no implicit
root-only promise. A further bounded investigation must determine whether the
existing focus/native-commit interaction boundary can safely provide an idle,
authoritative target opportunity. Do not weaken the guard, change public Done
semantics, predict bounds, persist timing, introduce a post-commit queue, or alter
the lifecycle solely to support this animation. No safe complete mechanism was
demonstrated by this authorized investigation.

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
| Recursively flush from nested will-change/sheet layout or defer focus just for motion | Violates the active canonical commit or changes native focus ownership; no approved mapping. |
| Animate the whole batch or use a FAB entrance animator | Broad implicit animation; different public contract. |

## Finite acceptance before production admission

| Requirement | Evidence / stop condition |
|---|---|
| Environment callbacks unwind, idle handoff consumes once, previous scheduled callback does not duplicate commit | Existing runtime adapter/engine deterministic tests with fake scheduling; one canonical endpoint batch. Explicit nested focus-commit case must retain the non-idle guard and cannot pass by skipping ordinary hide. Non-idle/no-work/failure leaves no timing metadata; no recursion or extra phase. |
| Earlier hide target does not prematurely establish actual-hidden state or cancel native cleanup | Focused iOS scroll unit tests: zero residual/target while visible and during cleanup, positive interruption, new scroll in hidden/show/hide states, zero duration, actual did-hide, native cleanup completion and active native drag/inertia. Preserve legitimate completion retirement and ADR-0017 offset ownership. |
| Retained frames only; unrelated properties/recycled/removal behaviour | Existing iOS host mutation tests with recorded notification timing; no animation for unrelated properties or recycled rebinds; compatible identity unchanged. Failed validation starts neither frames nor animation. |
| Authoritative root/smaller-route timing and safe ordinary hide | Reuse this show trace. A subsequently approved source-mapped solution must independently demonstrate authoritative constraints/media and idle endpoint commit on root and sheet hide within UIKit timing. Stop if it requires recursion, stale metadata or another transaction owner. |
| Ordinary docked show/hide and one interruption | One real shared Dart demo on the accepted iOS simulator with full software keyboard; independent presentation-layer samples during notification interval and final root/smaller-sheet geometry, real focus/scroll, preserved identities and actual-hidden cleanup. No did-hide snap; zero-duration is immediate. |
| Architecture/API gate | One canonical mutation path, root NATE v3 **192 bytes**, route NATE v2 **176 bytes**, mutation ABI **v5**, unchanged navigation owners and no public member. Existing valid 15B–15D evidence retained. |

No Android motion, device/version cross-product, interactive drag/spring parity,
floating keyboard, app-defined FAB animation or new Stage 2 capability is admitted.

## Exact owner decisions

1. Keep complete motion deferred, or authorize a further bounded investigation
   of the existing focus/native-commit boundary to resolve ordinary hide. This
   evidence does not support accepting ADR-0036 or implementing its earlier plan.
2. Approve or reject the minimal host-to-scroll actual-hidden initialization and
   zero-request cleanup correction independently. Preserve current native cleanup
   completion; a policy retaining range until did-hide would need separate approval.
3. After a complete ordering solution exists, approve its exact architecture and
   ordinary docked scope before production. Interactive/spring parity remains
   deferred. No new public member or ABI field is currently justified.

Next sequence is investigation-only until explicitly approved: resolve the nested
focus boundary → revise this proposed ADR with a concrete complete sequence →
obtain architectural approval → required scroll/runtime/mutation tests → bounded
production mapping → one genuine root/sheet show/hide/interruption acceptance.
Reuse this evidence and all accepted spacing/15B–15D results. Phase 15E remains
paused; no production keyboard timing or lifecycle changes accompany this update.

## Approved bounded native-layout handoff — 7 November 2026

The owner approved the concrete additional decision in
[the integrated findings](../tasks/interactive_keyboard_geometry_2026-11-07/INTEGRATED_FINDINGS.md).
Guide layout bounds are model geometry during UIKit animation, not continuously
sampled presentation geometry. After publishing root and route environments and
returning from their callbacks, the existing guide-layout observer offers one
existing `__natively_runtime_frame__` handoff in the current UIKit transaction.
`RuntimeSession.flushPendingNow` remains idle-only. No new API, ABI, animator,
duration/curve storage, polling, retry, queue or state replay is admitted.
Compatible retained frame applications may inherit UIKit's current animation;
initial/recycled geometry retains its existing suppression. Non-idle fallback is
safe pending work, not accepted motion. Actual Chat show/interactive cancel/reopen,
commit-initiated hide and older-history checks are required before acceptance.

## Approved amendment: idle acknowledged focus boundary — 7 November 2026

The owner approved the synchronous one-shot implementation documented in
[FOCUS_PROBE_RESULT.md](../tasks/interactive_keyboard_geometry_2026-11-07/FOCUS_PROBE_RESULT.md)
after the actual application probe and adversarial checks. ADR-0022 now defines
the exact configuration/effect sequence and failure contract. This supersedes
only the historical prohibition on moving an ordinary editor focus effect out of
an unacknowledged commit. It does not admit the failed microtask candidate,
recursive commits, timing guesses, polling, retries or state replay.

Reuse `NativeMaterializationResult.afterCommit`, bootstrap's canonical batch
composition and the original focus consumer. Configuration is acknowledged and
the engine is idle, with deferred native observations delivered, before applying
a still-current focus intent once. UIKit can then synchronously publish guide
geometry; the existing handoff still runs only after environment callbacks return
and only while idle. Native keyboard interaction remains authoritative.

[Fresh implementation and evidence](../tasks/interactive_keyboard_geometry_2026-11-07/ACKNOWLEDGED_FOCUS.md)
record the executed acceptance separately. Probe success is not production acceptance. Fresh application opening at newest
and history positions, commit-requested dismissal, interactive dismissal and
cancellation/reversal, reopening, retained editor/draft/selection and reader
position are required. A normal deferred fallback is not evidence of motion.
