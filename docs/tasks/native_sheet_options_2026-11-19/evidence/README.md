# Scoped sheet-option evidence

All runs used existing devices; no simulator clone or Android AVD was created.
The existing iPad Pro 11 M5 was booted with explicit approval and shut down after
its run. iPhone 17 Pro and Android Fold were reserved for this task.

- `ios-native-options.txt`: five UIKit mapping/decoder/fallback tests, iOS 26.4.
- `ios-public-options.txt`: routed and imperative default/configured, custom
  detents, editor identity/selection, typed results and ordinary page flow.
- `ipad-public-options.txt`: same public flow on iPad Pro 11 M5, iOS 26.4.
- `ios-gesture-keyboard.txt`: real XCTest UI input, keyboard, rotation, native
  grabber expansion and swipe dismissal on iPhone 17 Pro, iOS 26.4.
- `SheetGestureTests.swift`: retained source for that disposable UI driver.
- `android-public-options.txt`: first successful Fold API 37 public-flow run.
- `android-interactions.txt`: final Fold API 37 run with native accessible resize,
  outside tap, IME, Back and typed/null results (one full-flow test).
- `rebuild-observation-trace.txt`: temporary instrumentation showing callbacks
  and state invalidation; the original observer missed descendant passive Text
  views. Production logging was removed after the observation was corrected.

For iOS public tests, build `examples/counter/ios/Runner.xcworkspace`, scheme
Runner, target `lib/native_sheet_options_main.dart`, and select only
RunnerTests/SheetOptionsPublicRuntimeTests. For UIKit mapping tests select only
NativelyIosTests/SheetOptionsTests in the native Swift package.

The standalone gesture source was run in a disposable XCTest UI-testing bundle
with deployment target iOS 15, device families 1 and 2, bundle identifier
`com.natively.sheet.gesture.tests`, and the existing device destination. It
launches the separately built fixture app. Disable parallel testing to avoid
simulator cloning. Its project, build products, installed runner and raw
xcresult bundles were removed after exporting the summaries here.

For Android, build the counter debug application with
`-Ptarget=lib/native_sheet_options_main.dart`, plus assembleDebugAndroidTest.
Run `com.natively.android.SheetOptionsRuntimeTest` with instrumentation argument
`sheetOptions=true` on an explicitly available existing device. Native unit
suites are NativelySheetOptionsTest, NativelySheetAppearanceTest,
NativelyWireDecoderTest and NativelyPageNavigationTest (86 tests total).

The guide's complete Dart example also compiled to kernel; the temporary
extracted source and kernel output were removed. No Instruments recording was
created. No spoken VoiceOver/TalkBack result is claimed.

The additional release pass adds `android-api24-interactions.txt` (actual runtime,
not Robolectric), `physical-release-checks.txt` and
`physical-hosted-test-summary.json` (incomplete physical interaction evidence).
Phone access was withdrawn; installed isolated packages were intentionally left
untouched. All physical-test Mac scratch builds and raw result/diagnostic bundles
were removed. See the task report for precise screen-reader limitations.
