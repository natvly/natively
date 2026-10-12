# Disposable native navigation capability probe

This is preflight evidence, not production navigation or a second Natively renderer.
The Android fixture tests native prerequisites without Dart. A passing test means
its characterization assertions passed; it does **not** mean the predictive visual
capability passed. See [the report](../../docs/tasks/phase_14_platform_capabilities.md).

From the repository root, with the Android SDK and Java configured:

```sh
examples/counter/android/gradlew -p tool/native_navigation_probe/android assembleDebug assembleDebugAndroidTest
adb install -r tool/native_navigation_probe/android/build/outputs/apk/debug/native-navigation-capability-probe-debug.apk
adb install -r tool/native_navigation_probe/android/build/outputs/apk/androidTest/debug/native-navigation-capability-probe-debug-androidTest.apk
adb shell am instrument -w -r -e class com.natively.probe.ModalCapabilityTest com.natively.probe.test/androidx.test.runner.AndroidJUnitRunner
adb logcat -d -s NAVIGATION_PROBE:I
```

Use an unlocked disposable API 36 emulator in gesture-navigation mode. The test
injects actual touchscreen gestures through UiAutomation and writes screenshots
to the app's external files directory. The historical DialogFragment test observes the ordinary ComponentDialog owner.
Coordinated sheet tests disable the stock automatic listener and install the
approved single host callback forwarding directly to public Material APIs. The non-floating theme and
MATCH_PARENT window are necessary to reproduce the full-screen case. The held
progress screenshot needs visual review: the test does not assert the absence of
all possible compositor-level animations from view transforms alone.

The iOS fixture is in the existing counter XCTest target. From `examples/counter/ios`:

```sh
xcodebuild test -workspace Runner.xcworkspace -scheme Runner \
  -destination 'platform=iOS Simulator,id=5E6C8532-FA74-4EF7-8410-B6DE78DCEDD4' \
  -only-testing:RunnerTests/RunnerTests/testNavigationSheetSynchronousDartPreparation \
  -resultBundlePath /private/tmp/natively-navigation-boundary-final.xcresult
```

Choose an available simulator UUID and a fresh result-bundle path when rerunning.
The fixture temporarily lends the existing host root to a real UIKit sheet and
restores it afterward. It invokes the existing synchronous event bridge and normal
pending-work flush; it does not implement route multiplexing. Logs record actual
geometry, callback order and commit counts. Display-link observation supplements
Apple's lifecycle transaction guarantee; it is not independent scanout capture.

Follow-up tests after the approved modal change:

- `realFragmentModalPredictiveBack`: FragmentManager owns a real AndroidX Slide
  transition; its listener observes native start/progress/cancel/commit. Native-only
  proof: no Dart readiness or route protocol is claimed.
- `realMaterialSheetBackObservation`: stock Material owns predictive back; public
  state/slide callbacks are counted around actual cancel and commit gestures.
  Passing characterization does not resolve absent start/cancel observation.

Run one test by appending `#methodName` to the instrumentation class argument.
The activity extensions are disposable fixtures, not production presentation adapters.

Approved single-owner tests:

- `realCoordinatedMaterialSheetBack`: real predictive cancel and commit.
- `coordinatedSheetOrdinaryBack`: ordinary back invokes/dismisses once.
- `coordinatedSheetAccessibilityDismiss`: public native accessibility dismissal.
- `coordinatedSheetImeHasPriority`: real IME consumes first back; sheet consumes second.
- `coordinatedSheetNativeDragDismisses`: real touch drag hides/dismisses through Material.

The separate counter debug Activity and `NavigationRuntimeProbeTest` exercise the
actual booted Dart pipeline. Build with the counter Android Gradle project, then
run `com.natively.android.NavigationRuntimeProbeTest` with the counter test runner.
All five runtime tests passed on API 34/35/36 gesture mode. Its two preparation tests also
passed in three-button mode. The page, modal and sheet predictive tests need gesture mode.
Always select an explicit adb serial when multiple emulators are running.

Current regression status (earlier failures remain in the evidence report):

- `stockSheetOutsideDismisses` passes; `coordinatedSheetOutsideDismisses` fails
  because disabling stock back via cancelability also disables outside dismissal.
- Counter `expandedSheetInsetsAreRouteLocal` now passes after general viewport
  intersection in the existing host; gesture and three-button modes are verified.

The Counter `preparedSheetRetainsDartBackedEditing` test passes independently.
These last two Counter tests require the alternate
`lib/navigation_input_acceptance_main.dart` entrypoint and instrumentation argument
`-e navigationInput true`; select only those two methods for that build. They skip
by default. Rebuild with `-Ptarget=lib/main.dart` for the other five Counter tests.
Exact commands, results and limitations are in the capability report. The whole
native suite is not green while the outside-dismissal regression is unresolved.

`viewportInsetsIntersectAllEdgesAfterRotation` adds partial/excluded four-edge
checks in real portrait and landscape windows. There are now six default Counter
tests plus the two separately enabled input-fixture tests.


## Approved public composition follow-up

`shared/com/natively/probe/ComposedSheet.java` is a disposable fixture shared by
the native app and Counter debug source set. The Counter sheet now uses this
composition. Stock native `Sheet` tests are preserved as historical controls:
`coordinatedSheetOutsideDismisses` is still expected to fail for the stock wrapper.
The new composition's required checks pass; this does not authorize production.

Select these methods on `com.natively.probe.CompositionTest` explicitly:

- `compositionOutsideAndInside`
- `compositionAccessibility`
- `compositionDrag`
- `compositionPredictiveAndIme` (API 34+, gesture mode, enabled soft keyboard)
- `compositionRotationOrdinaryBack`

Use the existing native Gradle build/install commands and runner; pass the selected
fully qualified `Class#method` values comma-separated with `-e class`. The test
class reuses the existing instrumentation helpers; a broad unfiltered run also
includes inherited historical controls. The four non-predictive methods pass on
API 24/32/33 and API 36 three-button; predictive coverage is API 34/35/36.

Counter's two opt-in input methods test the same shared composition with real
Dart content. Its inset method now includes portrait and landscape in each
navigation mode. Restore `-Ptarget=lib/main.dart` before the default regression
suite. The capability report records all fourteen requirements, exact outcomes,
initial environmental failures and the separate production-authorization boundary.
