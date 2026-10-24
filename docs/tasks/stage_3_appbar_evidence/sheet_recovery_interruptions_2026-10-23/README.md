# ADR-0040 option 2 interruption evidence — 2026-10-23

## Scope and method

**Runtime evidence is iOS 27.0 only**, iPhone 18 Pro Max simulator
`394B2939-328F-412D-9199-74C45E9164E6`. Xcode's build SDK was 27.1;
that is not the simulator runtime. No runtimes downloaded.

Used the existing `RunnerTests.verifySheetChrome` failed replacement scenario:
epoch 1, navigator 9, page presentation/lifetime 1/root 10; retained original
sheet presentation/lifetime 2/root 20; replacement presentation/lifetime 3/root 30;
replacement transaction 5/revision 2. Withheld replacement content readiness as
in the existing test. Original object IDs, scene session ID and actual hierarchy
are printed in every log. The original sheet had medium/large detents, selected
large, and the same chrome mapping. No replacement identities were invented to
exercise restoration.

Disposable observations surrounded the existing dismiss/present calls and their
completion handlers. Both calls remained `animated: false`. At entry a hook
queued the interruption request for the next main-queue turn; it added no delay
to either restoration call. Captured uptime, transaction/phase, restoring flag,
closed/faulted state, actual page stack and overlay object identity, each route's
window attachment and detachment, scene/app state. Coordinator observations at
entry and return include identity, from/to, animated/interactive flags,
registration result and cancellation on completion. Lifecycle notifications and
navigation event timestamps/order were also recorded.

Each matrix attempt observed eight seconds from replacement initiation, plus a
one-second final observation. These are evidence windows, **not production
timeouts or proof of eventual completion**. Initial setup assertions still ran;
probe return paths recorded results without asserting that interruptions must
succeed. Ten matrix attempts (eight cells plus two background repeats) ran to
completion, plus an instrumented baseline. Passing XCTest here is not a claim
that all requested interruptions occurred.

The interruption mechanisms were public UIKit operations:
- Background: open an HTTPS URL in the external browser; foreground through
  `simctl launch` for the verified bundle `com.natively.example.counter`, after
  observing the background notification. The first two attempts used an
  incorrect foreground bundle and did not verify resume; they are retained as
  timing evidence in BackgroundDismiss.log/BackgroundPresent.log. The `-resumed`
  logs are the corrected complete background/foreground attempts.
- Scene: `requestSceneSessionDestruction` for the owning session. Apple documents
  scene disconnection on success and an error callback on failure:
  [Apple documentation](https://developer.apple.com/documentation/uikit/uiapplication/requestscenesessiondestruction(_:options:errorhandler:)).
- Window: checked the existing scoped-retirement admission during each leg.
  `acceptsControl` requires `active == nil`; native page-pop admission also requires
  no active transaction. This scenario is the root owner, not a nested ancestor
  case. `host.reset()` would close/remove the owner, not leave this owner live;
  it was not substituted for live-owner detachment. An admitted nested ancestor
  removal was not established by this root scenario. No direct removeFromSuperview,
  synthetic scene callback, or arbitrary parent replacement was used.
- Rotation: `requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeLeft))`
  with its error handler, following the existing native-test pattern:
  [Apple documentation](https://developer.apple.com/documentation/uikit/uiwindowscene/requestgeometryupdate(_:errorhandler:)).
  The app plist admits landscape, but UIKit reported the current controller's
  effective supported orientation as portrait. No override was installed to
  manufacture rotation coverage.

## Results

The [instrumented baseline excerpt](instrumented-baseline.excerpt.log) preserves
the invocation, callback observations, terminal order and XCTest result. Build
commands and unrelated diagnostics have been omitted.

| Interruption | Target leg | Observed classification | Placement / reachability evidence | Log |
| --- | --- | --- | --- | --- |
| App background | Dismiss | Ordinary completion | Request at 156084.397; deactivation at 156084.509; dismiss completion at 156085.105 while inactive. Background arrived at 156085.318 during the following re-presentation, whose completion arrived at 156085.539 while backgrounded. Foreground/activation followed normally. Full background during dismissal was not reached. | [log](BackgroundDismiss-resumed.log) |
| App background | Re-present | Ordinary completion | Request at 156098.198; deactivation at 156098.312; completion at 156098.418 while inactive. Background at 156099.109 was after completion; foreground/activation followed. This targeted attempt did not background during the leg; the dismiss-targeted repeat above did. | [log](BackgroundPresent-resumed.log) |
| Scene disconnect | Dismiss | Ordinary completion; disconnect not reached | UIKit refused scene destruction: UISceneErrorDomain 0, current device does not support multiple scenes. No disconnect notification or owner closure. | [log](DisconnectDismiss.log) |
| Scene disconnect | Re-present | Ordinary completion; disconnect not reached | Same UIKit refusal; no disconnect notification or owner closure. | [log](DisconnectPresent.log) |
| Presenter leaves window | Dismiss | Ordinary completion; detachment not reached | The active owner rejected scoped-retirement admission (action 6, epoch 1, navigator 9, transaction 7, revision 2). Presenter remained attached. No forced hierarchy removal. | [log](WindowDismiss.log) |
| Presenter leaves window | Re-present | Ordinary completion; detachment not reached | Same admission rejection with restoringPreparation true. Presenter remained attached. | [log](WindowPresent.log) |
| Rotation | Dismiss | Ordinary completion; rotation not reached | Geometry request rejected: UISceneErrorDomain 101, requested landscapeLeft; controller supports portrait. End orientation remained portrait, 440 × 956. | [log](RotationDismiss.log) |
| Rotation | Re-present | Ordinary completion; rotation not reached | Same geometry refusal; portrait bounds unchanged. This does not establish behavior during an actual rotation. | [log](RotationPresent.log) |

## Callback and terminal interpretation

Every attempt delivered both ordinary restoration completions. No coordinator
reported cancellation. Consequently the classification is **ordinary completion**,
not “both” (ordinary plus cancellation), “coordinator cancellation”,
“noncancelled coordinator completion only”, or “neither”. Some noncancelled
coordinator completions also arrived, as detailed below.

The baseline and all matrix runs showed:
- At dismiss entry and immediate return, the available coordinator's `from` was
  the presenting page and `to` the failed wrapper, with `animated=true`. It was
  the incoming presentation's coordinator, not a demonstrated dismissal signal.
  Both observation registrations returned true and completed `isCancelled=false`
  before the ordinary dismissal completion. Two observation callbacks are two
  registrations on the same transition, not two transitions or terminal events.
- At re-present entry, coordinator was nil. Immediately after `present`, the
  coordinator was page → retained original wrapper, `animated=false`; registration
  returned true and completion reported `isCancelled=false`. Nil at entry was
  not a refusal. This was a matched presentation signal.
- Ordinary dismiss completion saw no overlay and failed route 3 detached.
  Re-present completion saw the original wrapper restored. Snapshots at handler
  entry naturally still say `restoring=true`, before the production handler clears
  it. Final snapshots show `restoring=false`, `closed=false`, `faulted=false`,
  transaction phase 2 (terminal awaiting acknowledgement), page 1 and the same
  original overlay, original route 2 attached, failed route 3 detached.
- Exactly one replacement terminal (tag 4) and zero fault events (tag 6) occurred.
  Metric events (tag 2) can surround it. Acknowledgement was deliberately left
  until after observation (baseline) or fixture cleanup (matrix); phase 2 is
  **not** a still-pending restoration. Setup transactions have their own earlier
  terminals; the logged `terminal tags` array is reset for transaction 5.
- Retained wrapper identity, medium/large detents and selected large detent were
  unchanged at the final observation. Rotation attempts did not rotate.

Final event arrays for the ten matrix attempts:

- [WindowDismiss](WindowDismiss.log): `[2, 2, 4]`.
- [WindowPresent](WindowPresent.log): `[2, 2, 4]`.
- [RotationDismiss](RotationDismiss.log): `[2, 2, 4]`.
- [RotationPresent](RotationPresent.log): `[2, 2, 4]`.
- [DisconnectDismiss](DisconnectDismiss.log): `[2, 2, 4]`.
- [DisconnectPresent](DisconnectPresent.log): `[2, 2, 4]`.
- [BackgroundDismiss](BackgroundDismiss.log): `[2, 2, 4, 2, 2, 2, 2]`.
- [BackgroundPresent](BackgroundPresent.log): `[2, 2, 4, 2, 2, 2, 2]`.
- [BackgroundDismiss-resumed](BackgroundDismiss-resumed.log): `[2, 2, 2, 2, 2, 2, 4]`.
- [BackgroundPresent-resumed](BackgroundPresent-resumed.log): `[2, 2, 4, 2, 2, 2, 2]`.

## Conclusion and limits

**No live, still-pending owner case (“neither” with no terminal) was reproduced.**
The strongest interruption observation is the repeat targeting dismissal: app
background arrived during re-presentation and its ordinary completion plus one
terminal arrived while backgrounded, before foregrounding. Full background during
dismissal, real scene disconnect, live-owner presenter detachment, actual rotation,
and coordinator cancellation were not reached. No claim covers iOS 16–26.

Against option 2's exit criterion, the finite matrix is recorded, including
reachability limits, but owner acceptance of this scope remains necessary.
Recommend **keeping the gate open**, without a speculative recovery change: these
results do not justify a nil-coordinator fault rule or an all-interruption
liveness guarantee. Owner review should decide whether to accept the documented
reachability/OS limits or request a separately scoped admitted fixture for the
unreached lifecycle cases. There is no reproduced pending case requiring an
approved correction on this evidence.

## Restoration

The two instrumented files were restored from byte backups before documentation
edits. Every pre-existing tracked/untracked nonignored file matched its baseline
SHA-256, and `git status --short` was byte-identical to the starting status; see
[restoration.txt](restoration.txt). The [restored-build excerpt](restored-build.excerpt.log)
preserves the invocation and successful build-for-testing result; it is not a test run. Final verification and clone inventory are
recorded in that file. Only the requested ADR/task documentation and this evidence
directory are added by this task. Disposable instrumentation/scripts are removed;
no production behavior, decisions, staging, commits or pushes changed.


## Scoped follow-up — real scene disconnect and rotation

**Runtime evidence remains iOS 27.0 only.** Used the existing iPad Pro 11-inch
(M5), `70FF951C-1759-4E28-887B-6E90BE59BEFF`, and the same iPhone 18 Pro Max.
No device or runtime was created/downloaded. The iPad started shutdown.
The disposable Runner plist enabled `UIApplicationSupportsMultipleScenes`; its
original bytes were backed up. No orientation masks or production lifecycle
behavior were overridden.

The failed replacement scenario, IDs, nonanimated restoration calls and
next-main-turn interruption requests were unchanged. Observations used the same
fields as the first run. The planned observation was eight seconds from failed
replacement initiation; scene destruction ended the test process earlier.
Rotation diagnostics added a one-second preflight in each direction **before
navigation setup**, and two seconds to observe a settled-sheet rotation **after
restoration**. These waits did not delay either restoration call and are not
production timeout proposals. A disposable UIViewController subclass only logged
`viewWillTransition` and coordinator completion, calling super; it did not alter
supported orientations, autorotation or presentation behavior.

| Interruption | Target leg | Outcome classification | Actual placement and evidence | Log |
| --- | --- | --- | --- | --- |
| iPad owning-scene disconnect | Dismiss failed wrapper | Ordinary completion | Destruction requested at 157730.613 while restoring. Dismiss completion 157731.321; re-present completion and terminal 157731.540; owning-scene disconnect 157731.568. Actual disconnect occurred **after both legs**, not inside dismissal. | [log](Followup-iPadDisconnectDismiss.log) |
| iPad owning-scene disconnect | Re-present original | Ordinary completion | Requested at 158123.884 while restoring; completion/terminal 158124.160; owning-scene disconnect 158124.850. Again disconnect was after restoration, although deactivation occurred during it. | [log](Followup-iPadDisconnectPresent.log) |
| iPhone rotation | Dismiss failed wrapper | Ordinary completion; in-leg rotation refused | Existing landscape configuration rotates before setup. In-leg request returns UISceneErrorDomain 101 despite active mask 30 and autorotation true. Settled original sheet subsequently rotates to landscape, 956 × 440. | [log](Followup-Rotation.log) |
| iPhone rotation | Re-present original | Ordinary completion; in-leg rotation refused | Same transition-time refusal. Actual settled-sheet rotation succeeds with the retained wrapper and detents unchanged; no cancellation or fault. | [log](Followup-Rotation.log) |

### Scene disconnection and owner lifetime

Both iPad attempts report `multiple=true`, the owning session ID, and a genuine
`UISceneDidDisconnectNotification` with `owning=true, connected=false`. At that
notification the test-owned navigation object still reports `closed=false`,
`restoring=false`, phase 2 (terminal awaiting acknowledgement), the original
wrapper, original route attached and failed route detached. Scene state is
unattached (-1). View/window attachment is logged separately and is **not** proof
that a disconnected scene remains visible.

Both ordinary callbacks and the matched re-presentation coordinator completion
arrived before disconnection. No coordinator reported cancellation. Replacement
terminal order was `[2, 2, 4]`: one terminal, no fault. Setup transactions have
their own earlier terminals and are not counted as transaction 5 terminals.

XCTest then lost the host process, restarted it, and reported test execution
failure. These are **not passing XCTest cases**, and there is no eight-second
post-disconnect observation. No `closed=true` snapshot or callback into a closed
owner was observed. Do not infer navigation-owner closure from scene destruction
or from the test-process exit: this fixture retains a local host/owner, and the
Runner SceneDelegate has no explicit scene-disconnect close hook. Conversely,
the already delivered terminal means this is not a reproduced live pending
restoration. No terminal is demanded from a closed session, and no artificial
`host.reset()` was added on disconnect. The later-callback/closed-owner question
remains unexercised.

The first re-presentation launch attempt failed before running the test with
NSPOSIXErrorDomain 3. Reinstalling the built fixture allowed the recorded retry.
That launch failure supplies no restoration evidence.

### Why rotation was refused, and what actually rotated

Source inspection found no portrait-only override in
[NativelyPageNavigation.swift](../../../../native/ios/Sources/NativelyIos/NativelyPageNavigation.swift)
(including `NativelyRouteViewController`, line 1212) or
Runner's [NativelyViewController](../../../../examples/counter/ios/Runner/AppDelegate.swift)
(line 5). Restoration is at line 936 and owner close at line 1021 of the restored
navigation source. The existing
[SceneDelegate](../../../../examples/counter/ios/Runner/SceneDelegate.swift)
has no scene-disconnect close override. Both visible windows' roots, the parent,
page navigation controller, page, sheet wrapper and content reported mask 30;
the app reported mask 26 (portrait and both landscapes). The active presented
controller also reported `shouldAutorotate=true`. The existing plist admits
landscape. Therefore a production portrait-only restriction was **not** established.

The same fixture successfully reached landscape (orientation 4) before setup,
returned to portrait, then received the portrait-only refusal during either
restoration leg. After ordinary restoration it successfully reached landscape
again. This isolates the refusal to the observed transition state, rather than
a permanent fixture or Natively mask. It does not establish UIKit's undocumented
internal reason, or prove that every possible rotation source is refused.
Refreshing supported-orientation preferences on the active controller did not
make the in-leg request succeed. No test-only orientation override was used.

Coordinator identities prevent conflating these events:
- Dismiss-targeted run: the in-leg coordinator `0x116d85700` was the incoming
  presenter → failed-wrapper presentation, animated, not a rotation coordinator.
  Actual settled rotation used `0x116ccbdc0`, target size 956 × 440, from the
  fixture root with no `to` controller, and completed without cancellation.
- Re-present-targeted run: the in-leg coordinator `0x116e11a80` was the
  nonanimated presenter → retained-original presentation. The actual settled
  rotation used `0x116e13c40` for the current fixture root. A still-retained
  previous fixture root also logged `0x116e13480`; neither was a sheet
  presentation coordinator.
- Both attempts ended with `restoring=false`, `closed=false`, `faulted=false`,
  one replacement terminal, then rotation metrics (`[2, 2, 4, 2, 2]`). The original
  wrapper remained identical, medium/large detents and selected large remained,
  and the failed route stayed detached. Both rotation tests passed.

An earlier re-presentation test started before its UIWindowScene connected and
failed setup. The final fixture waits for scene connection **before navigation
setup**; it does not modify restoration timing. That failed setup is not counted
as a probe outcome.

### Follow-up conclusion and option 2 recommendation

**No live, still-pending owner case (“neither” with no terminal) was reproduced.**
Real iPad scene disconnection and actual iPhone rotation were demonstrated, but
neither was placed inside a restoration leg: scene disconnection arrived later,
and UIKit refused the in-leg geometry requests. No cancellation or late callback
into a closed owner was reached. This improves the reachability evidence without
claiming the missing overlap coverage.

Against option 2's exit criterion, record these limits and return to the owner;
**keep the recovery gate open**. There is no reproduced pending case supporting
a production correction, and no basis for nil-coordinator faulting. Owner
acceptance must explicitly cover these timing limits and the iOS 27.0-only scope;
if actual overlap is required, the current fixture has not met that requirement.
Containment acceptance and all ADR decisions remain unchanged. Further probes
should require a concrete admitted way to reach the missing overlap, not delays,
forced hierarchy changes or a synthetic disconnect.


Follow-up portrait restoration was verified in a final re-presentation repeat:
[repeat/cleanup log](Followup-RotationCleanup.log), `orientation=1`, 440 × 956.
It again preserved identity/detents with one terminal and no fault. The iPad
process exit prevented a final post-disconnect detent dump; no claim is made
about detents after that exit. Source/tree and device restoration are recorded
in [follow-up restoration](followup-restoration.txt).
