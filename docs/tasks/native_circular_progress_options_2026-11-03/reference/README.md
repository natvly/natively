# Reproduce affected checks

Run from the repository root unless specified. Use the pinned Dart/Flutter 3.47.2
SDK and already approved devices only. No automatic destination selection/clones.
This driver is evidence, not a native-runtime/rendering component.

## Dart and native comparisons

Run `dart test` in each of `packages/natively_widgets`, `packages/natively_layout`
and `packages/natively_ffi`. Run `dart test test/ffi_measurement_service_test.dart`
in `packages/natively` for the bridge regression. The broader `natively` suite has
the two publication expectation failures recorded in the report.

From `examples/counter/android`:

```sh
./gradlew :app:testDebugUnitTest \
  --tests com.natively.android.CircularProgressTest \
  --tests com.natively.android.CircularProgressWireTest \
  --tests com.natively.android.AppBarSubtreeTest
```

The detached UIKit comparisons use a disposable package outside the repository:
copy `NativeAcceptancePackage.swift` to its `Package.swift`; symlink the actual
repository `native/ios/Sources/NativelyIos` as `Sources/NativelyIos`; symlink
`CircularProgressTests.swift` and `AppBarSubtreeTests.swift` from
`native/ios/Tests/NativelyIosTests` into `Tests`. From that package:

```sh
xcodebuild test -scheme NativelyProgressAcceptance \
  -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' \
  -derivedDataPath /tmp/natively-progress-options-ios-tests \
  -parallel-testing-enabled NO
```

Repeat with existing `394B2939-328F-412D-9199-74C45E9164E6` and a separate
derived-data directory for iOS 27. Do not run all unrelated test discovery as a
substitute for this selected source set. Pinned Flutter oracle reproduction and
base VM/TalkBack evidence are in the adjacent base task's `reference/README.md`.

## Android actual application input

Use an absolute path to the retained `reference-resources.gradle` init script.
It links only the independent XML fixture into the target APK during acceptance;
a duplicate MDC test APK dependency would give incompatible resource IDs. The
production Gradle project files are unchanged. From `examples/counter/android`:

```sh
./gradlew :app:assembleDebug :app:assembleDebugAndroidTest \
  -I /ABSOLUTE/TASK/reference/reference-resources.gradle \
  -Ptarget=lib/circular_progress_options_main.dart
adb -s emulator-5554 install -r ../build/app/outputs/apk/debug/app-debug.apk
adb -s emulator-5554 install -r ../build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk
adb -s emulator-5554 shell am force-stop com.natively.counter
adb -s emulator-5554 shell am instrument -w -r \
  -e class com.natively.android.CircularProgressOptionsAcceptanceTest \
  com.natively.counter.test/androidx.test.runner.AndroidJUnitRunner
```

The test emits real pointer events, key/AX activation and `PROGRESS_OPTIONS`
logcat observations. Pull screenshots from
`/sdcard/Android/data/com.natively.counter/files/progress-options` afterward.
The native wavy reference is independently inflated from
`examples/counter/android/app/src/androidTest/res/layout/progress_options_reference.xml`.

## UIKit actual input and system appearance

Build/install/run the separate options entrypoint on existing simulator 26.4:

```sh
cd examples/counter
natively run -d 21D1D23A-4F67-45D6-8002-4522F9BC3403 -t lib/circular_progress_options_main.dart
```

Copy `tool/ios_navigation_control` to a disposable directory outside the repository
and replace **only that copy's** `ControlTests.swift` with `OptionsControlTests.swift`.
The owner Xcode project and original tool remain untouched. Remove stale
`/tmp/progress-options-appearance-{dark,light}` and corresponding `-done` files.
Set simulator appearance light. Start `sh appearance-driver.sh EXISTING_ID` in a
separate shell, then run from the disposable control directory:

```sh
xcodebuild test -project Control.xcodeproj -scheme Control \
  -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' \
  -derivedDataPath /tmp/natively-progress-options-ui-build \
  -parallel-testing-enabled NO \
  -only-testing:ControlTests/ControlTests/testProgressOptionsActualInput
```

The handshake changes actual simulator appearance dark/light after the app's local
Theme intent changes. It restores light. No native animation state is synthesized.
Attachments retain actual application captures and AX debug observations.
Final recorded result:
`/tmp/natively-progress-options-ui-build/Logs/Test/Test-Control-2026.11.03_21-15-31-+0100.xcresult`.
Native 26.4 and 27 result paths remain in the retained native logs.

## Captures

`xcresulttool export attachments` exports UIKit originals. Android originals come
from the final passing actual test after the sorted-attribute production fix.
Review boards use the existing task's `assemble_review.swift` read-only; recipes
record crop/scale and hashes. Labels are outside source pixels. The report names
what was inspected and limitations; counts alone are not visual acceptance.
