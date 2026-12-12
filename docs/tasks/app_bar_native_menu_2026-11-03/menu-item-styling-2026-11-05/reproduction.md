# Reproduction and retained evidence

These are reproduction commands, not authorization for new devices, another chat's
session, phone operations or overwriting a mutable source snapshot. The execution
used the existing approved iOS26.4 simulator and emulator-5554. Check availability
before input. No simulator cloning or parallel destinations are needed.

## Current Dart / transport checks

From `packages/natively_widgets`:

```sh
dart test test/app_bar_native_menu_test.dart test/button_state_test.dart --reporter expanded
dart analyze lib/src/native_menu.dart lib/src/button_style.dart lib/src/widget_state.dart
```

From `packages/natively_ffi`:

```sh
dart test test/configured_button_measurement_wire_test.dart test/menu_active_wire_test.dart test/body_subtree_measurement_v23_test.dart --reporter expanded
```

From repository root:

```sh
dart format --output=none --set-exit-if-changed packages/natively_widgets/lib/src/native_menu.dart packages/natively_widgets/test/app_bar_native_menu_test.dart packages/natively_ffi/test/configured_button_measurement_wire_test.dart docs/tasks/app_bar_native_menu_2026-11-03/menu-item-styling-2026-11-05/examples/main.dart
```

## Existing isolated generated application

All builds ran under
`/Users/binemmanuel/.codex/tmp/natively-menu-item-styling-20261105` (called `$task_area`
below), not Counter. `application/natively_sdk` contains the copied package/native
sources; `checks/tested-source-manifest.json` identifies the copied/current sources.
The retained JNI diff is solely the generated application package-name adaptation.
No new dependency/toolchain was needed for styling. Keep the approved native menu
Compose1.5.0-beta02/compile37 graph, Kotlin2.4 and existing Gradle/AGP settings.

The full public entry point is `examples/main.dart`; it is copied to the disposable
application's `lib/main.dart`. Native fixture adapters are under `reference/`.
Use these only in a generated disposable project with the existing source/dependency
registration. They are not replacements for production app delegates or user Xcode
projects. Independent references import public UIKit/Compose, not Natively presenters.

From `application`, using the installed runtime's Flutter executable:

```sh
/Users/binemmanuel/.natively/runtimes/0.1.0-c61ae743ad8c7cf5ebd3152dd62442708f9987c7-f98b486b54eb4fa6237be0c29842fd0ef5c76412/flutter-zero/bin/flutter analyze lib/main.dart
/Users/binemmanuel/.natively/runtimes/0.1.0-c61ae743ad8c7cf5ebd3152dd62442708f9987c7-f98b486b54eb4fa6237be0c29842fd0ef5c76412/flutter-zero/bin/flutter build ios --simulator --debug --no-pub
```

From `application/android` (offline graph already cached):

```sh
./gradlew --offline --no-daemon :app:testDebugUnitTest --tests com.natively.android.NativeMenuTest :app:assembleDebug
```

The resulting app is `application/build/app/outputs/flutter-apk/app-debug.apk`.
The test XML is retained as `checks/android-native-menu-tests.xml`. This is the
menu/styling graph and **not** validation of the earlier extraction-only graph.

## UIKit native tests and actual application input

From the isolated `native-ios` Swift package, build the selected tests once then
execute without building against the already-approved destination:

```sh
xcodebuild build-for-testing -scheme NativelyIos -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' -derivedDataPath "$task_area/ios-tests-build" -parallel-testing-enabled NO -only-testing:NativelyIosTests/NativeMenuTests -only-testing:NativelyIosTests/MenuAvailabilityTests -only-testing:NativelyIosTests/NativelyAppBarSearchTests -only-testing:NativelyIosTests/NavigationPageTests
xcodebuild test-without-building -scheme NativelyIos -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' -derivedDataPath "$task_area/ios-tests-build" -parallel-testing-enabled NO -only-testing:NativelyIosTests/NativeMenuTests -only-testing:NativelyIosTests/MenuAvailabilityTests -only-testing:NativelyIosTests/NativelyAppBarSearchTests -only-testing:NativelyIosTests/NavigationPageTests
```

`reference/ios/ControlTests.swift` is the public XCTest input driver. Its six
application/reference methods exercise light, dark RTL and accessibility XXXL RTL;
`testApplicationOverflow` covers the actual native wrapper then application leaves.
From isolated `driver`, for example:

```sh
xcodebuild test -project Control.xcodeproj -scheme Control -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 -derivedDataPath "$task_area/driver-build" -resultBundlePath "$task_area/application-final.xcresult" -only-testing:ControlTests/ControlTests/testApplicationLight
```

Use a fresh result path when rerunning; existing bundles preserve historical evidence.
The retained `ios-application-final.log` has the exact successful invocation.
Reference and app both use public local trait overrides, not device settings.
The native menu itself can choose its own text sizing despite the requested trait.

## Android real input

Only the separate `dev.natively.bodymenu` app is installed. The existing automation
session was not addressed. Input uses adb and captures use `exec-out screencap -p`.
Reference activity variants and font configuration are retained Kotlin sources.

```sh
adb -s emulator-5554 install -r "$task_area/application/build/app/outputs/flutter-apk/app-debug.apk"
adb -s emulator-5554 shell am start -S -n dev.natively.bodymenu/.LightActivity
adb -s emulator-5554 shell input tap 640 470
adb -s emulator-5554 exec-out screencap -p > "$task_area/checks/android-light-final.png"
adb -s emulator-5554 shell input keyevent KEYCODE_BACK
```

Coordinates apply to the recorded 1280x2856 viewport; inspect the current screen
before input. Normal leading (80,250), action avatar (1195,250), body avatar
(640,625), style toggle (640,780), direction toggle (640,930), overflow toggle
(640,1070). MainActivity is dark, LightActivity light, LargeActivity light with
Activity-local fontScale1.8. The independent StylingReferenceActivity and
LargeStylingReferenceActivity accept the matching public native inputs. Dark RTL
requires a fresh activity launch and its direction control. The larger-text
application's body/overflow controls move to approximately (640,505)/(640,1217).
These are recorded driver coordinates, not production layout assumptions.

For each trigger: open, tap disabled row (no count change), select Profile (one
increment); reopen More and choose Nested profile; toggle checkbox, clear style,
reopen, inspect defaults. Open an action from the automatic overflow container,
then select its application-menu leaf. Native Back dismisses. Four retained motion
clips show actual opening/selection/dismissal; no synthetic production activation
is introduced by testing through public input tools.

## Evidence derivation

`evidence/manifest.json` records retained capture sources, hashes and UIKit attachment
metadata. Three comparison PNGs place the actual application capture left and the
independent native reference right; no UI pixels were generated or repainted.
The reference buttons/anchors differ, so compare menu-row inputs and appearance.
Android captures are direct adb screenshots. UIKit captures are xcresult attachments.

The original iOS recording is `$task_area/ios-styling-transitions.mov`. The retained
application clip starts at7.5 seconds, reference at54 seconds, each six seconds,
scaled to660 pixels wide using ffmpeg; full video stays external. Android clips
are actual screenrecord output, scaled for retention. Compact clips preserve motion
but are not latency measurements. Historical fixture/theme captures excluded by the
report remain external and are not promoted to acceptance.

Logs and all retained files are covered by `checksums.sha256`; historical preapproval
checksums refer to that older snapshot and are intentionally preserved separately.
`source-provenance.json` lists current sources, protected hashes and raw-result
identities. Check the manifest scope rather than treating every external file as a
retained artifact or every dirty-file hunk as menu-owned.
