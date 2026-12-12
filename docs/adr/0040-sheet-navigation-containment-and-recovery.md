# ADR-0040: iOS sheet navigation containment and recovery

- **Status: Accepted (owner, 2026-10-23), with a recorded iOS 16–26 exception.**
  - **Per-sheet containment mapping: Accepted.** One `UINavigationController`
    per sheet presentation ID, as described under *Proposed mapping*.
  - **Recovery liveness gate: closed under option 2.** The owner accepted the
    tested iOS 27.0 scope and the documented reachability limits. No recovery
    change is made.
  - **Exception:** recovery liveness on iOS 16–26 is unverified and accepted as
    a known limitation (see *Owner decision*).
- **Date:** 2026-10-23
- **Scope:** the existing working-tree sheet-chrome implementation, not a new
  navigation subsystem or Phase 15 completion.
- **Amends:** ADR-0023's native presentation mapping and ADR-0037's
  sheet-owned chrome section, for the containment mapping only. ADR-0024 remains page-pop-specific.

## Approval boundary

The owner approved the sheet AppBar feature and ADR-0037 records that approval.
That does not substitute for the required Phase 14 coordination audit. This
proposal records the additional containment and recovery implications explicitly.
Its description of code already in the working tree is not retrospective
architecture approval. This review makes no production behavior changes.

## Existing abstractions inspected

- `NativelyPageNavigation`: presentation-ID lookup, main navigation controller,
  `sheetControllers`, preparation, terminal events and acknowledgement/release.
- `NativelyRouteViewController`: route metrics, readiness, content attachment,
  navigation item and appearance/disappearance observations.
- `NativelyNavigationTransaction`: before/desired projections, phase, settlement.
- Existing presentation-controller dismissal delegate, page navigation delegate
  and `NoChromeDelegate`; registry ownership and scoped teardown.

Reason a new abstraction is necessary: no new framework abstraction is proposed.
The existing presentation adapter would own a UIKit container per sheet.

## Requirement and ownership

An AppBar in a sheet must belong to that sheet, retain identity when hidden or
shown, and obtain native navigation-bar geometry and safe-area contributions.
A presenting page's bar cannot provide these semantics for a separately
presented sheet. UIKit supports presenting a navigation controller containing a
content controller; it does not require every sheet to contain one. The wrapper
is Natively's mapping choice for controller-managed AppBar support.

- **Dart owns:** logical route configuration, Elements/State, body layout,
  current-generation content readiness and route results.
- **Natively owns:** correlating the outer presented controller and inner route
  with one existing presentation ID; validating publication; reporting observed
  terminal state and releasing resources after acknowledgement.
- **UIKit owns:** containment, presentation and dismissal transitions, detents,
  interactive sheet movement, navigation-bar rendering and aggregate safe areas.

Platform requirement being satisfied: the native bar belongs to the presented
controller hierarchy, and UIKit determines that hierarchy's sheet geometry.
Existing ownership is insufficient only at the bare-route-to-presented-controller
mapping: a bare sheet route has no navigation controller to display its item.
No additional Dart Navigator, logical stack, ABI record or gesture owner is needed.

## Proposed mapping

Keep one `UINavigationController(rootViewController: route)` per sheet
presentation ID, including while its bar is hidden. Its stack contains exactly
that route; it is not an additional push/pop API. Chrome updates retain both
controllers. The route retains its navigation item and content/metrics identity.

Use the outer controller for presentation, dismissal, presentation delegate
identity and restoration. Configure medium/large detents on that controller.
Release requires outer detachment and content off-window, followed by existing
acknowledgement. Do not equate a child's disappearance with completed dismissal.
Retirement/reset continues through the existing owner; no new retention protocol.

On failed preparation, ADR-0023 Option C still requires observed restoration,
not merely a successful call to a UIKit method. Restore the original outer sheet
object and inner route. Failed content must not acquire logical success. If
recovery demonstrably fails, use the existing navigation fault event.

### Alternatives

| Alternative | Assessment |
| --- | --- |
| Borrow the presenting page's bar | Reject: wrong presentation owner, geometry and dismissal lifetime. |
| Add a standalone bar/subtract its height manually | Reject: replaces the approved controller-managed chrome/safe-area mapping. |
| Create a wrapper only when AppBar appears | Reject: changes presented identity during an ordinary configuration update. |
| Add another Dart Navigator or push stack inside every sheet | Reject: unnecessary public state and reconciliation machinery. |
| Keep sheet AppBars unsupported | Coherent fallback if this proposal is declined; reverting existing work needs owner direction. |
| Stable single-route UIKit wrapper | Recommended, subject to owner approval and the recovery evidence limits below. |

## Phase 14 audit: `restoringPreparation`

The existing synchronous use suppresses reentrant observations during
`setViewControllers`. The sheet change extends its lifetime across asynchronous
dismissal and re-presentation. These are distinct cases, not one proven guarantee.

1. **Observable requirement:** do not emit a restoration terminal event for an
   intermediate projection, or fault merely because a child disappeared before
   the outer presentation completed. A genuine failed recovery must not hang.
2. **UIKit requirement:** presentation/disappearance callbacks are lifecycle
   observations with different boundaries; a child callback need not represent
   final outer-controller detachment. UIKit does not prescribe this boolean.
3. **Public contract:** ADR-0023 Option C requires observed restoration or fault;
   content-ready/current-generation and acknowledgement rules remain in force.
4. **Framework-created requirement:** the flag exists because the same observer
   is reentered while Natively reconstructs a multi-controller projection. The
   boolean itself is not a public semantic or native-platform requirement.
5. **Native lifecycle:** the currently presented wrapper dismisses; its child
   disappears; UIKit completes dismissal; the original pages are restored; the
   original wrapper is presented; its presentation completes. Actual controller
   ownership and detachment are the evidence for settlement.
6. **Precedent:** ADR-0023 distinguishes logical commit from native appearance.
   The closer implementation precedent is this owner's
   `presentationControllerWillDismiss`: it registers a coordinator completion
   and uses `context.isCancelled` to settle an admitted interactive dismissal.
   Apple's [coordinator completion](https://developer.apple.com/documentation/uikit/uiviewcontrollertransitioncoordinator/animate(alongsidetransition:completion:))
   and [cancellation](https://developer.apple.com/documentation/uikit/uiviewcontrollertransitioncoordinatorcontext/iscancelled)
   contracts support that signal. Reuse its observation principle, not its
   `settleOverlay` path: restoration is preparation rollback, not a phase-1
   interactive dismissal. The assessment below explains why this precedent
   does not prove refusal detection or callback delivery for restoration.
   Another framework's callback handling would not close those gaps.
7. **Ownership by stage:** Dart proposes; Natively admits/records the transaction;
   UIKit owns each transition; Natively observes and reports; Dart acknowledges
   and permits release. The flag must not transfer animation ownership to Dart.
8. **Simplification:** preserve the synchronous reentrancy guard. Audit the async
   extension separately against transition completion and actual ownership;
   do not add queues, polling timers or another restoration state machine.
9. **Discriminating evidence:** the scene-hosted failed replacement-sheet test
   withholds content readiness during appearance, exercising dismissal of the
   failed wrapper and re-presentation of the retained original. A stuck case
   needs a reproducible admitted transition that produces neither completion nor
   fault. Arbitrarily presenting from a detached unrelated controller does not
   establish reachability in this owner. The interruption probe plan below
   names the cases and required observations; it is not executed evidence.
10. **Tests versus requirements:** retained route/item identity, detents,
    observed restoration, exactly one terminal and acknowledgement-delayed release
    protect requirements. Tests that merely demand a particular flag lifetime
    would encode implementation and are not proposed.

**Classification: keep, conditional on the asynchronous liveness gate below.**
Suppressing intermediate restoration observations satisfies a real requirement;
the synchronous guard and successful async restoration path serve that purpose.
This classification does not approve indefinite waiting or establish that the
async implementation meets the fault contract. No evidence currently justifies
replacing it with more coordination machinery. The containment mapping was
accepted independently; the recovery gate was later closed under option 2
(see *Owner decision*).

## Completion risk and evidence limits

Apple documents `present` completion after presentation finishes and
`viewDidAppear`, and `dismiss` completion after `viewDidDisappear`. This is not a
documented guarantee that a refused presentation invokes its completion:
[present](https://developer.apple.com/documentation/uikit/uiviewcontroller/present(_:animated:completion:)),
[dismiss](https://developer.apple.com/documentation/uikit/uiviewcontroller/dismiss(animated:completion:)).

Source admission rejects concurrent Dart transactions and a published main
controller's active transition. Replacement of a committed overlay waits for
its dismissal completion before staging. Recovery rejects an unexpected
presenter/overlay relationship. These checks reduce competing-transition cases,
but do not prove that UIKit cannot refuse a call or that all ancestor lifecycle
interruptions are excluded. The async flag currently suppresses observation
until completion; there is no independent missing-completion fault path.

### What the existing coordinator signal can establish

**No coordinator does not establish refusal.** Apple's
[`transitionCoordinator`](https://developer.apple.com/documentation/uikit/uiviewcontroller/transitioncoordinator)
returns an active coordinator, or nil when no transition is in progress, and
may return an ancestor's coordinator. This is not an acceptance result for a
particular `present`/`dismiss` call. Both restoration calls use `animated: false`;
an immediate post-call check must allow a completed operation, not equate the
absence of an active transition with failure. The documentation does not promise
that either call exposes a coordinator at that exact point. Thus `nil -> fault()`
is **not proposed**. Even nil plus a temporarily mismatched projection does not
by itself prove a refused call; the existing observer already permits deferred
UIKit projection updates.

**A matching coordinator can report cancellation, with narrower coverage.**
Apple defines `isCancelled` for an interactive transition. If the restoration
operation has an identifiable coordinator and its completion reports cancellation,
that is native outcome evidence. It is not a documented detector for every
background, scene, window or rotation interruption of these nonanimated calls.
A coordinator completion that never arrives supplies no signal either.

The [coordinator context](https://developer.apple.com/documentation/uikit/uiviewcontrollertransitioncoordinatorcontext)
also covers orientation changes. Its
[`viewController(forKey:)`](https://developer.apple.com/documentation/uikit/uiviewcontrollertransitioncoordinatorcontext/viewcontroller(forkey:))
identifies the participating controllers. Any proposed observer must associate
those participants and the operation with the restoring sheet/presenter; an
ancestor or rotation coordinator cannot simply be assumed to belong to recovery.
Whether that association is available during the current nonanimated calls is
an empirical gate, not an established fact.

The Boolean returned by `animate(alongsideTransition:completion:)` describes
animation queuing, not presentation acceptance. Apple explicitly permits the
completion to run even when that method returns false. Neither return value
closes the missing-completion gap.

### Conditional proposal: cancellation to the existing fault event

For a demonstrated, correctly associated restoration cancellation that prevents
recovery, a coordinator callback could call the existing `fault()` without a new
stored state, queue or timer. Capture the transaction and participating controller
identities locally, and use the existing active-transaction, preparation-phase,
rollback, closed and faulted checks to reject obsolete callbacks. Ordinary
completion callbacks would need the same terminal/identity protection so they
cannot resume restoration after a fault. `fault()` already emits the navigation
fault and prevents subsequent observation; it does not require clearing
`restoringPreparation` first. Do not call `settleOverlay` or report rollback
success from the cancellation flag.

This is a **proposal only**, contingent on evidence that the callback belongs to
the failed restoration step and is still relevant when delivered. Callback order
and a completed earlier step must be checked: cancellation of an unrelated or
already superseded transition must not fault successful recovery. Successful
callbacks still require the existing observed-projection and detachment checks.
No coordinator, no callback, or an unassociated coordinator remains unresolved;
this proposal is not a general refusal detector or liveness guarantee.

## Interruption probe plan — execution recorded below

Use the admitted failed replacement-sheet scenario, preserving its original
sheet and transaction identities. Target both asynchronous restoration legs:
dismissal of the failed wrapper and re-presentation of the retained original.
Keep `animated: false`; lengthening or animating the production path would test
a different contract. If a leg completes synchronously or an interruption cannot
be placed inside it, record that timing/reachability limit instead of claiming
coverage. Instrument only a disposable probe.

For every attempt record ordinary completion delivery, coordinator availability
and from/to identities, registration return value, coordinator completion and
`isCancelled`, scene/window state, `restoringPreparation`, actual projection,
detachment, and terminal event count/order. Distinguish ordinary completion,
coordinator cancellation, both, a noncancelled coordinator completion only, and
neither. A bounded test observation period is evidence collection only, not a
proposed production timeout or proof of permanent noncompletion.

| Interruption | Placement and required observations |
| --- | --- |
| App backgrounds mid-restoration | Background during each reachable leg, then foreground. Record whether ordinary completion runs before suspension or after resume, cancellation is reported, or neither arrives after resume. Distinguish a suspended process from a live owner stuck with no terminal. |
| Scene disconnects | Disconnect the owning scene during each reachable leg. Record both callback channels, whether the navigation owner closes, and whether callbacks later reach a closed owner. Distinguish legitimate owner teardown from a still-live pending transaction; do not require a terminal on an already closed session. |
| Presenting page leaves its window | Use an admitted ancestor/window lifecycle operation while the owner is live, not an unrelated detached test controller. Record presenter attachment, both callback channels and the resulting projection/fault. If only scene teardown can cause it, record that restriction; forced hierarchy mutation is not evidence of admitted reachability. |
| Rotation during restoration | Rotate during each reachable leg. Record whether any coordinator belongs to rotation or the sheet transition, and whether ordinary completion, matched cancellation or neither occurs. Verify rotation alone does not fault a correctly restored sheet or alter retained identity/detents. |

The required result for an admitted, still-live owner is observed restoration
with one terminal or an explicit existing fault, never success based only on a
callback. A neither-callback case with a live pending owner remains a liveness
finding. If it is not reproduced, report the exact runtime and attempted timing;
absence of reproduction is not a guarantee across supported OS versions.

## Owner decision and liveness-gate exit criteria

**Recorded decisions (owner, 2026-10-23):**

1. The containment mapping is accepted separately from recovery, and the
   liveness gate is kept open under **option 2**.
2. After the executed results below, the owner **closes the gate under option
   2's exit criterion**:
   - The tested scope is accepted: iOS 27.0, both restoration legs, and all four
     interruptions. That includes the cases UIKit refused or that could not be
     placed inside a leg, as recorded with evidence.
   - No live, still-pending owner case was reproduced, so no recovery correction
     is required. `restoringPreparation` stays as classified (keep).
   - **Recorded exception:** recovery liveness on **iOS 16–26** is unverified.
     ADR-0023's observed-restoration-or-fault promise is accepted for those
     versions as a known, untested limitation, not as a demonstrated guarantee.
   - Reopen the gate if a reproducible pending case is found on any version, or
     when iOS 16–26 runtime evidence becomes available and contradicts this.

| Option | Evidence and consequence | Explicit exit criterion |
| --- | --- | --- |
| Accept the gap as a documented limitation | Existing successful restoration evidence is iOS 27.0 only; neither Apple documentation nor current tests exclude a live transaction waiting indefinitely. No behavior change. This accepts a limitation of the observed-restoration-or-fault promise, not proof that it holds. | Owner explicitly accepts the named pending-transaction risk and OS scope; record the exception against ADR-0023's recovery promise and in the supported-surface/task records before acceptance. Gate closes by risk acceptance only. |
| Require the interruption probes (**recommended**) | The nil-coordinator inference is invalid and cancellation coverage for these nonanimated calls is unknown. The finite matrix above can discriminate real reachability and usable signals without adding machinery. | Record results for both legs of all four interruptions, including unreachable timing with evidence, callback ordering and terminal outcomes. Any live pending case requires an approved correction with regression evidence or explicit acceptance under option 1. Owner accepts the tested OS scope and remaining older-OS limits; green iOS 27.0 probes alone do not establish an all-version guarantee. |
| Adopt coordinator-based detection | Primary documentation supports associated cancellation, not nil-as-refusal. The conditional proposal can reuse `fault()` but leaves absent-coordinator/callback cases open. | Owner approves the narrow proposal; subsequent implementation and regression evidence show matching cancellation faults once, late callbacks do not resume recovery, and normal/nonanimated/rotation cases do not falsely fault. The residual no-signal cases must additionally be resolved by option 2 or explicitly accepted under option 1. Coordinator registration alone cannot close this gate. |

Recommend option 2 before authorizing a production change. It tests whether the
existing signal actually covers a reachable failure and avoids installing a
false refusal check. The original revision supplied the plan and documentation analysis only.
The executed observations below add evidence without changing this decision or
implementing coordinator-based recovery.

## Executed option 2 interruption results — 2026-10-23

**iOS 27.0 only**, simulator `394B2939-328F-412D-9199-74C45E9164E6`.
Used the admitted failed replacement-sheet test: page 1/root 10, original sheet
2/root 20, failed replacement 3/root 30, epoch 1/navigator 9/transaction 5/revision 2.
Both restoration calls remained nonanimated. Disposable hooks observed both legs
and queued requests without extending their timing. Eight matrix attempts plus
two corrected background/foreground repeats and an instrumented baseline were
recorded. The observation window is evidence only, not a proposed timeout.

| Interruption | Target leg | Observed classification | Placement / reachability evidence | Log |
| --- | --- | --- | --- | --- |
| App background | Dismiss | Ordinary completion | Request at 156084.397; deactivation at 156084.509; dismiss completion at 156085.105 while inactive. Background arrived at 156085.318 during the following re-presentation, whose completion arrived at 156085.539 while backgrounded. Foreground/activation followed normally. Full background during dismissal was not reached. | [log](../tasks/stage_3_appbar_evidence/sheet_recovery_interruptions_2026-10-23/BackgroundDismiss-resumed.log) |
| App background | Re-present | Ordinary completion | Request at 156098.198; deactivation at 156098.312; completion at 156098.418 while inactive. Background at 156099.109 was after completion; foreground/activation followed. This targeted attempt did not background during the leg; the dismiss-targeted repeat above did. | [log](../tasks/stage_3_appbar_evidence/sheet_recovery_interruptions_2026-10-23/BackgroundPresent-resumed.log) |
| Scene disconnect | Dismiss | Ordinary completion; disconnect not reached | UIKit refused scene destruction: UISceneErrorDomain 0, current device does not support multiple scenes. No disconnect notification or owner closure. | [log](../tasks/stage_3_appbar_evidence/sheet_recovery_interruptions_2026-10-23/DisconnectDismiss.log) |
| Scene disconnect | Re-present | Ordinary completion; disconnect not reached | Same UIKit refusal; no disconnect notification or owner closure. | [log](../tasks/stage_3_appbar_evidence/sheet_recovery_interruptions_2026-10-23/DisconnectPresent.log) |
| Presenter leaves window | Dismiss | Ordinary completion; detachment not reached | The active owner rejected scoped-retirement admission (action 6, epoch 1, navigator 9, transaction 7, revision 2). Presenter remained attached. No forced hierarchy removal. | [log](../tasks/stage_3_appbar_evidence/sheet_recovery_interruptions_2026-10-23/WindowDismiss.log) |
| Presenter leaves window | Re-present | Ordinary completion; detachment not reached | Same admission rejection with restoringPreparation true. Presenter remained attached. | [log](../tasks/stage_3_appbar_evidence/sheet_recovery_interruptions_2026-10-23/WindowPresent.log) |
| Rotation | Dismiss | Ordinary completion; rotation not reached | Geometry request rejected: UISceneErrorDomain 101, requested landscapeLeft; controller supports portrait. End orientation remained portrait, 440 × 956. | [log](../tasks/stage_3_appbar_evidence/sheet_recovery_interruptions_2026-10-23/RotationDismiss.log) |
| Rotation | Re-present | Ordinary completion; rotation not reached | Same geometry refusal; portrait bounds unchanged. This does not establish behavior during an actual rotation. | [log](../tasks/stage_3_appbar_evidence/sheet_recovery_interruptions_2026-10-23/RotationPresent.log) |

All recorded paths delivered ordinary dismissal and re-presentation completions,
restored the same original wrapper, detached the failed route, cleared
`restoringPreparation`, and emitted one replacement terminal with no fault.
No coordinator cancellation occurred. Noncancelled coordinator callbacks also
arrived: during dismiss the coordinator was page → failed wrapper (the preceding
incoming presentation), while after re-present it was page → original wrapper
and nonanimated. A nil coordinator before re-present did not prevent completion.
These observations do not establish a cancellation-based fix.

**No live, still-pending owner case (“neither” with no terminal) was reproduced.**
The corrected dismissal-targeted background attempt did background during the
following re-presentation and completed before foregrounding. Full background
during dismissal, scene disconnection, live-owner window departure and actual
rotation were not reached. Retirement refusal is evidence for this root-owner
scenario, not proof that every possible ancestor lifecycle is impossible.

See the [evidence record](../tasks/stage_3_appbar_evidence/sheet_recovery_interruptions_2026-10-23/README.md)
for callback ordering, terminal arrays, bounds/detents, instrumentation and
reachability limits, primary API references and source-restoration verification.

**Recommendation against option 2's exit criterion:** the finite matrix and its
limits are now recorded, but owner acceptance of the tested OS scope and remaining
limits is still required. Keep the recovery gate open for owner review; do not
infer an all-version guarantee or add a speculative coordinator fault check.
Decide whether the unreached cases require a separately scoped admitted fixture
or explicit acceptance of the evidence limits. Containment remains Accepted;
recovery remains open under option 2. No decisions or production behavior change.

### Scoped follow-up: real disconnect and rotation — 2026-10-23

**iOS 27.0 only.** Used the existing iPad Pro 11-inch (M5) simulator
`70FF951C-1759-4E28-887B-6E90BE59BEFF` with disposable multiple-scene configuration,
and the original iPhone 18 Pro Max. Original scenario identities and both
`animated: false` restoration calls were preserved.

| Interruption | Target leg | Classification | Reachability / terminal result |
| --- | --- | --- | --- |
| Real iPad scene disconnect | Dismiss | Ordinary completion | Owning-scene disconnect occurred after both restoration completions and the one replacement terminal. Deactivation occurred during restoration. |
| Real iPad scene disconnect | Re-present | Ordinary completion | Same ordering: completion/terminal before real disconnect. No in-leg disconnection reached. |
| iPhone rotation | Dismiss | Ordinary completion; in-leg rotation refused | Landscape works before setup and after restoration. In-leg request rejected by UIKit despite landscape-capable masks. |
| iPhone rotation | Re-present | Ordinary completion; in-leg rotation refused | Same refusal. Subsequent actual rotation retains the original sheet and detents with no fault. |

[Per-attempt logs, coordinator identities and timing](../tasks/stage_3_appbar_evidence/sheet_recovery_interruptions_2026-10-23/README.md#scoped-follow-up--real-scene-disconnect-and-rotation)
include the iPad XCTest host exits rather than reporting them as passing tests.
At genuine disconnection the test-owned owner still reported `closed=false`,
`restoring=false`, phase 2 and an already delivered terminal; the host process
then exited. Owner closure and later callbacks into a closed owner were not
observed. A disconnected scene or process exit is not proof of owner closure,
and no terminal is required from an already closed session.

No portrait-only production override was found in NativelyRouteViewController,
the navigation owner or Runner's root. Controller masks admitted landscape;
the same fixture actually rotated before setup and with the restored sheet.
The observed refusal is specific to the transition state tested, not evidence
of a permanent Natively portrait restriction. UIKit's internal reason remains
unestablished. Rotation coordinators were identified through viewWillTransition,
separately from incoming-presentation and retained-sheet coordinators. No
orientation overrides or artificial delays to restoration were introduced.

**No live, still-pending owner case was reproduced.** Actual disconnect and
rotation were reached, but neither overlapped either restoration leg. No
coordinator cancellation was observed. Against option 2's exit criterion,
recommend keeping the gate open for explicit owner acceptance of these timing
and iOS 27.0-only limits. The evidence does not justify a speculative fault rule
or an all-interruption guarantee. Any further probe needs an admitted way to
reach the missing overlap. Containment acceptance, recovery decisions and
production behavior are unchanged.

## Sheet delegate decision

Do not attach `self` or `NoChromeDelegate` as the sheet navigation delegate.
Their `willShow`/`didShow` logic observes the main logical page stack, starts
native page-back transactions and settles page preparation. `NoChromeDelegate`
also exposes the main stack's custom interactive-pop animator. A single-route
sheet wrapper has no such page transition; reusing those callbacks could compare
its singleton stack with the unrelated main committed projection.

Sheet chrome is updated directly by `configureAppBars`/`applyChrome`. The inner
route supplies appearance metrics/readiness. The outer
`UIPresentationController.delegate` supplies dismissal events. These are separate
delegate roles. Nested Navigators have their own existing owner, rather than
turning the sheet wrapper into a second stack. No delegate behavior change is
proposed or required by the current admitted sheet surface.

## Validation and open decisions

Runtime evidence is **iOS 27.0 only**. Passing tests do not establish the absence
of skipped completions across iOS 16–26, interruptions or all presentation states.
See the task-record checkpoint for exact runs and results.

The stable per-sheet containment mapping is accepted (owner, 2026-10-23). The
recovery gate is closed under option 2 for the tested iOS 27.0 scope, with the
iOS 16–26 exception recorded above. The missing-completion risk is accepted as
untested on iOS 16–26, not resolved. This does not complete the subphase or
Phase 15. Android is unchanged.

## Root Scaffold surface inheritance (owner approved, 11 December 2026)

A sheet containing a root Scaffold uses that Scaffold's resolved background
on its existing UIKit route and enclosing navigation-controller surface.
The root Scaffold reports its color through the existing presentation root's
backgroundColor property. Nested Scaffold bodies do not own the sheet surface.
Removing the root Scaffold clears this value and restores the native material.
Theme and local background updates retain the controllers and their gestures.
The outer controller paints the fill once; the root Scaffold and detached
content plane are transparent, preserving alpha semantics.
There is currently no explicit sheet-background field in the public sheet
options. An explicit override API is outside this change.

Existing abstractions inspected: NativePresentationRoot, Scaffold, NavigationActivity,
NativelyRouteViewController and the existing backgroundColor property.
Reason a new abstraction is necessary: no new native view or wire field is needed.
Dart owns color resolution; Natively associates it with the existing presentation
root; UIKit owns painting the presented controller, stretching and dismissal.

Android retains the root Scaffold decoration. The existing Material route
bridge reads that opaque solid surface and applies it to its native shape.
The UIKit-only backing path must not suppress that Android decoration.
