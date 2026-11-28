# Implicit layout animation · 2026-11-28

Phase 15 introduces an experimental layout-animation slice. It covers
AnimatedContainer with solid color, AnimatedPadding, AnimatedAlign,
AnimatedPositioned and AnimatedPositionedDirectional. The [app guide](../IMPLICIT_LAYOUT_ANIMATIONS.md)
describes how to use it.

## Ownership and existing abstractions

Existing abstractions inspected include Container, Align, Padding, Stack
parent data, physical and directional geometry, Curves, MediaQuery, State,
RuntimeSession, FfiEventBridge, lazy-viewport display scheduling and native
scroll animation.

- **Dart** owns the application's target values, elapsed fraction, curve,
  and interpolation needed for each declarative layout result.
- **Natively** owns subscriptions, widget and native identity, canonical
  layout and mutation transactions, completion after commit, and teardown.
- **UIKit and Android** own display cadence, native views, compositing,
  touch dispatch and scrolling.

The platform requirement is that the intermediate frame, the positions of
descendants and siblings, and native hit testing agree. A native animation
of one view cannot supply the size a Dart parent must report that frame.
Flutter Zero omits the usual Dart display dispatcher APIs. The existing
lazy-viewport display hooks lacked a Dart request and a reliable way to tell
a display pulse from a synthetic flush. ADR-0067 extends those hooks and
adds an internal shared clock. The existing view and mutation kinds apply
every sample. The development and production paths use the same layout
and mutation semantics.

UIKit's standard view alpha can remove the view from hit testing. Flutter's
AnimatedOpacity keeps its child eligible even at zero and exposes
alwaysIncludeSemantics separately. AnimatedSize measures a changing child
while reporting an interpolated size to its parent. These require
different ownership work. The [inventory](../adr/0067-implicit-layout-animation.md#deferred-api-boundaries)
lists deferred and unadmitted surfaces separately by subsystem.

## Pinned Flutter API

Flutter verified at 3.47.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, Dart 3.13.2. The
[oracle tests](../../tool/flutter_implicit_animation_oracle/README.md) use that
runtime. Flutter diagnostics and its public controller, tween and implicit
base hierarchies are outside this admitted slice. Natively uses its
ordinary State and Key contracts.

| Pinned constructor | Admitted parameters and corresponding fields | Deferred parameters and fields |
| --- | --- | --- |
| AnimatedContainer | `key`, `alignment`, `padding`, `margin`, `constraints`, `child`, `curve`, `duration`, `onEnd`. The constructor's `width` and `height` feed `constraints`. Constructor-only `color` supplies the solid background. | `decoration` including the corresponding getter, `foregroundDecoration`, `transform`, `transformAlignment`, `clipBehavior`. Decoration needs verified interpolation and clipping across native backings. Transform work needs native presentation and hit-testing verification. |
| AnimatedPadding | `key`, required `padding`, `child`, `curve`, `duration`, `onEnd` | None |
| AnimatedAlign | `key`, required `alignment`, `heightFactor`, `widthFactor`, `child`, `curve`, `duration`, `onEnd` | None |
| AnimatedPositioned | `key`, required `child`, `left`, `top`, `right`, `bottom`, `width`, `height`, `curve`, `duration`, `onEnd` | None |
| AnimatedPositioned.fromRect | `key`, required `child`, required `rect`, `curve`, `duration`, `onEnd`. The rectangle initializes `left`, `top`, `width` and `height`. The `right` and `bottom` fields are null. | None |
| AnimatedPositionedDirectional | `key`, required `child`, `start`, `top`, `end`, `bottom`, `width`, `height`, `curve`, `duration`, `onEnd` | None |

No additional Flutter constructor arguments are admitted by these widgets.
`AnimatedPhysicalModel` and `SliverAnimatedOpacity` are unadmitted with the
current native surface and viewport contracts. Other deferred widgets and
public animation types have the distinct prerequisites listed in ADR-0067.

Natively anchors a nonzero-duration run at its first native display pulse.
Completion runs on a subsequent application turn once the endpoint is
committed. Flutter's controller can deliver completion before the next
build or paint. The 5% reduced-motion duration follows the Flutter platform
setting and reads Natively's active media preference, which can be scoped
by an application. Natively interpolates its own 32-bit ARGB representation.
Older binaries without the optional symbol present the endpoint and deliver
completion. This fallback is specific to Natively's native-host boundary.

## Verification

The four Dart package suites passed 2,074 tests, and the pinned Flutter
3.47.2 oracle passed all five cases. The six focused runtime tests
exercise real Dart layout and the canonical FFI event and mutation
framing with a deterministic host clock. They include keeping synchronous
flushes distinct from display pulses while still serving lazy-scroll work.

The iPhone 18 Pro Max simulator on iOS 27.0 and the Pixel 9 Pro emulator on
Android 16 (API 36) each rendered intermediate sibling and nested Stack
positions, received a real touch at the moving button's new position,
retargeted before finishing, and delivered one completion for the final
position. Representative native samples are below.

| Test | Row button x at initial, intermediate and final positions | Nested Stack label x during growth |
| --- | --- | --- |
| iOS XCTest | 80.0 → 178.0 → 144.0 pt | 20.0 → 102.8 pt |
| Android instrumentation | 240 → 532 → 432 px | 60 → 307 px |

With iOS Reduce Motion enabled in Settings and with Android's system
animator scale set to zero, the five-second fixture reached its final
geometry and completed within two seconds. The deterministic tests verify
the shorter 5% timeline with exact timestamps. The settings were restored.

Android's minified APK retained the new `requestRuntimeFrame` JNI entry
point. Stock Counter release startup aborts in a pre-existing JNI
lookup because its R8 rules omit `getSystemColorSchemes`. The app fails
before entering Dart. A disposable Counter release copy kept that method
and `appBarStatusIconVersion`, then accepted a touch at x=633 px while
the sibling was between its disjoint initial and final hit regions
(x=240–498 and x=768–1026). The one completion and final position were
observed through ordinary app launch and device input. The temporary
keep rules were excluded from this change.

The macOS Swift host test target stopped on an ambiguous `CAShapeLayer`
reference in `NativelyIosTests.swift`. A source-only copy of the
pre-change commit reproduced the same compiler failure. The iOS app and
XCTest targets built and ran successfully.

Physical devices, sustained frame-budget profiling, older operating-system
runs and live VM-driven reload during an animation remain outside this
matrix. Reload and restart are covered by the runtime lifecycle tests.
The two existing test targets were shut down after restoring their
accessibility settings. Raw test bundles and disposable probe builds
were removed.

## Reproduce

- Run `dart test packages/natively/test packages/natively_widgets/test packages/natively_ffi/test packages/natively_runtime/test`.
  The focused bootstrap group is `implicit layout animation`. It tests a single
  shared commit, timestamp ordering, synthetic flush compatibility, identity,
  mid-flight retargeting, reentrant completion, integration of positioning and
  factors, reduced motion, older-host endpoints, unmount, reload and restart.
- Run the [pinned Flutter tests](../../tool/flutter_implicit_animation_oracle/README.md).
- Build the Counter fixture with `-t lib/implicit_animation_example.dart
  --dart-define=NATIVELY_IMPLICIT_ACCEPTANCE=true`. Its normal example lasts
  900 ms. This flag gives the native test five seconds to observe an
  intermediate position, tap and retarget.
- Run `ControlTests/ImplicitAnimationAcceptanceTests` from
  `tool/ios_navigation_control` with the Counter app installed on an
  authorized existing simulator. Disable parallel testing and simulator
  cloning. The device accessibility test uses the Settings app.
- Install the Counter APK and Android instrumented test APK. Invoke
  `com.natively.android.ImplicitAnimationAcceptanceTest#sharedLayoutRetargetAndNativeHit`
  with `com.natively.counter.test/androidx.test.runner.AndroidJUnitRunner`.
  For the reduced-motion test, use the same runner with
  `-e implicitReducedMotion true -e class com.natively.android.ImplicitAnimationAcceptanceTest#reducedMotionCommitsInShortRun`
  and the emulator animator duration scale set to zero before launching Counter.
  Restore the original emulator setting afterward.
