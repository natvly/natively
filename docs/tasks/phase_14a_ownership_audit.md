# Phase 14A ownership audit (before production changes)

**Historical audit.** The open findings below describe the pre-implementation
state; they are superseded by the production evidence in
[Phase 14A acceptance](phase_14a_ios_interactive_fallback_acceptance.md).
Phase 14A was marked **COMPLETE on 2 October 2026** after the project owner
accepted the final simulator visuals and Reduce Motion continuity. The ownership
classifications remain useful context, but the old interactive-swipe blocker is
not current. Phase 14B was not started by this closure.

Scope: the current page-only native adapters and the existing shared navigation
protocol. This records what the code and existing tests prove; a green test for
the current protocol is not, by itself, proof that the protocol is minimal.

References below use these abbreviations: `T` =
`packages/natively_widgets/lib/src/navigation/transaction.dart`; `B` =
`packages/natively_widgets/lib/src/navigation/transaction_commit.dart`; `M` =
`packages/natively_widgets/lib/src/navigation/mounted_host.dart`; `W` =
`packages/natively_native_model/lib/src/navigation.dart`; `I` =
`native/ios/Sources/NativelyIos/NativelyPageNavigation.swift`; `A` =
`native/android/src/main/kotlin/com/natively/android/NativelyPageNavigation.kt`.
The relevant tests are `packages/natively_widgets/test/navigation_*`,
`native/ios/Tests/NativelyIosTests/Navigation*`, and
`example/counter/android/app/src/test/kotlin/com/natively/android/Natively*Navigation*`.

Platform documents: [UIKit navigation controller](https://developer.apple.com/documentation/uikit/uinavigationcontroller),
[UIKit didShow](https://developer.apple.com/documentation/uikit/uinavigationcontrollerdelegate/navigationcontroller%28_%3Adidshow%3Aanimated%3A%29),
[AndroidX FragmentManager back-stack listener](https://developer.android.com/reference/androidx/fragment/app/FragmentManager.OnBackStackChangedListener),
[AndroidX back callback](https://developer.android.com/reference/androidx/activity/OnBackPressedCallback),
and [Material BottomSheetBehavior](https://developer.android.com/reference/com/google/android/material/bottomsheet/BottomSheetBehavior).
ADR-0023 and the prior Phase 14 native probes establish the approved ownership
boundary. No additional mature-framework source is needed for these native
lifecycle questions.

## Logical and presentation identity

Mechanism: route keys and monotonic lifetime IDs. Files: `T`, public
`navigator.dart`. Problem it currently solves: correlates a logical entry and
settles its result once. Required public behaviour: stable route identity through
presentation changes. Native/platform requirement: native dismissal must name
the correct entry. Current owner: Dart. Expected owner: Dart. Existing evidence:
`T` validates keys and correlates native start with top lifetime. Relevant native
documentation: UIKit didShow; AndroidX back-stack listener. Relevant
mature-framework precedent: none needed. Current tests: navigation transaction
identity and stale-event tests. Classification: **KEEP**. Reason: a controller or
Fragment identity alone does not identify the logical route lifetime.

Mechanism: independent presentation IDs and descriptors. Files: `T`, `W`, wire,
`I`, `A`. Problem it currently solves: permits a retained logical route to change
native presentation owner. Required public behaviour: presentation replacement
preserves logical lifetime. Native/platform requirement: native containers own
specific root views. Current owner: Dart allocates; native validates. Expected
owner: same. Existing evidence: `reconcile` retains lifetime while allocating a
new presentation ID. Relevant native documentation: UIKit navigation controller;
AndroidX FragmentManager. Relevant mature-framework precedent: none needed.
Current tests: presentation-replacement and ownership-projection tests.
Classification: **KEEP**. Reason: logical and native view ownership differ.

Mechanism: native projection/revision proof. Files: `T`, `W`, native transaction
files. Problem it currently solves: rejects a native settlement for a different
stack/root. Required public behaviour: no stale or duplicate logical pop. Native
requirement: asynchronous completion can arrive after another intent. Current
owner: Dart validates against native observation. Expected owner: same. Existing
evidence: `settleNative` compares every root, lifetime, presentation and
presenter. Relevant native documentation: UIKit didShow; AndroidX back-stack
listener. Mature-framework precedent: none needed. Current tests: malformed
projection, revision and duplicate event tests. Classification: **KEEP** for
the existing ABI; **INVESTIGATE** whether full projection is the eventual minimum.
Reason: changing accepted ADR-0023's transaction ABI requires review.

## Native presentation and interactive ownership

Mechanism: contained UIKit `UINavigationController` for pages. Files: `I`, iOS
host. Problem: real page push/pop and gestures. Required behaviour: native page
presentation. Native requirement: UIKit owns transition visuals and temporary
stack changes. Current/expected owner: UIKit, coordinated by Natively. Evidence:
production page tests and owner-reported button push/pop; physical-device swipe
commit was **not verified at this audit point**. Documentation: UIKit navigation controller and
didShow. Precedent: none needed. Tests: `NavigationPageTests`. Classification:
**KEEP**, with interactive device behaviour **INVESTIGATE**. Reason: the accepted
container was present, but the reported swipe failure remained open at this
audit point.

Mechanism: iOS `willShow`/`didShow` native-back settlement. Files: `I`. Problem:
distinguishes beginning from committed/cancelled native pop. Required behaviour:
Dart stack stays committed until terminal outcome. Native requirement: UIKit can
cancel interactive navigation. Current owner: UIKit transition; Natively assigns
identity and reports terminal projection. Expected owner: same. Evidence: code
uses actual `viewControllers` at didShow; no Dart progress stream. Documentation:
UIKit delegate callbacks and transition coordinator. Precedent: none needed.
Tests: iOS native-pop fixture; real swipe cancellation still unverified.
Classification: **KEEP / INVESTIGATE**. Reason: boundary is sound, gesture
activation and cancellation need runtime proof.

Mechanism: AndroidX FragmentManager pages. Files: `A`, route Fragment, Android
host. Problem: real page back stack and native animation. Required behaviour:
native page presentation/back. Native requirement: FragmentManager owns accepted
back transition. Current/expected owner: FragmentManager; Natively correlates.
Evidence: targeted Android host tests passed in the owner handoff. Documentation:
FragmentManager listener. Precedent: none needed. Tests: `NativelyPageNavigationTest`.
Classification: **KEEP**. Reason: no Dart-driven gesture visuals.

Mechanism: Android predictive started/progress/cancel/commit observation. Files:
`A`. Problem: keeps committed Dart state unchanged during progress/cancel.
Required behaviour: one logical pop only on commit. Native requirement:
FragmentManager owns predictive page animation. Current/expected owner:
FragmentManager; Natively reports start and terminal only. Evidence: listener
callbacks and cancellation tests. Documentation: FragmentManager listener.
Precedent: none needed. Tests: predictive cancellation/commit and overlap tests.
Classification: **KEEP**. Reason: native progress stays native.

Mechanism: native modal presentation. Files: `W`, `T`, `I`, `A`. Problem:
currently none; descriptors admit modal, but both adapters reject non-page
kinds. Required behaviour: UIKit UIViewController presentation and Android
full-screen Fragment. Native requirement: native modal lifecycle/dismissal.
Current owner: no production owner. Expected owner: UIKit/FragmentManager,
correlated to Dart. Evidence: page-only guards in both adapters. Documentation:
UIKit presentation and AndroidX FragmentManager. Precedent: not needed. Tests:
none in production. Classification: **REPLACE missing adapter path**. Reason:
14A cannot pass without it; extend the existing navigation adapters.

Mechanism: native sheet presentation. Files: `W`, `T`, `I`, `A`. Problem:
currently none; descriptors admit sheet, adapters reject it. Required behaviour:
native sheet and native dismissal. Native requirement: UIKit
`UISheetPresentationController`; Material `BottomSheetBehavior` owns Android
sheet motion, drag and predictive visuals. Current owner: no production owner.
Expected owner: those native components; Natively Android host only owns scrim,
outside target and one forwarding back callback. Evidence: accepted ADR-0023 and
disposable capability probes, not production integration. Documentation:
UIKit sheet presentation; Material BottomSheetBehavior. Precedent: not needed.
Tests: capability probes only. Classification: **REPLACE missing adapter path**.
Reason: probe code is evidence, not production abstraction.

Mechanism: native dismissal callbacks. Files: `I`, `A`. Problem: correlate user
back to a logical route. Required behaviour: exactly-once committed pop or no
mutation on cancel. Native requirement: terminal callback reflects actual
projection. Current owner: UIKit/FragmentManager for pages, absent for overlays.
Expected owner: native component for all three presentations; Dart owns adoption.
Evidence: page tests only. Documentation: UIKit didShow; FragmentManager listener;
Material terminal `STATE_HIDDEN`. Precedent: none. Tests: page-native pop tests.
Classification: **KEEP pages; INVESTIGATE overlay implementation**. Reason:
overlay dismissal needs a corresponding terminal signal.

## Bridge, staging and lifecycle

Mechanism: deterministic command/event wire. Files: `W`, FFI navigation wire,
native decoders. Problem: crosses an asynchronous runtime boundary. Required
behaviour: correlate native observations without gesture-progress chatter.
Native requirement: none beyond transport. Current/expected owner: Natively
transport, not a renderer. Evidence: wire tests and no progress payload.
Documentation: ABI spec; native lifecycle documents above. Precedent: none.
Tests: Dart/iOS/Android wire tests. Classification: **KEEP**. Reason: accepted
ABI; changing its shape requires ADR review.

Mechanism: staged versus committed transaction state and terminal settlement.
Files: `T`, native transaction files. Problem: incoming content must exist for a
native transition before the logical stack changes. Required behaviour: no
premature committed pop or duplicate result. Native requirement: UIKit and
FragmentManager can cancel. Current owner: Dart logical state, native transient
state. Expected owner: same. Evidence: explicit staged `desired`, terminal
projection and cancellation tests. Documentation: didShow; FragmentManager
listener. Precedent: none. Tests: navigation transaction tests. Classification:
**KEEP**. Reason: this is the core committed/interactive boundary.

Mechanism: settlement acknowledgement and native release. Files: `B`, `T`,
native transactions, `I`, `A`. Problem: serializes next operation and prevents
native root disposal before native owner releases it. Required behaviour:
exactly-once result and safe disposal. Native requirement: a departing controller
or Fragment may still own its content after transition callbacks. Current owner:
Dart issues acknowledgement; native proves release. Expected owner: same under
accepted ADR, subject to later evidence-based simplification. Evidence: real
Android cancellation-overlap negative control and native release tests.
Documentation: UIKit didShow; FragmentManager listener. Precedent: none needed.
Tests: transaction release, page guard overlap. Classification: **KEEP**.
Reason: deleting it would reopen an observed race and change the accepted ABI.

Mechanism: pending command queue and operation revision revalidation. Files:
`T`. Problem: sequential native ownership and reentrant Dart requests. Required
behaviour: a queued pop cannot remove a new top route. Native requirement: native
transition is singular per container. Current/expected owner: Dart. Evidence:
`_schedule` rebuilds against committed state and checks target. Documentation:
UIKit transition coordinator; FragmentManager listener. Precedent: none. Tests:
queued-pop/reentrant transaction tests. Classification: **KEEP**. Reason: the
queue is bounded by active native ownership rather than gesture progress.

Mechanism: epoch, transaction parity and revision. Files: `T`, `W`, `I`, `A`,
hosts. Problem: distinguish reset sessions, native-origin operations and late
events. Required behaviour: stale callbacks cannot mutate a fresh route.
Native requirement: asynchronous delegate/listener callbacks can outlive a
logical request; host reset can keep the Activity/process alive. Current owner:
Natively assigns and validates identity. Expected owner: same. Evidence: reset
and stale-event tests. Documentation: UIKit delegate and AndroidX callback
lifecycle. Precedent: none. Tests: epoch/reset/duplicate tests. Classification:
**KEEP**. Reason: route/presentation IDs alone do not distinguish reused native
container sessions or transaction outcomes.

Mechanism: route-local measured metrics and content-ready gate. Files: `M`,
`B`, presentation root, `I`, `A`. Problem: first content layout must use the
actual native route bounds and insets. Required behaviour: no guessed viewport
or wrong first frame. Native requirement: UIKit `viewIsAppearing` and Android
route view lifecycle reveal authoritative bounds. Current owner: native
measures; Dart lays out/materializes; native begins. Expected owner: same.
Evidence: owner-approved iOS preparation and Android capability preflight;
layout/readiness tests. Documentation: UIKit viewIsAppearing; Android view
insets APIs. Precedent: none. Tests: navigation frame commit/readiness,
preparation rollback. Classification: **KEEP**. Reason: removing it would
reintroduce a guessed first frame.

Mechanism: failed-preparation rollback/restoration. Files: `I`, `A`, native
transactions. Problem: a prepared but unready route must not remain visible.
Required behaviour: committed Dart state unchanged on failure. Native
requirement: native view/controller may already have been provisionally added.
Current/expected owner: native restores presentation; Dart retains committed
state. Evidence: iOS preparation rollback and Android reset tests.
Documentation: UIKit controller lifecycle; FragmentManager transactions.
Precedent: none. Tests: missing-readiness rollback. Classification: **KEEP**
for current preparation model. Reason: failure after native preparation must
restore the native projection.

Mechanism: Android temporary page-back guard. Files: `A`. Problem: an additional
back during terminal-outcome acknowledgement could remove a second Fragment.
Required behaviour: exactly one pop per accepted interaction. Native
requirement: FragmentManager's callback remains available after its first
terminal callback; another back can start while Dart acknowledgement is pending.
Current owner: Natively consumes only additional back input. Expected owner:
same under the narrowly approved amendment; FragmentManager owns first gesture.
Evidence: production negative control without guard and overlap tests.
Documentation: AndroidX OnBackPressedCallback and FragmentManager listener.
Precedent: none needed. Tests: committed/cancelled overlap and guard lifetime.
Classification: **KEEP**. Reason: removal previously produced a second pop;
this must not be generalized into transition ownership.

Mechanism: duplicate callback suppression and stale-event filtering. Files:
`T`, native transaction files, `I`, `A`. Problem: native lifecycle may report
the same terminal state or a late old event. Required behaviour: one logical
adoption/result. Native requirement: asynchronous callbacks and repeated bridge
delivery. Current/expected owner: Natively correlation around native outcomes.
Evidence: `_finished`, terminal bytes, accepted/completed identity maps.
Documentation: UIKit delegate and AndroidX listener. Precedent: none. Tests:
duplicate settlement and old epoch tests. Classification: **KEEP**, with maps
eligible for **SIMPLIFY** only after equivalent behavior is proven. Reason:
exactly-once logical adoption is observable.

Mechanism: reset/teardown ordering. Files: `M`, `I`, `A`, iOS/Android hosts.
Problem: old controllers/Fragments/back guards and their callbacks must not
affect a fresh session. Required behaviour: hot restart resets native owner and
logical state. Native requirement: Activity/UIViewController may survive host
reset. Current/expected owner: Natively host releases native owners, advances
epoch, then admits new session. Evidence: reset tests and the verified root-mount
ownership patch. Documentation: UIKit containment and AndroidX lifecycle.
Precedent: none. Tests: iOS epoch/reset, Android reset during predictive back.
Classification: **KEEP**. Reason: stale native owners otherwise overlap a new
logical session.

## Ownership conclusion and open work

Dart owns committed route order, logical lifetime, result and revision. UIKit,
FragmentManager and Material own native presentation and transient gesture
state. Natively transports deterministic commands/events and correlates terminal
outcomes; it does not mirror gesture progress into Dart. The accepted
acknowledgement/release model is retained because the existing negative control
shows an overlap window; changing it would need an ADR amendment. At audit time,
production modal/sheet paths and physical-device iOS swipe acceptance were
missing. No production code was changed during this audit.

## Post-implementation evidence and remaining gate

The subsequent implementation added UIKit full-screen modal and page-sheet
presentation, AndroidX full-screen modal Fragment presentation, and a production
Material `BottomSheetBehavior` sheet wrapper. The wrapper owns only its scrim
and outside target. Material owns sheet motion, hidden settlement, and
predictive-back visuals; the single native back callback forwards to its public
predictive-back API. The native adapters continue to correlate terminal events
with Dart's committed route identities and revisions.

The iOS isolated navigation suite passed 15 tests. Application-scene tests
also passed for public page push/pop and both overlay variants. They establish
presentation and programmatic dismissal, but do not establish a real UIKit
interactive swipe outcome. The iOS 26 content-area recognizer and the edge
recognizer are enabled on a committed detail page, yet Simulator drag automation
did not produce a verified cancellation or commit. That was a Phase 14A
exit blocker at this audit point. The previously reported physical-device swipe
failure predated the then-current recognizer change and had not been rechecked.
The paired iPhone 14 Pro Max reports iOS 26.6.1, while the installed Xcode is
26.3. Xcode could not mount a developer disk image for that device, so a
physical-device build and gesture acceptance could not run in this session.

On Android, the focused navigation unit suite passed 27 tests, including
queued and committed sheet reset. The queued-sheet test first exposed a
teardown error: reset attempted to remove a child route through the Activity's
FragmentManager. Reset now drains queued additions, dismisses sheet wrappers,
and removes only top-level page Fragments. Production runtime instrumentation
passed page predictive cancellation/commit, sheet predictive
cancellation/commit, native outside dismissal, native accessibility dismissal,
native drag dismissal, and programmatic modal and sheet push/pop on an API 36
gesture-navigation emulator. The accessibility test exposed a path where
Material reached `STATE_HIDDEN` without a prior drag/back start. The wrapper
now correlates the logical native operation at that public terminal callback;
outside and predictive regressions passed after the correction. Rotation,
focused-editor, and three-button acceptance were unverified at this
audit point for this production composition.

Ownership re-audit: the initial classifications above remain applicable. The
new sheet wrapper is needed because `BottomSheetDialog` would retain a competing
automatic back owner; the wrapper does not implement motion or a second logical
router. The reset correction fixes native FragmentManager ownership rather than
adding a replay path. No ADR ownership amendment was needed. At this audit
point, Phase 14A was not complete and Phase 14B could not begin.

The two missing overlay adapter paths are now **KEEP**: they use the accepted
native presentation owners and passed targeted production runtime checks.
Overlay dismissal correlation is **KEEP** after those checks. UIKit interactive
back was **INVESTIGATE** until genuine cancellation and commit were observed
through the public runtime path. No Phase 14A mechanism was removed solely
because it appeared complex; each retained coordination mechanism above has an
observable lifecycle or identity requirement.

## Closure reconciliation — 2 October 2026

The earlier open UIKit interactive-back observation was resolved through the
accepted ADR-0024 fallback and production public-example checks. Real edge and
content gestures now have tested cancellation and completion through the same
terminal settlement path. The iOS 17-test native navigation suite and rebuilt
public FormScreen regression passed after the final animator change; the owner
accepted the final visual behavior on both claimed iOS 26.0 simulators and the
exact physical iPhone configuration. Reduce Motion route behavior passed in the
simulator test, and the owner accepted its final visual continuity separately.

The original ownership rule remains: Dart owns committed logical navigation;
UIKit/Android own transient native presentation and interactive visuals;
Natively correlates terminal outcomes by route/transaction identity. The
production adapter did not add Dart gesture-progress ownership or a second
logical router. The [acceptance matrix](phase_14a_ios_interactive_fallback_acceptance.md)
classifies the remaining historical uncertainties and the exact Phase 14A gate.
