# Phase 14 native capability audit

Date: 2026-09-26. This is implementation evidence for accepted ADR-0023, not a
change to its requirements or a public capability admission.

## Preflight outcome: required composition checks pass; production approved

The fourteen required checks have passing disposable-probe evidence below. The
project owner subsequently cleared the capability gate and explicitly approved
production Phase 14 integration under ADR-0023. The accepted ownership boundary is
unchanged: native host scrim/outside target, public Material sheet behavior and a
single native predictive-back owner, with native IME priority.

Earlier outside-wrapper failures and probe-only approval statements below are
historical evidence. Keep their negative controls; they do not reinstate the
cleared production stop. Production acceptance still requires the actual route
protocol, both native adapters, editing integration, Router and ingress tests.

## Android candidate dependency set

The isolated Gradle resolution succeeded for these exact stable candidates:

| Dependency | Version selected by resolution |
| --- | --- |
| androidx.activity:activity | 1.10.1 |
| androidx.fragment:fragment | 1.8.9 |
| androidx.transition:transition | 1.5.1 |
| com.google.android.material:material | 1.13.0 |

The complete resolved graph is in
[android-dependency-resolution.txt](phase_14_evidence/android-dependency-resolution.txt).
Notable transitives include AppCompat 1.7.0, CoordinatorLayout, ConstraintLayout,
Lifecycle, SavedState and RecyclerView. These are native-library dependencies;
their presence does not admit those widgets as public Natively APIs. The same pins now resolve and build in the actual Flutter host through debug-only
dependencies for the runtime probe. At that probe stage, Release dependencies
remained unchanged.

The table above records the 26 September disposable-probe resolution, not the
current Counter application pin. On 8 October, the production example moved
from Fragment 1.8.9 to 1.9.1 after the mounted API 36 warm-URI/predictive-Back
cancellation passed with 1.9.1 and had failed with 1.8.9. The 1.9.1 mounted
page and Material sheet predictive checks passed separately. The native
ownership boundary in ADR-0023 is unchanged.

The installed Flutter Zero Gradle extension supplies min API 24, compile API 36
and target API 36. Confirm these values against the managed runtime used by each
generated app before implementation. Material 1.13.0's documented minimum is API
21 and its compile level is 35, compatible in principle with those bounds.
See the [Material release notes](https://github.com/material-components/material-components-android/releases/tag/1.13.0).

## Android behavior matrix

All rows use the four versions above. D = documented library capability, U =
integration not yet verified. No row is an implemented Natively capability.

| Device API | Ordinary page back | Predictive page back | Modal dismissal/back | Bottom-sheet dismissal/back | Cancel/commit and fallback |
| --- | --- | --- | --- | --- | --- |
| 24–32 | Ordinary back passed on API 24/32 native fixtures | No system predictive progress | Full-screen Fragment ordinary back passed API 24/32 | Coordinated Material ordinary back passed API 24/32; drag U | One invocation/dismissal, no fabricated progress |
| 33 | Fragment ordinary back passed (native fixture) | In-app Fragment predictive animation unavailable | Full-screen Fragment ordinary back passed | Coordinated Material ordinary back passed; drag U | Public ComponentDialog dispatcher; no fabricated progress |
| 34 | Actual Dart preparation passed | Real-runtime predictive cancel/commit passed | Full-screen Fragment real-runtime predictive cancel/commit passed | Real-runtime coordinated predictive cancel/commit passed | Focused Dart editing and logical settlement U |
| 35 | Fragment actual Dart preparation passed | Real-runtime predictive cancel/commit passed | Full-screen Fragment real-runtime predictive cancel/commit passed | Actual Dart preparation plus coordinated predictive cancel/commit passed | Gesture and three-button preparation passed; IME/input U |
| 36 | Fragment actual Dart preparation passed | Real-runtime predictive cancel/commit passed | Full-screen Fragment real-runtime predictive cancel/commit passed | Coordinated native predictive, ordinary back and accessibility passed; actual Dart preparation passed | Gesture and three-button preparation passed; native IME/focus cancellation passed; outside fails; route-local inset correction passes |
| Above 36 | Not tested | Not tested | Not tested | Not tested | No claim for future platform versions |

Android documents predictive fragment transitions for API 34+ using Fragment 1.7+
and Transition 1.5+, and provides postponed fragment transitions to await content
layout. Framework `Animation` and framework `Transition` are not interchangeable
with the supported mechanisms. See
[fragment animation guidance](https://developer.android.com/guide/fragments/animate).
Material documents automatic predictive support for modal bottom sheets. See
[Material predictive back](https://github.com/material-components/material-components-android/blob/1.13.0/docs/foundations/PredictiveBack.md).

Remaining checks before production integration: resolve the failed outside-tap gate; verify caption/IME and later Android metric changes, UIKit
input and inset-consuming content, and exact identity/transaction settlement.
Representative API 24/32/33 ordinary-back and API 34–36 actual-runtime predictive
checks are now recorded below. These do not prove a production Dart route stack.

## UIKit sheet measurement probe

Existing abstraction inspected: the application's UIKit XCTest target and public
UIViewController/UISheetPresentationController presentation APIs. No production
navigation abstraction was added. The small characterization test uses the actual
native sheet and window to test the prerequisite directly.

Command, from `example/counter/ios`:

```sh
xcodebuild test -workspace Runner.xcworkspace -scheme Runner \
  -destination 'platform=iOS Simulator,id=5E6C8532-FA74-4EF7-8410-B6DE78DCEDD4' \
  -only-testing:RunnerTests/RunnerTests/testNavigationSheetPreparationCapability \
  -resultBundlePath /private/tmp/natively-navigation-preparation.xcresult
```

Result: **1 test passed, 0 failures**, iPhone 17 Pro simulator / iOS 26.3.
This is a characterization result, not a passing navigation handshake test.
Measured output is preserved in
[ios-sheet-preparation.txt](phase_14_evidence/ios-sheet-preparation.txt).

- After loading and laying out the destination, before calling `present`, the
  sheet's real `containerView` was nil and its unattached view measured 402 × 874.
- Immediately after calling `present`, the container was still nil.
- After native presentation settled, the container existed and the destination
  measured 402 × 812. The earlier bounds were not authoritative sheet bounds.

This disproves treating `loadViewIfNeeded` plus `layoutIfNeeded` as the required
native preparation step. It does not prove that every possible public UIKit
integration is impossible. Apple's public
[containerView documentation](https://developer.apple.com/documentation/uikit/uipresentationcontroller/containerview)
places container assignment within presentation; the
[sheet API](https://developer.apple.com/documentation/uikit/uisheetpresentationcontroller)
permits configuration beforehand but does not establish a separately measured,
paused native preparation phase.

## UIKit synchronous boundary probe

The follow-up test `testNavigationSheetSynchronousDartPreparation` passed (one
 test, zero failures) on the same iPhone 17 Pro / iOS 26.3 simulator. Use the
command above with that test name and result bundle
`/private/tmp/natively-navigation-boundary-final.xcresult`.
[Captured callback order and geometry](phase_14_evidence/ios-sheet-synchronous-boundary.txt).

At `viewIsAppearing`, the actual sheet bounds were 402 × 812, safe-area bottom
34, and the window/container 402 × 874. The test redirected the existing host's
single root viewport to the sheet, causing its real synchronous FFI environment
event. That dispatch returned with commit count 1. The existing runtime-frame
event then flushed pending work through RuntimeSession and the ordinary Dart
build/layout/materialization/diff/FFI pipeline; count became 2 before the hook
returned. Assertions checked attached native identity, current bounds and the
counter's independently reasoned child geometry. No asynchronous timer, nested
flush, guessed viewport or alternative renderer supplied this preparation.

Apple documents `viewIsAppearing` after hierarchy insertion and geometry setup,
within the transaction whose changes are visible in the first presentation frame:
[WWDC23 lifecycle guidance](https://developer.apple.com/videos/play/wwdc2023/10055/).
The first observable display-link sample with a presentation layer retained the
correct content. This is callback/transaction evidence, not independent capture
of the first scanned-out frame. The fixture lends the existing single root to the
sheet; it does not implement or prove route-scoped multiplexing.

Changing to the medium detent produced 402 × 469.6667 and a third ordinary commit.
An additional top inset of 12 propagated to the host environment; no native diff
was expected because this Counter fixture does not consume SafeArea. An earlier
extended run incorrectly required another commit for that no-op and failed; the
corrected final run passed. Rotation was subsequently verified below. IME, an inset-consuming child, focused
input and multiple route roots remain unverified on UIKit.

## Android full-screen modal prerequisite

The disposable fixture is in `tool/native_navigation_probe/android`; reproduction
commands are in its [README](../../tool/native_navigation_probe/README.md).
It builds separately from the Flutter host. It uses FragmentActivity,
DialogFragment and the actual ComponentDialog, a non-floating Material theme,
MATCH_PARENT dimensions and native back ownership. There are no application back
callbacks or custom gesture animations. This prerequisite test has no Dart runtime.

Environment: Android 16 / API 36, target/compile 36, min 24, AGP 9.1.0; the exact
AndroidX/Material pins are above. Disposable Pixel 9 Pro AVD, 1280 × 2856 physical
pixels, density 3, gesture navigation; image
`system-images;android-36;google_apis_playstore_ps16k;arm64-v8a`, fingerprint
`google/sdk_gphone16k_arm64/emu64a16k:16/BE2A.250530.026.F3/13894323:user/dev-keys`.

The instrumentation characterization passed one test:
[result](phase_14_evidence/android-modal-instrumentation.txt),
[native trace](phase_14_evidence/android-modal-native-log.txt).
Real injected touchscreen edge gestures were paced by Choreographer frames.
Frame waits establish observation samples, not a readiness or layout mechanism.

- First pre-draw measured 1280 × 2856 before draw count advanced from zero.
  Insets reported status/cutout top 156, navigation bottom 72, caption and IME
  absent. This is physical edge-to-edge content, not an already inset viewport.
- At held gesture progress, content scale was 1, translation 0, and dismissal
  count 0. Visual inspection showed the OS back indicator but no predictive
  transformation of the dialog content.
- Reversing the gesture retained the dialog with zero dismissals. A subsequent
  committed gesture called Dialog `onCancel` then `onDismiss` exactly once.
  Dialog `onCancel` here means back-triggered dismissal, not gesture cancellation.

Historical screenshot names: `modal-before.png`, `modal-progress.png`,
`modal-cancelled.png` and `modal-committed.png`. These files are absent from
the repository at the 8 October completion review and cannot serve as retained
image evidence. The recorded observations above and native trace remain;
the original screenshots were sampled observations rather than a recording of
every trajectory.

The pinned Activity 1.10.1 source was inspected from the official
[source archive](https://dl.google.com/dl/android/maven2/androidx/activity/activity/1.10.1/activity-1.10.1-sources.jar)
(SHA-256 `3764981c7fdc58dd1a4e1321eebafb31b052768ee85096592eb29620a67b89d3`).
ComponentDialog supplies a dispatcher with ordinary back fallback, not a dialog
predictive visual effect. OnBackPressedDispatcher selects the last enabled
callback for start/progress/cancel and registers at DEFAULT priority. Installing
such a callback merely to observe would take ownership rather than passively
observe the dialog's existing owner. Android also warns about callback ownership
and system animations in its
[predictive-back guidance](https://developer.android.com/guide/navigation/custom-back/predictive-back-gesture).
This result is limited to the tested platform/library combination; it is not a
claim that every possible public implementation on every Android version is impossible.

## Gate disposition and back ownership

| Required gate | Evidence / disposition |
| --- | --- |
| Narrow lifecycle handshake clarification | ADR-0023 amended within user-authorized scope; native lifecycle may start before metrics, visibility waits for content on successful preparation. Failed push preparation follows [accepted Option C (2026-10-13)](../adr/0023-native-navigation-and-routing.md#accepted-correction-current-generation-readiness-and-recovery--2026-10-13): a failed destination may be briefly visible before observed recovery. |
| iOS measured → ordinary Dart commit before hook return | Passed scoped single-root lifecycle/transaction probe; full route integration U; no independent scanout capture claimed |
| iOS later metrics | Detent relayout passed; inset environment/no-op verified; IME/input U |
| Android Fragment postponed entry and real Dart preparation | Passed API 35/36, gesture and three-button, actual Counter Dart pipeline |
| Fragment predictive start/progress/cancel/commit API 34+ | Real-runtime page/modal probes passed API 34/35/36; focused editing and logical settlement U |
| Older API ordinary fallback | Native Fragment and coordinated Material passed on API 24, 32 and 33 |
| Material pre-draw gate, real Dart preparation and predictive ownership | Combined runtime cancel/commit probe passed API 35/36; route protocol U |
| Full-screen modal | DialogFragment rejected and superseded by approved Fragment; native API 36 predictive probe passed |
| API 35/36 edge-to-edge | Fragment/sheet real Dart preparation and physical insets passed in gesture/three-button; caption/IME route metrics and Android later rotation U |
| Production route identities and settlement | U; no production implementation started |

The intended ownership remains IME/platform first when applicable, then the active
native terminal overlay, then page navigation, then system fallback. The coordinated sheet owns one DEFAULT-priority window callback, with the stock
automatic listener disabled. Its native IME-priority test passed on API 36. Full
route-local focus and editing integration still require tests. Production events must carry the accepted epoch, route lifetime,
presentation and transaction identities; start must not commit the logical stack,
cancel must retain it, and native completion must settle it once without issuing a
second pop. This report does not claim those protocol checks have been implemented.

## Historical architectural decision and approved resolution

The failed invariant is a genuine native predictive visual for the selected generic
full-screen DialogFragment mechanism. Callback availability and ordinary dismissal
alone do not meet it. Native alternatives worth evaluating under an explicitly
approved ADR change are:

- Fragment-owned full-screen presentation with AndroidX seekable transitions:
  potentially reuses the page mechanism, but changes the selected modal containment
  and needs topology, input and lifecycle review.
- A dedicated Activity using native cross-activity prediction: changes containment,
  bootstrap and lifecycle ownership. Android documents native cross-activity
  animations in its [animation guidance](https://developer.android.com/guide/navigation/custom-back/support-animations).
- Material modal bottom sheet, if sheet semantics are acceptable: documented native
  predictive behavior, but not an interchangeable generic full-screen modal.

The project owner subsequently selected the full-screen AndroidX Fragment option.
ADR-0023 is amended accordingly. Retaining only ordinary Dialog dismissal is not
authorized. Production remains gated on the replacement probe and all other
unverified capabilities.

Existing abstractions inspected: UIKit XCTest target, NativelyIosHost environment
updates, NativeCallable FFI event bridge, RuntimeSession pending flush,
NativelyEngine ordinary pipeline, Android counter scaffold, FragmentActivity,
DialogFragment/ComponentDialog and OnBackPressedDispatcher.

Reason a new abstraction is necessary: only disposable lifecycle/instrumentation
helpers were added to expose public native preparation and gesture observations;
no existing fixture exercised those boundaries. No production abstraction was added.

Flutter API verified: no new Flutter-like API added or admitted by this preflight.
Flutter baseline: 3.47.2 / Dart 3.13.2 (pinned compatibility baseline).
Intentional deviations: none introduced; runtime tests are not Flutter conformance.
Deferred work: all U gates and production implementation. Not admitted: no new
public navigation capability; proposed alternative mechanisms remain unapproved.

## Follow-up after approved Fragment modal amendment

Same API 36 emulator, target SDK and pinned dependencies as above. Build commands
remain those in the probe README. Run each test with:

```sh
adb shell am instrument -w -r -e class 'com.natively.probe.ModalCapabilityTest#realFragmentModalPredictiveBack' com.natively.probe.test/androidx.test.runner.AndroidJUnitRunner
adb shell am instrument -w -r -e class 'com.natively.probe.ModalCapabilityTest#realMaterialSheetBackObservation' com.natively.probe.test/androidx.test.runner.AndroidJUnitRunner
```

Both characterization tests passed, one test each. This does not pass the complete
preflight. They intentionally isolate native prerequisites without a Dart runtime.

### Fragment replacement: native prerequisite passed

The existing probe activity now adds a real full-screen Fragment with AndroidX
Transition `Slide(Gravity.BOTTOM)`, postpones entry, and releases it at measured
pre-draw. The blue presenter surface remains underneath. FragmentManager alone
owns back; an OnBackStackChangedListener observes events. Real edge gestures
produced start/progress/cancel and separately start/progress/commit. Cancellation
retained the identical Fragment view and one final native back-stack entry; commit
removed that entry once. No test code called pop during adoption. At held progress,
AndroidX translated the modal 733.1669 pixels down, visibly revealing the presenter.

Evidence: [test result](phase_14_evidence/android-fragment-instrumentation.txt),
[callback/metrics trace](phase_14_evidence/android-fragment-native-log.txt).
The historical progress screenshot `fragment-progress.png` is absent from the
repository at the 8 October completion review; no retained image proof is claimed.

The log label `fragment-settled` is merely an OnBackStackChanged callback snapshot,
**not** proof of native visual settlement. The cancellation trace briefly reports
count 2 inside that callback before the final asserted count 1. Production must
correlate outcomes and native transition completion, not blindly adopt intermediate
callback counts. These observations do not prove the Dart protocol, focused input,
real Dart preparation or base-page Fragment identity preservation. Those gates
remain U. The pinned Fragment callbacks are documented in the
[FragmentManager listener API](https://developer.android.com/reference/androidx/fragment/app/FragmentManager.OnBackStackChangedListener).

### Material sheet: native visual works, passive interaction protocol blocked

A genuine BottomSheetDialogFragment with its unmodified behavior/back owner was
shown. The fixture content has a 900-pixel minimum height as a test input, never as
an inferred route viewport. Actual bounds/insets were read at pre-draw. A public
BottomSheetCallback was registered before gestures; no back callback was installed.

At held native predictive progress, the sheet scale was 0.8988862, while callback
counts were state=0 and slide=0. After reversing/cancelling, both counts remained
zero and the same dialog was still showing, with no dismissal. A second gesture
committed: state 5 (hidden), then one dismissal. Thus the native animation works,
but the tested public observer cannot announce interaction start or cancellation.

Evidence: [test result](phase_14_evidence/android-sheet-instrumentation.txt),
[callback/metrics trace](phase_14_evidence/android-sheet-native-log.txt).

Public API inspection supports this distinction:
[BottomSheetCallback](https://developer.android.com/reference/com/google/android/material/bottomsheet/BottomSheetBehavior.BottomSheetCallback)
exposes state/slide observation, not predictive start/cancel.
The pinned [BottomSheetBehavior source](https://raw.githubusercontent.com/material-components/material-components-android/1.13.0/lib/java/com/google/android/material/bottomsheet/BottomSheetBehavior.java)
forwards predictive progress/cancel to its animation helper without those callbacks.
The dialog privately creates its behavior/back orchestrator; no public behavior
injection or predictive observer hook was found in its pinned API. Its orchestrator
registers DEFAULT priority on the dialog window dispatcher. The
[orchestrator source](https://raw.githubusercontent.com/material-components/material-components-android/1.13.0/lib/java/com/google/android/material/motion/MaterialBackOrchestrator.java)
is library-restricted, not a Natively integration API.

**Failed invariant:** native interaction start must reserve the transaction slot,
and cancellation must release it without changing committed state, while retaining
Material as the sole back owner. Final dismissal observation alone cannot enforce
serialization against programmatic operations during an unobserved gesture.
Transform polling would infer lifecycle from pixels; a competing dispatcher
callback would replace Material ownership. Neither is accepted evidence.

This is a bounded finding for Material 1.13.0's stock dialog observer path, not a
claim that no future/public extension can ever work. A verified public passive
observer extension (for example an upstream library capability) would preserve the
ADR. Otherwise a narrowly reviewed change to sheet integration/back ownership or
interaction protocol is needed. No such change is selected here, and no internal
resource override, reflection, custom predictive animation or weakened test was added.

Current gate changes: Android API 36 Fragment-modal native predictive observation
passes; its real Dart/first-frame/input integration remains U. Material native
predictive visual/cancel retention/one dismissal passes; start/cancel observation
for the required protocol fails. Android page Dart preparation, API 24–35 coverage,
API 35/36 gesture/three-button/IME matrix, and remaining iOS metric/input checks
remain U. Production has not begun.

Existing abstractions inspected: existing ProbeActivity, gesture instrumentation,
FragmentManager listener, AndroidX Slide, Material BottomSheetDialogFragment,
BottomSheetBehavior callback and private orchestrator source.
Reason new abstractions are necessary: two disposable Fragment subclasses expose
the selected native containers; existing gesture/screenshot helpers are reused.
No new framework/public Flutter API or production dependency was introduced.

## Approved single-owner Material callback: API 36 native probe passed

`realCoordinatedMaterialSheetBack` passed (one test, zero failures), on the same
API 36 emulator and library pins. It uses `setCancelable(false)` before showing
the fragment/dialog to keep the stock automatic listener disabled, then
`getBehavior().setHideable(true)` to retain native drag hiding. One native callback
is registered on the dialog window at DEFAULT priority, and unregistered on stop.
Each start/progress/cancel/invoke forwards directly to the corresponding public
BottomSheetBehavior API. No reflection, private APIs, polling or transform-driven
coordination is used. Scale logging is diagnostic only, never an input to behavior.

Two real gestures yielded two starts, progress callbacks, one cancellation and one
invocation. Cancellation retained the sheet. Invocation was followed by Material's
hidden state and one dismissal; it was not treated as immediate settlement.
Material produced the same predictive visual scale as its automatic owner.

Evidence: [test](phase_14_evidence/android-coordinated-sheet-instrumentation.txt),
[trace](phase_14_evidence/android-coordinated-sheet-native-log.txt). Run the existing
instrumentation command with method `realCoordinatedMaterialSheetBack`.

The earlier passive-observer blocker is resolved by the explicitly approved owner
change. This native-only fixture does not prove the Dart identity protocol, IME
priority, outside dismissal, accessibility or old-platform fallback. Disabling
cancelability affects those semantics, so they remain explicit integration checks;
no public capability is admitted by this result.

## Android ordinary Dart pipeline preparation: API 36 passed scoped probes

The counter app's debug-only NavigationRuntimeProbeActivity borrows the existing
booted host/root and real Dart Counter. It does not start another engine, create a
second logical root or render route children natively. Debug-only dependencies use
the audited pins; their resolution and the real app debug build succeeded.

`NavigationRuntimeProbeTest.sheetPreparationUsesOrdinaryDartPipeline` and
`fragmentPreparationUsesOrdinaryDartPipeline` both passed (two tests, no failures).
The measured pre-draw publishes actual insets/environment through existing JNI/FFI,
returns from dispatch, invokes the existing runtime-frame pending flush, and checks
actual native root bounds and the independent 200 × 50 logical-pixel button size.
Reparenting/layout requests cancel the draw and force another measured readiness
check. No timers or guessed viewport release entry.

The sheet changed from 1280 × 2856 on first pre-draw to 1280 × 2784 on the next;
normal Dart relayout updated the root before the third pre-draw permitted content
drawing. The Fragment remained 1280 × 2856 and released postponed entry after the
second pre-draw. First content-draw callbacks verified readiness. This is lifecycle
and native-content evidence, not independent compositor scanout capture.

[test results](phase_14_evidence/android-runtime-preparation-instrumentation.txt),
[trace](phase_14_evidence/android-runtime-preparation-log.txt).

Build/run from repository root:

```sh
example/counter/android/gradlew -p example/counter/android app:assembleDebug app:assembleDebugAndroidTest
adb install -r example/counter/build/app/outputs/apk/debug/app-debug.apk
adb install -r example/counter/build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk
adb shell am instrument -w -r -e class com.natively.android.NavigationRuntimeProbeTest com.natively.counter.test/androidx.test.runner.AndroidJUnitRunner
```

The debug harness extends existing MainActivity boot, shared host, NativelyViewGroup
and runtime-frame dispatch. Its extra Activity only supplies test presentation
containers; route multiplexing, transaction identities and focused-editor
integration remain unimplemented. No release framework/dependency change is made.

## API 35/36 runtime and dismissal follow-up

API 35 image: `google/sdk_gphone64_arm64/emu64a:15/AE3A.240806.043/12960925:userdebug/dev-keys`.
Both real-Dart preparation tests passed in gesture and three-button modes on API
35 and API 36. Physical navigation insets differed by navigation mode; the probe
used the measured values, never a fixed viewport correction. Evidence:
[API 35 gesture](phase_14_evidence/android-runtime-api35-gesture-instrumentation.txt),
[API 35 three-button](phase_14_evidence/android-runtime-api35-threebutton-instrumentation.txt),
[API 36 three-button](phase_14_evidence/android-runtime-api36-threebutton-instrumentation.txt).
Corresponding `-log.txt` files record WindowInsets and measured dimensions.

The debug runtime Sheet now uses the approved single native callback after
`isCancelable = false`, restoring only public behavior hideability. Its actual
Dart preparation, predictive cancellation with native root/button identity
retention, and subsequent single dismissal passed together: **3 tests, 0 failures
on each API**. The debug Activity explicitly opts into predictive callbacks.
[API 35 combined results](phase_14_evidence/android-runtime-coordinated-api35-instrumentation.txt),
[API 36 combined results](phase_14_evidence/android-runtime-coordinated-api36-instrumentation.txt).
This still borrows the Counter's single root and does not prove a Dart route stack
or production identity/transaction protocol. Its predictive test requires gesture
mode; select only the two preparation methods for three-button reruns.

Additional API 36 native-only tests passed:

- Ordinary key back and accessibility ACTION_DISMISS: **2 tests, 0 failures**.
  [Results](phase_14_evidence/android-coordinated-sheet-ordinary-accessibility.txt).
  An initial assertion that button back must never deliver start was incorrect:
  Android 16 synthesized one start. The corrected test allows the platform's
  optional start while requiring exactly one invocation and dismissal.
- IME priority and native drag dismissal: **2 tests, 0 failures**.
  [Results](phase_14_evidence/android-coordinated-sheet-ime-drag.txt).
  A real EditText/IME consumed the first key back, preserved focus and selection
  (2, 5), and did not invoke sheet back. The second back dismissed once. A real
  touch drag independently dismissed once without invoking the back callback.

The subsequent sections update the then-open API 24–34 and focused-input checks.
Outside dismissal and route-local inset failures are recorded in the final section.
No production public navigation surface is admitted.

Existing abstractions inspected: debug runtime probe, shared native host/root,
ordinary event/flush pipeline, native-only Sheet fixture, platform back dispatcher,
Material behavior and native EditText. The existing fixtures were extended; no
new production abstraction, renderer or public Flutter API was introduced.

## Extended real-runtime predictive and UIKit rotation evidence

The counter runtime suite now also runs
`preparedPagePredictiveCancellationAndCommit` and
`preparedModalPredictiveCancellationAndCommit`. AndroidX Slide uses END for pages
and BOTTOM for the approved full-screen Fragment modal. Real gestures produce
start/progress/cancel, retain the Fragment view and Dart-created root/button native
identities with the back stack unchanged, then commit once with one stack removal.
No test requests a second pop. **5 tests passed, 0 failures on each API 35/36**:
[API 35](phase_14_evidence/android-runtime-fragments-api35-instrumentation.txt),
[API 36](phase_14_evidence/android-runtime-fragments-api36-instrumentation.txt).
Native identities are verified; a production Dart route lifetime/result protocol
is not implemented by this single-root fixture.

UIKit's existing synchronous preparation test now requests landscape and restores
portrait through public UIWindowScene geometry APIs. It passed on iOS 26.3
(**1 test, 0 failures**), with the usual initial preparation and medium-detent
checks retained. Rotation changed 402 × 469.6667 to 874 × 402 and produced the
fourth ordinary commit. Safe insets were top 12, left/right 62, bottom 20; retained
content matched the new geometry. [Trace](phase_14_evidence/ios-sheet-rotation-boundary.txt).
Result bundle: `/private/tmp/natively-navigation-rotation2.xcresult`. The first
build exposed the iOS 16 availability requirement of the scene request; the test
now explicitly guards that API. No private orientation setter is used.

## API 33 ordinary-back fallback

`coordinatedSheetOrdinaryBack` and `fragmentModalOrdinaryBack` passed: **2 tests,
0 failures**. [Results](phase_14_evidence/android-api33-ordinary-back.txt).
For API <34 the disposable Sheet registers one public OnBackPressedCallback on
ComponentDialog's dispatcher, forwarding invocation to public Material
`handleBackInvoked`. It does not fabricate start/progress/cancel. Registration is
removed on stop; the stock Material listener remains disabled. FragmentManager
owns Fragment back. These are native prerequisite checks, not a Dart result proof.

## API 34 runtime boundary

All five NavigationRuntimeProbeTest cases passed on API 34: **5 tests, 0 failures**.
[Results](phase_14_evidence/android-runtime-api34-instrumentation.txt). This verifies
ordinary Dart preparation plus real predictive cancel/commit for page, full-screen
Fragment modal and coordinated Material sheet on the first API level supporting
in-app Fragment predictive progress. The same single-root and logical-protocol
limitations apply as on API 35/36.

The API 36 native IME test was extended to perform a real predictive cancellation
after IME dismissal, before the final sheet back. It passed (**1 test, 0 failures**):
the same EditText kept focus and selection (2, 5), with one cancel and no dismissal
until the final back. [Results](phase_14_evidence/android-coordinated-sheet-focused-cancel.txt).
This is native editor evidence; Natively's Dart controller/composing adoption
pipeline remains a separate integration gate.

Exact additional images:
- API 33: `google/sdk_gphone64_arm64/emu64a:13/TE1A.240213.009/12342917:userdebug/dev-keys`.
- API 34: `google/sdk_gphone64_arm64/emu64a:14/UE1A.230829.050/12077443:userdebug/dev-keys`.

## Minimum and pre-predictive Android fallback

The same `coordinatedSheetOrdinaryBack` and `fragmentModalOrdinaryBack` tests also
passed on API 24 and API 32: **2 tests, 0 failures on each**.
[API 24 results](phase_14_evidence/android-api24-ordinary-back.txt),
[API 32 results](phase_14_evidence/android-api32-ordinary-back.txt).
These use the same pinned dependencies and public ComponentDialog ordinary
callback described above; no predictive events are synthesized.

## Current failing gates: outside dismissal and route-local insets

Both checks use the same API 36 Pixel 9 Pro image, target SDK 36, density 3 and
gesture navigation recorded above. They preserve the approved predictive-back
ownership; no second callback or replacement animation was introduced.

### Outside dismissal: stock passes, coordinated fails

`stockSheetOutsideDismisses` passes and `coordinatedSheetOutsideDismisses` fails:
**2 tests run, 1 failure**. Both inject an actual touchscreen tap in the measured
area above the sheet and below the status bar. The stock sheet reports one
dismissal; the coordinated sheet reports zero. Both report zero host back
invocations. [Result](phase_14_evidence/android-coordinated-sheet-outside.txt),
[measured trace](phase_14_evidence/android-sheet-outside-inset-trace.txt).

The failed invariant is preserving admitted native outside dismissal while keeping
stock automatic back disabled. In Material 1.13.0, public `setCancelable(false)`
disables stock back, but also gates off its outside-click dismissal. Restoring
public behavior hideability restores drag dismissal, not that click handler.
`setCanceledOnTouchOutside(true)` makes the dialog cancelable again; it is not a
supported independent switch for stock back ownership. The pinned public dialog
surface exposes no separate stock-back-listener disable API. See the official
[BottomSheetDialog source](https://github.com/material-components/material-components-android/blob/1.13.0/lib/java/com/google/android/material/bottomsheet/BottomSheetDialog.java).
No private orchestrator, private resource ID, reflection or lifecycle-order trick
was used to bypass this coupling.

The approved predictive forwarding arrangement itself works. Its current public
cancelability integration does not preserve all dismissal semantics. Production
must not silently drop outside dismissal. A remedy must establish a supported
public integration preserving it; broadening Natively's interaction ownership
beyond back would need a separate, narrow decision. No such amendment is assumed
or applied here, and the accepted sheet presentation mechanism is unchanged.

Reproduce with the native fixture build/install commands above, then:

```sh
adb -s emulator-5554 shell am instrument -w -r \
  -e class 'com.natively.probe.ModalCapabilityTest#stockSheetOutsideDismisses,com.natively.probe.ModalCapabilityTest#coordinatedSheetOutsideDismisses' \
  com.natively.probe.test/androidx.test.runner.AndroidJUnitRunner
```

### Route-local insets: the borrowed host still reports window padding

The separate runtime input entrypoint reuses the existing Phase 13 Counter input
acceptance surface, including SafeArea and real Natively editors. Its expanded
sheet test compares physical content/window edges against system-bar geometry,
independently of the host environment calculation. Content ends at y=2784; the
window ends at y=2856; navigation-bar height is 72. Thus the content has no bottom
system-bar overlap, but the host reports 72 physical pixels (24 logical) of bottom
view padding. This violates the no-double-padding route-metrics gate.

The failed test remains an assertion, not a blessed characterization. An earlier
attempt applied the overlap oracle to a collapsed sheet extending below the
window and incorrectly counted off-screen clipping as an inset (648 pixels).
The current test first expands using public Material state and asserts that the
whole viewport lies within the window, removing that ambiguity.

This is an integration defect in lending a full-window host to a sheet, not proof
that Android lacks sufficient public geometry. ADR-0023 already requires correct
route-local metrics, so fixing that mapping needs no architectural amendment.
The current preparation passes prove ordinary Dart materialization of measured
bounds; they must not be read as proof of correct inherited sheet insets.

The final paired run reports **2 tests, 1 failure**: editing passes and insets fail.
[Results](phase_14_evidence/android-runtime-input-insets.txt).
The independent Dart editing check retains the same real editor, text, focus and
selection (2, 5) after IME dismissal and predictive cancellation, with no sheet
invocation for IME back. This does not yet prove composing/autofill adoption or
route lifetime/result settlement.

Build the alternate debug entrypoint and select only its two tests:

```sh
example/counter/android/gradlew -p example/counter/android app:assembleDebug app:assembleDebugAndroidTest -Ptarget=lib/navigation_input_acceptance_main.dart
adb -s emulator-5554 install -r example/counter/build/app/outputs/apk/debug/app-debug.apk
adb -s emulator-5554 install -r example/counter/build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk
adb -s emulator-5554 shell am instrument -w -r -e navigationInput true \
  -e class 'com.natively.android.NavigationRuntimeProbeTest#expandedSheetInsetsAreRouteLocal,com.natively.android.NavigationRuntimeProbeTest#preparedSheetRetainsDartBackedEditing' \
  com.natively.counter.test/androidx.test.runner.AndroidJUnitRunner
```

Rebuild with `-Ptarget=lib/main.dart` to restore the ordinary Counter fixture.
The input tests skip unless explicitly enabled; the five Counter tests require
the default entrypoint. These fixtures add no public navigation API.

Existing abstractions inspected:
- BottomSheetDialogFragment, BottomSheetDialog and public BottomSheetBehavior.
- Existing native and real-runtime navigation probes and NativelyAndroidHost's
  environment sampling/root reassignment.
- Existing Counter input acceptance surface, SafeArea and NativelyEditText.

Reason a new abstraction is necessary:
- None for these checks: the existing probes and input surface are extended.
  The alternate Dart entrypoint only selects the existing input fixture.

Ownership of these changes: example debug/instrumentation and disposable native
probe modules plus architecture/task documentation. Production framework modules
remain unchanged. The preflight stop condition applies to the observed failures.
Other unverified work includes caption/IME metric combinations, UIKit focused
input/SafeArea, and the captured transaction/route/presentation protocol.

Flutter API verified: existing Phase 14 declaration inventory; no new Flutter-like
API added by these checks.
Flutter baseline: 3.47.2 / Dart 3.13.2, commit
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations: none newly admitted. Native presentation mappings remain
those explicitly accepted in ADR-0023. Deferred later subsystems remain in the API
audit; unverified navigation APIs are not admitted, and Phase 15 has not begun.

## Follow-up: route-local correction and outside-composition investigation

The latest task isolates exactly two active sheet gates. Earlier failed results
above are retained as regression evidence; they are superseded for insets by the
correction and passing results here. Production navigation remains blocked by
outside dismissal.

### Route-local insets

Root cause: `NativelyAndroidHost.sampleEnvironment` converted window insets to
logical units without intersecting their window-edge regions with the root's
actual native viewport. Native parent positioning/padding was therefore ignored.

The existing Android host now intersects each system/cutout, IME and gesture edge
region with the viewport using measured window/root bounds and public
`getLocationInWindow`. Each overlap is bounded by both regions; disjoint regions
produce zero. Horizontal regions also require vertical intersection and vice
versa. Effective padding is recomputed after mapping. The legacy extraction path
uses the same geometric mapping. There is no sheet branch, fixed bar size, native
repositioning, new layout engine, ABI change or new production abstraction.

`NativelyViewGroup` now publishes position-only layout changes and supplies root
window insets rather than potentially ancestor-consumed inset objects. The debug
sheet fixture also publishes settled expanded/collapsed geometry through its
public Material state callback, followed by the existing ordinary runtime flush.
It neither samples predictive transforms nor animates Dart progress.

Measured API 36 results, same emulator/SDK/dependency pins as above:

- Gesture mode: window bottom 2856, navigation bar 72, route bottom 2784;
  corrected reported bottom inset **0**. Input fixture **2 passed, 0 failed**:
  expanded route-local inset gate and Dart-backed editor retention.
  [Results](phase_14_evidence/android-route-local-input-gesture.txt).
- Three-button mode: window bottom 2856, navigation bar 144, route bottom 2712;
  corrected reported bottom inset **0**. **1 passed, 0 failed**.
  [Results](phase_14_evidence/android-route-local-threebutton.txt).
- Default Counter runtime suite: **6 passed, 0 failed, 2 intentionally skipped**
  (input-entrypoint tests), although AndroidJUnitRunner summarizes `OK (8 tests)`.
  Covers both preparation tests, page/modal/sheet predictive cancel/commit and
  a four-edge synthetic inset test in real portrait/landscape windows.
  [Results](phase_14_evidence/android-route-local-counter-regression.txt).
- Existing host/density unit suites: **68 passed, 0 failed, 0 skipped**.
  [Results](phase_14_evidence/android-route-local-unit-results.txt).

A final isolated run explicitly asserted portrait versus landscape physical window
shape: **1 passed, 0 failed**.
[Rotation result](phase_14_evidence/android-route-local-rotation-final.txt).

[Corrected measured trace](phase_14_evidence/android-route-local-corrected-trace.txt).
The four-edge oracle uses independently specified physical regions
(100/200/300/400 pixels) and known viewport margins (10/20/30/40), expecting
90/180/270/360 overlap. A viewport wholly inside those regions' inner boundaries
expects zero system padding. A separate 500-pixel IME region expects 460 then
100 pixels of overlap. This proves partial and excluded geometry, not just zero
bottom padding for sheets. No public navigation capability is admitted by it.

Reproduce input runs using the alternate-entrypoint commands above. For the
Counter suite use `-Ptarget=lib/main.dart`, install both APKs and select the entire
`com.natively.android.NavigationRuntimeProbeTest` class without `navigationInput`.
Select `viewportInsetsIntersectAllEdgesAfterRotation` to isolate the four-edge
rotation check. Unit command:

```sh
example/counter/android/gradlew -p example/counter/android app:testDebugUnitTest \
  --tests com.natively.android.NativelyAndroidHostTest \
  --tests com.natively.android.NativelyDensityTest
```

### Outside dismissal: no integration found within current ownership

Reinspected pinned 1.13.0 `BottomSheetDialog`, `BottomSheetDialogFragment`,
`BottomSheetBehavior`, the published bottom-sheet guide and compiled public
Dialog API. [Public API inventory](phase_14_evidence/material-1.13.0-public-dialog-api.txt).
The stock dialog uses the same cancelability setting for automatic back and
outside-click eligibility; listener updating is private. Its public outside-touch
setter is not a back-only switch. Fragment customization still creates the same
coupled dialog. Source evidence:
[dialog](https://github.com/material-components/material-components-android/blob/1.13.0/lib/java/com/google/android/material/bottomsheet/BottomSheetDialog.java),
[fragment](https://github.com/material-components/material-components-android/blob/1.13.0/lib/java/com/google/android/material/bottomsheet/BottomSheetDialogFragment.java).

Public composition of a CoordinatorLayout child with BottomSheetBehavior is
supported. It supplies native drag, state callbacks, accessibility actions and
predictive handling, but does not itself supply a modal scrim/outside-click
controller. Building that modal composition would assign additional ownership to
Natively. See the pinned [composition guide](https://github.com/material-components/material-components-android/blob/1.13.0/docs/components/BottomSheet.md)
and [behavior source](https://github.com/material-components/material-components-android/blob/1.13.0/lib/java/com/google/android/material/bottomsheet/BottomSheetBehavior.java).
A generic dialog's window-outside cancellation is not evidence for tapping outside
a moving sheet within a full-window CoordinatorLayout; that area remains inside
the dialog window.

Potential narrow amendment, **not applied or implemented**:

| Concern | Proposed owner in a public custom-dialog composition |
| --- | --- |
| Modal scrim | Natively native host, using public Android views/window APIs |
| Outside taps | Natively native host's native click target, requesting Material `STATE_HIDDEN` |
| Drag/hide animation | Material BottomSheetBehavior |
| Accessibility dismissal | Material behavior actions; host adopts hidden settlement |
| Back | One Natively native callback at default priority, removed with ownership loss |
| Predictive visuals | Material's existing public start/update/cancel/invoke APIs |
| IME | Native IME priority; must be re-proven in the composed dialog |
| Final dismissal | Host adopts Material hidden settlement and dialog lifecycle exactly once |

This would expand the approved ownership of **back** to **modal scrim/outside
interaction**, and replace reliance on the stock dialog wrapper with explicit
public composition. It requires owner approval of a narrow ADR-0023 amendment
before a disposable probe. All required dismissal/cancel/IME/identity checks would
then have to pass; the proposal is not runtime evidence.

The alternative is to retain the current architecture and await/select a reviewed
Material public API that independently disables stock back while preserving its
modal controller. No such API was found in the pinned version. Re-enabling stock
back, dropping outside dismissal, or relying on setter order is not an accepted
option. The existing paired outside probe remains **1 pass, 1 failure**; it was
not replaced or weakened. No custom scrim/outside probe was added without approval.

Existing abstractions inspected: existing Android environment sampler and view
lifecycle, both existing preflight fixtures, Counter input fixture, and the public
Material components listed above. Reason a new abstraction is necessary: none for
the implemented metric correction. Native host owns environment mapping; debug
fixtures own capability verification. No Navigator/Router/route implementation,
public API, new dependency or ADR ownership change was introduced.

Flutter API verified: no Flutter-like public surface changed; existing Phase 14
inventory retained. Flutter baseline: 3.47.2 / Dart 3.13.2. Intentional deviations:
none newly admitted. Deferred subsystems remain unchanged; navigation remains
not admitted. **The production stop condition is not cleared.**

## Approved native composition probe (2026-09-26)

The project owner explicitly approved native scrim/outside-target ownership for
this disposable experiment. ADR-0023 now records that narrow amendment. This
supersedes the **approval status** of the preceding proposal, not its historical
stock-wrapper failure evidence. Production integration is still not authorized.

### Public composition and ownership

`tool/native_navigation_probe/shared/com/natively/probe/ComposedSheet.java` is
compiled into the isolated native probe and the Counter **debug** source set only.
It uses AndroidX `DialogFragment`/`ComponentDialog`, an ordinary full-window modal
window, a native scrim `View`, `CoordinatorLayout.LayoutParams.setBehavior`, and
Material 1.13.0 `BottomSheetBehavior`. No `BottomSheetDialog` is constructed.
The native dialog is non-cancelable; its outside target calls only public
`setState(STATE_HIDDEN)`. Material installs the sheet's accessibility dismissal
action and owns its dragging, layout, settling and predictive visuals.

One `BottomSheetCallback.onStateChanged(STATE_HIDDEN)` handler guards the terminal
settlement and dismisses the fixture. Outside, accessibility, drag and back all
reach this same handler. The scrim does not call dialog cancellation/dismissal.
No route protocol is introduced by this probe; its terminal counter stands for
one future host acknowledgement, not proof of a production Dart route result.

API 34+ registers one window `OnBackAnimationCallback` at `PRIORITY_DEFAULT`,
forwarding directly to the four public Material predictive methods. API 24–33
registers one AndroidX ordinary callback, invoking public `handleBackInvoked`.
These branches are mutually exclusive, unregister on stop, and the stock Material
automatic listener cannot exist because its wrapper is absent. No overlay-priority
callback intercepts IME back. Activity/Fragment dispatch in the underlying window
is not a second callback on the modal window. Tests assert one registration and
one unregistration and observe one invocation/settlement for physical back.

The scrim has a native accessibility description/click target. The sheet is a
clickable native container with an accessibility pane title. Tests inspect the
active accessibility window, verify it is the dialog rather than the underlying
activity, and verify that an outside click never reaches the underlying click
target. They invoke Material's exposed `ACTION_DISMISS`, not a host replacement.
This is instrumentation-level modal/accessibility evidence, not a manual TalkBack
usability review or a production styling/accessibility admission.

Public references:
- [Pinned Material composition guide](https://github.com/material-components/material-components-android/blob/1.13.0/docs/components/BottomSheet.md)
- [Pinned BottomSheetBehavior source](https://github.com/material-components/material-components-android/blob/1.13.0/lib/java/com/google/android/material/bottomsheet/BottomSheetBehavior.java)
- [Pinned stock dialog source](https://github.com/material-components/material-components-android/blob/1.13.0/lib/java/com/google/android/material/bottomsheet/BottomSheetDialog.java)

### Required checks and evidence

| # | Requirement | Observation |
| --- | --- | --- |
| 1 | Outside requests hidden, once | Real outside touch; one outside request, terminal settlement and dismissal |
| 2 | No premature teardown | Dialog and sheet remain attached with zero settlements during Material `STATE_SETTLING`; dismissal observes `STATE_HIDDEN` |
| 3 | Native drag once | Injected touchscreen drag; one hidden settlement, zero back invocations |
| 4 | Accessibility dismissal | Material's public node exposes `ACTION_DISMISS`; action settles once |
| 5 | Material predictive behavior | Actual system edge gesture delivers start/progress/cancel/invoke; fixture directly delegates to Material with no motion implementation |
| 6 | Cancel keeps identity | Same dialog, sheet and editor instances; no settlement |
| 7 | Commit once | Real committed edge gesture produces one invocation and one terminal settlement |
| 8 | IME priority | Visible native IME consumes first back; host invocation remains zero; subsequent predictive gesture reaches sheet |
| 9 | Single callback | Mutually exclusive one-callback registration, no stock wrapper, one unregistration; direct public delegation |
| 10 | Modal scrim/accessibility | Active accessibility window is dialog; underlying click count stays zero; native dismiss target exposed |
| 11 | Inside taps retained | Real inside-sheet tap produces zero outside requests/dismissals |
| 12 | Route-local insets | Actual Dart host viewport/window/bar intersection agrees with reported bottom inset in portrait/landscape, both navigation modes |
| 13 | Dart editor cancellation | Actual `NativelyEditText` from Dart retains identity, focus, text and selection 2–5 after IME-first back and predictive cancel |
| 14 | Rotation/navigation modes | Real rotated windows and ordinary back; API 36 gesture and three-button dismissal suites; Dart inset checks in both orientations/modes |

The composition has no custom sheet motion, predictive transform, drag handling,
reflection, private API/resource, copied Material internal implementation,
setter-order trick, polling-based animation or Dart scrim handling. Frame waits in
instrumentation allow real native animations to finish; they do not drive them.
The scrim is a static fixture surface, not a reproduction of Material animation.

### Runtime results

- API 24: **4/4** native composition tests passed — [output](phase_14_evidence/android-composition-api24.txt).
- API 32: **4/4** passed — [output](phase_14_evidence/android-composition-api32.txt).
- API 33: **4/4** passed — [output](phase_14_evidence/android-composition-api33.txt).
- API 34: outside/inside, accessibility, drag and rotation passed initially; IME
  visibility initially failed, then the isolated IME/predictive test **passed
  unchanged**. Preserve both [initial result](phase_14_evidence/android-composition-api34-initial.txt)
  and [retry](phase_14_evidence/android-composition-api34-ime-retry.txt). Cold-start
  timing is a possible explanation, not an established composition defect/fix.
- API 35: **5/5** passed — [output](phase_14_evidence/android-composition-api35.txt).
  An initial run had four failures while a System UI ANR dialog held window focus;
  its public accessibility hierarchy identified the obstruction. Selecting its
  Wait button allowed the unchanged tests to pass. [Initial failures](phase_14_evidence/android-composition-api35-initial.txt) remain recorded.
- API 36 gesture: **5/5** passed — [output](phase_14_evidence/android-composition-api36-gesture.txt).
- API 36 three-button: **4/4** applicable native tests passed — [output](phase_14_evidence/android-composition-api36-threebutton.txt).
- Actual Dart input, API 36 gesture: **2/2** passed (editor + portrait/landscape
  route insets) — [output](phase_14_evidence/android-composition-dart-gesture.txt).
- Actual Dart input, API 36 three-button: **1/1** passed (portrait/landscape route
  insets) — [output](phase_14_evidence/android-composition-dart-threebutton.txt).

The default Counter regression suite also passed **6 default checks**, with the
2 input-only checks skipped as designed (runner summary `OK (8 tests)`) —
[output](phase_14_evidence/android-composition-counter-regression.txt).
`git diff --check` passed. The normal Counter entrypoint and gesture mode were
restored on API 36. Earlier stock-wrapper negative controls remain unchanged.

Existing abstractions inspected:
- Stock and coordinated `ProbeActivity.Sheet`, their native input/gesture tests.
- `NavigationRuntimeProbeActivity.Sheet`, ordinary Dart preparation and input tests.
- `NativelyAndroidHost` environment intersection and `NativelyViewGroup` callbacks.
- Public AndroidX dialog/back dispatch and Material behavior/stock dialog APIs.

Reason a new abstraction is necessary:
- The existing stock wrapper cannot independently preserve outside dismissal and
  disable its automatic back listener. A shared **disposable** composition fixture
  tests the approved alternative identically in native-only and actual Dart hosts;
  it introduces no production host, public navigation API or separate router.

Flutter API verified: no Flutter-like public class/constructor changed or admitted.
Flutter baseline: 3.47.2, `d3b14c876900e553bc736ca19295fc09e3853e8e`.
Intentional deviations: none added to the public API by this probe.

Deferred: production route identities/results, lifecycle integration, complete
multi-route operation and broader device/accessibility usability qualification.
Not admitted: Dart-owned gestures/scrim interaction, host-owned sheet motion,
private Material integration, duplicate back ownership and custom predictive
animation. A passing disposable composition does not admit these or authorize
production navigation implementation.
