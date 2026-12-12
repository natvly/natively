# Phase 15 — bounded iOS rotation correction

- Date: 2026-10-09
- Branch: `phase/15-theme-adaptive-design`
- Result: **PASS on the reproduced simulator defect**, with the device and accessibility limits below.
- Scope: existing root size-transition coordination for the unchanged public theme demo. This does not accept or complete the separate [Scaffold keyboard/scroll checkpoint](phase_15b_scaffold_preimplementation.md#11-bounded-implementation-and-evidence--2026-10-09).

## Confirmed cause and existing owners

The decorated content received its target rectangles outside UIKit's rotation
animation context. The root controller published measured environments from
layout/safe-area callbacks, but did not connect the resulting canonical geometry
commits to its size-transition coordinator. Ordinary deferred Dart work could
therefore snap the content to landscape while UIKit was still displaying an
intermediate container. Correct endpoints concealed this failure.

Although the demo has no explicit Navigator, [NativeApp.build](../../packages/natively/lib/src/native_app.dart)
(lines 39–55) supplies one native page route. Root-only synchronous flushing was
insufficient: the first commit resized the Navigator containers; UIKit then
measured the route and emitted its route-local environment. That second Dart
layout was still deferred beyond the animation closure. The final correction
accounts for this existing hierarchy without changing navigation coordination.

| Trace boundary | Source inspected / observed evidence |
|---|---|
| A. Native transition owner | [NativelyViewController](../../examples/counter/ios/Runner/AppDelegate.swift), `viewWillTransition`. Test observation confirmed this same instance is the host's presentation controller and root owner. It receives UIKit's coordinator before its bounds change. |
| B. Measured bounds/safe area | The alongside closure observes actual target `view.bounds` and safe-area values. Portrait: `402 × 874`, top 62/bottom 34; landscape: `874 × 402`, top 20/left 62/right 62/bottom 20. No screen dimensions, swaps or guessed insets are used in production. |
| C. Native → Dart environment | [host sampleEnvironment / updateEnvironment](../../native/ios/Sources/NativelyIos/NativelyIosHost.swift), lines 2482/2605, publish deduplicated root NATE v3 (192 bytes). [route controller](../../native/ios/Sources/NativelyIos/NativelyPageNavigation.swift), lines 1117–1142, measures its own view and publishes route NATE v2 (176 bytes). [bootstrap](../../packages/natively/lib/src/bootstrap.dart), lines 375/855/864, updates root constraints/dependencies and consumes existing internal platform-frame events. Route media retains its existing presentation-root owner. |
| D. Layout and commit | [RuntimeSession](../../packages/natively_runtime/lib/src/runtime_adapter.dart), `requestFlush` / `flushPendingNow`, preserves pending-work coalescing, idle-engine guard and scheduled-generation invalidation. Existing isolate-local FFI delivery runs on the platform thread. Canonical engine/layout/materialization remains unchanged. |
| E. Displayed geometry | [host SET_FRAME](../../native/ios/Sources/NativelyIos/NativelyIosHost.swift), line 5728, writes ordinary compatible native frames. Before, the background/title presentation geometry snaps independently of the displayed root. After, background bounds equal displayed root bounds throughout the sampled transitions; title position/width follow the same independently observed progress. |
| F. Exposed white | The root assigns `.systemBackground` in `viewDidLoad`; OS appearance was Light even when the demo explicitly selected Dark. The too-small themed UIView exposed the native backing inside the rotating app. [decoration application](../../native/ios/Sources/NativelyIos/NativelyIosHost.swift), lines 4524/4594, already paints this solid theme colour on the decorated UIView. Its model coverage is correct at completion. The background-layer action suppression is not the cause for this demo. No paint or clipping workaround was added. |

The [before movie](phase_15_rotation_evidence/before.mov) and
[intermediate Light frames](phase_15_rotation_evidence/before-light-frames.png)
show the internal white exposure in both directions. Black outside the rotating
surface is excluded. The [named-target before trace](phase_15_rotation_evidence/before-trace.txt)
and [presentation samples](phase_15_rotation_evidence/before-native-final/3020541C-FFC3-4036-BCA1-027BFB2D05D5.json)
separate final/model rectangles from displayed rectangles. Across 88 samples,
maximum background/root displayed size disagreement was 470.35 logical pixels.
The original endpoint-oriented test passed; that was not visual acceptance.

A narrow [root-only diagnostic](phase_15_rotation_evidence/root-only-diagnostic.txt)
confirmed the missed route connection: at native time 184117.855–.856, IDs 0/1
applied inside UIKit's 0.3-second animation context; IDs 2–14 applied at .862
with animation duration zero. These are observed values, not prescribed timing.
The [measured-route diagnostic](phase_15_rotation_evidence/measured-route-diagnostic.txt)
then confirmed that both sets of canonical frames apply inside that same native
context. Temporary host/Dart logging was removed and those files restored to
their task-start contents. The intermediate failed [after.mov](phase_15_rotation_evidence/after.mov)
and `after-native-attempt/` remain historical evidence; they are **not** the final result.
The earlier `before-native/` attachment used Xcode's parallel simulator clone;
`before-native-final/` and `after-native-final/` use the named target.

## Exact correction and ownership

Only production change: [Runner's existing NativelyViewController](../../examples/counter/ios/Runner/AppDelegate.swift),
lines 18–44. It forwards `viewWillTransition` to `super`, then registers a weak
alongside animation closure. It verifies the current host controller/root and
actual measured target bounds before doing the following:

1. Publish the existing root environment; after that callback returns, emit the
   existing `__natively_runtime_frame__` event to consume already-pending work.
2. Ask UIKit to lay out its resized controller subtree. The existing route
   callback publishes actual route metrics. After those callbacks return, emit
   the same platform-frame event once more to consume route layout.

Both commits use the ordinary mutation pipeline while UIKit's animation context
is active. `layoutIfNeeded` supplies native measurements; it does not compute
Dart structural layout. The existing guarded runtime flush performs that work.
There is no wait for Dart, production run-loop spin, direct native geometry
writer, new bridge/channel, retained coordinator state, custom duration/curve,
per-frame Dart work or change to global animation suppression.

Existing abstractions inspected:
- Root and route view-controller callbacks; native environment sampling and deduplication.
- NativeApp/Navigator presentation roots and route-local media.
- RuntimeSession platform-frame flush, engine commit and native SET_FRAME.
- Retained decorated UIView/paint planes and existing native test observers.

Reason a new abstraction is necessary:
- None. The correction connects the existing owners at UIKit's size-transition boundary.

Ownership analysis:
- Dart owns: structural layout and target rectangles from measured environments.
- Natively owns: environment delivery, pending work, canonical mutations and compatible identity.
- Native platform owns: controller containment, measured bounds/safe area and system rotation animation/timing.

Platform requirement being satisfied: associated content geometry participates
in the UIKit container transition. [Apple's size-transition contract](https://developer.apple.com/documentation/uikit/uicontentcontainer/viewwilltransition(to:with:))
requires superclass forwarding; [alongside animation registration](https://developer.apple.com/documentation/uikit/uiviewcontrollertransitioncoordinator/animate(alongsidetransition:completion:))
provides the native animation context. [Transition-context guidance](https://developer.apple.com/library/archive/featuredarticles/ViewControllerPGforiPhoneOS/CustomizingtheTransitionAnimations.html)
supports using the actual containers and coordinator timing.

Why existing ownership is insufficient: the owners were sufficient, but their
ordering omitted the two dependent geometry commits from that context. Merely
scheduling a later rebuild, or flushing only root work, did not fix it.

[UIView frame restrictions](https://developer.apple.com/documentation/uikit/uiview/frame)
are respected: the root observation uses local bounds; native descendant target
frames are in their parent space and the sampled title has no own transform.
A rotating ancestor does not make that title's local frame undefined. Endpoints
use bounds conversion to the actual controller, not transformed root frame.

The closure retains no transition mode to leak into subsequent work. Ordinary
environment callbacks remain available if no alongside animation is queued or
the measured/current-owner guard rejects it. No custom animation overrides
UIKit's non-animated/accessibility choices. Completion and subsequent ordinary
updates were exercised; interrupted transitions, Reduce Motion and a coordinator
that declines registration were **not independently exercised** in this bounded
run. The absence of retained state is a source-level cleanup property, not an
empirical claim covering those settings.

No ADR amendment is required: [single mutation pipeline](../adr/0003-single-mutation-pipeline.md),
[native animation execution](../adr/0007-native-animation-execution.md),
[decoration](../adr/0015-box-decoration-and-container-composition.md),
[environment](../adr/0016-environment-viewport-insets-and-directionality.md) and
[navigation](../adr/0023-native-navigation-and-routing.md) ownership remain intact.
Root/route packet sizes, mutation ABI v5, route transactions, identity/back/retirement,
dependencies and deployment targets are unchanged.

## Finite acceptance and evidence

Verified target: **iPhone 17 Pro / iOS 26.0**, UDID
`A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B`. Debug, existing Flutter Zero runtime
`0.1.0-851a7be53b09c99a7ca52a5f32e5b627592ba1de`. Native build used the installed
iPhoneSimulator 27.0 SDK; deployment remains iOS 15.0. The coordinator APIs are
available below that minimum. Test scene geometry requests require iOS 16+ and
are availability-gated; they introduce no production minimum change.

| Requirement | Evidence / result |
|---|---|
| Genuine public demo sequence | External `ControlTests/testNativelyThemeRotation`: real XCUI button taps and device rotations; Light + Count 1 → landscape → portrait; Dark + Count 2 → landscape → portrait; final Increment → Count 3 and Light. **1 passed**, 0 failures. |
| Intermediate coverage and coherent content | Final [after-fixed movie](phase_15_rotation_evidence/after-fixed.mov), [Light frames](phase_15_rotation_evidence/after-light-frames.png) and [Dark frames](phase_15_rotation_evidence/after-dark-frames.png) show both directions with continuous themed coverage and interpolating content. Frame sheets sample movie times 11.6–13.0 and 15.0–16.4 seconds at 30 Hz, row-major; black surrounds are excluded. This sampling rate is not an FPS performance requirement. |
| Independent presentation checks | New `RunnerTests/testThemeDemoRotationGeometryAndIdentity`: test-only existing CADisplayLink observer reads presentation geometry; no geometry writes. It compares background/root bounds every sample, and title x/y/width with the root's observed interpolation progress and independently calculated safe-area + 24-pixel-padding targets. Each rotation must include genuine intermediate geometry; tolerance 0.5 logical pixels. **Passed**. Final [88 samples](phase_15_rotation_evidence/after-native-final/B812FEC8-F50D-4ABF-8491-E6095EBBD14C.json) have maximum background/root size disagreement **0**, versus 470.35 before; see [summary](phase_15_rotation_evidence/presentation_summary.json). No constant-speed or universal frame-rate claim. |
| Endpoints, state and identity | Root/background: portrait `402 × 874`, landscape `874 × 402`. Title: portrait `(24,86,354,22)`, landscape `(86,44,702,22)`. Native test checks controller-relative geometry, counter/mode, actual amber colour, and exact `===` references for all 15 registered views after every rotation. Background/title animation keys are absent at completion; final Count 3/Light update passes. [Trace](phase_15_rotation_evidence/final-native-tests.txt). |
| Focused existing regressions | `testPhase10EnvironmentSnapshotAndLifecycleAcceptance`, `testContainerPaddingTextNativeFrameAcceptance`, `testBackgroundDecorationPaintsBelowNativeChildContent`: **3 passed**. Together with the new rotation test: **4 passed, 0 failures**; native build succeeds. Compiler type checking and manual source formatting/readability review cover the affected Swift; `git diff --check` passes. No shared Dart changes, so no Android or completed Stage 1 programme was rerun. |
| Restoration and boundaries | External harness restores prior appearance/orientation; finite sequence finishes portrait. Simulator appearance read back as Light. Test-only callback interception/class observation is restored on exit. Existing dirty work is preserved; no staging, commit, push, surface promotion or later-phase work. |

The simulator reproduced the reported internal white exposure and abrupt resize,
so it provides genuine before/after evidence for this target. **Physical iOS
device verification was not performed.** The supplied WhatsApp movie
was inspected as a visual reference only and left untouched. No WhatsApp
implementation or performance parity is claimed.

Separate fixed-content limitation: landscape Column has `402 - 20 - 20 - 48 = 314`
logical pixels available, while its fixed children require 388. The existing Flex
diagnostic reports **74 logical pixels of bottom overflow**. The full-screen
background still covers the native container. Scrolling, shrinking content,
changing SafeArea or introducing Scaffold would conceal/change this reproduction
and was not done. The Scaffold keyboard/scroll blocker remains open.

Stopping condition met for this bounded simulator correction: four observed
transitions, intermediate native/visual evidence, state and exact native identity,
correct endpoints, post-transition interaction and the three affected regressions.
No broader configuration programme or further Phase 15 implementation is begun.

## Reproduction commands and changed files

From `example/counter`, build and launch the actual Dart entrypoint after Swift changes:

```sh
../../bin/natively run -d A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B -t lib/theme_demo.dart
```

[Launch excerpt](phase_15_rotation_evidence/final-launch.txt) and generated build
configuration both confirm `lib/theme_demo.dart`, not `main.dart` or a native
fixture. From repository root, external UI acceptance:

```sh
xcodebuild test -project tool/ios_navigation_control/Control.xcodeproj \
  -scheme Control \
  -destination 'platform=iOS Simulator,id=A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B' \
  -only-testing:ControlTests/ControlTests/testNativelyThemeRotation \
  -resultBundlePath /tmp/natively-rotation-after-fixed.xcresult
```

From `example/counter`, final native acceptance/regressions:

```sh
xcodebuild test -workspace ios/Runner.xcworkspace -scheme Runner \
  -configuration Debug -parallel-testing-enabled NO \
  -destination 'platform=iOS Simulator,id=A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B' \
  -only-testing:RunnerTests/RunnerTests/testThemeDemoRotationGeometryAndIdentity \
  -only-testing:RunnerTests/RunnerTests/testPhase10EnvironmentSnapshotAndLifecycleAcceptance \
  -only-testing:RunnerTests/RunnerTests/testContainerPaddingTextNativeFrameAcceptance \
  -only-testing:RunnerTests/RunnerTests/testBackgroundDecorationPaintsBelowNativeChildContent \
  -resultBundlePath /tmp/natively-rotation-final-regressions.xcresult
```

Movies use `xcrun simctl io <UDID> recordVideo <path>` around the external sequence,
stopped with SIGINT to finalize. The same external test passed before (14.761 s)
and after (16.145 s); its endpoint success alone never established the visual fix.
Earlier named-target native endpoint runs and the two diagnostic variants also
passed their then-existing assertions; the final test adds intermediate geometry
assertions. These run durations are not rotation-performance comparisons.
Raw result bundles remain at the `/tmp` paths; durable filtered logs, attachments,
movies and frame sheets are in [rotation evidence](phase_15_rotation_evidence/).

Files changed relative to task start:
- Production: `example/counter/ios/Runner/AppDelegate.swift`.
- Tests: `example/counter/ios/RunnerTests/RunnerTests.swift` and `tool/ios_navigation_control/ControlTests.swift` (rotation additions only; preceding Scaffold work preserved).
- Created: this task record and `docs/tasks/phase_15_rotation_evidence/`.

The unchanged [public demo](../../examples/counter/lib/theme_demo.dart) SHA-256 is
`976dea435acaf357ec6ced2f2f960083a986deb976ec2a3cca69a26b02a293cf`.
All other task-start file hashes remain unchanged, including temporary diagnostic
targets after restoration. This does not describe every pre-existing branch change.

Flutter API verified: no public API added or changed; existing Theme/ThemeData,
NativeApp, SafeArea and Column semantics preserved.
Flutter baseline: **3.47.2 / Dart 3.13.2**.
Intentional deviations: none introduced; UIKit owns the native size transition,
without adding a Flutter animation compatibility promise.

## Creation-path delivery and focused continuation regression — 2026-10-09

The actual CLI generator reuses Counter's current AppDelegate. The existing
paths-with-spaces creation test now compares the entire emitted controller with
that source; focused package-cwd and root-cwd invocations each passed one case.
The real CLI created `/tmp/phase15_bootstrap_delivery`; its real iOS simulator
build succeeded. Source/emitted controller SHA-256 both equal
`d1a63569e412a9a6b4d8eb747dbe155b8bf2b8fce126fe074c4ed10939f4bbd0`.
This establishes generation/build delivery, not a generated-app runtime claim.
No separate template/controller or new starter design was introduced.

After the authorized existing-host keyboard/route refresh correction, the same
`testThemeDemoRotationGeometryAndIdentity` ran on iPhone 17 Pro/iOS 26.0,
`A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B`: **1 executed, 1 passed** (four existing
light/dark rotations). The public theme demo retains the hash recorded above;
its separate landscape overflow remains outside scope. The shared public
Scaffold entrypoint was then restored. See the [continuation evidence](phase_15b_evidence/continuation/README.md)
for generated-build logs and the focused native result summary. Rotation ordering
still commits root and resulting route geometry through the existing guarded
pipeline; keyboard refresh adds no synchronous rotation flush.
