# Reproduction and retained validation boundary

Run only on an available, owner-authorized existing target. These commands do not
authorize occupying another session or creating a device. No phone is needed.

The isolated working area used for these checks is
`/Users/binemmanuel/.codex/tmp/natively-ordinary-button-styling-20261105` (`T` below).
The repository root is `/Users/binemmanuel/Projects/natively (antigravity)` (`R`).
The separate generated app is `T/application`, identifier `dev.natively.bodymenu`.
Its local SDK includes the concurrent Android extraction snapshot recorded in
`checks/android-snapshot-comparison-final.json`. No production Android change belongs
to this correction. Recreate the app through normal Natively generation if the
disposable directory is removed; do not use Counter as the fixture.

## Framework and pinned oracle

From `R/packages/natively_widgets`:

```sh
dart test test/text_button_projection_test.dart test/button_state_test.dart test/icon_button_app_bar_test.dart test/app_bar_native_menu_test.dart --reporter expanded
dart analyze lib/src/text_button.dart test/text_button_projection_test.dart
dart format --output=none --set-exit-if-changed lib/src/text_button.dart test/text_button_projection_test.dart
```

From `R/packages/natively_ffi`:

```sh
dart test test/configured_button_measurement_wire_test.dart
```

From this task's `oracle` directory:

```sh
/Users/binemmanuel/Projects/flutter-3.47.2-oracle/bin/flutter test --no-pub
```

The oracle is Flutter 3.47.2/Dart 3.13.2, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`. The retained log and lock file
identify the actual run. Its zero animation duration is an oracle-only settled
state setup; it does not change native animation.

## Native iOS tests and application

From `T/native-ios` (copied Swift package, no Counter Xcode edits):

```sh
xcodebuild test -scheme NativelyIos -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' -derivedDataPath ../ios-tests-build -parallel-testing-enabled NO -only-testing:NativelyIosTests/ConfiguredButtonFittingTests -only-testing:NativelyIosTests/AppBarSubtreeTests -resultBundlePath ../native-reproduction.xcresult
```

Result paths must be new when reproducing; do not overwrite historical failures.
From `T/application`, build the separate fixture using the existing Flutter Zero
installation, then install only that app on the authorized simulator:

```sh
/Users/binemmanuel/.natively/runtimes/0.1.0-c61ae743ad8c7cf5ebd3152dd62442708f9987c7-f98b486b54eb4fa6237be0c29842fd0ef5c76412/flutter-zero/bin/flutter build ios --simulator --debug --no-pub
xcrun simctl install 21D1D23A-4F67-45D6-8002-4522F9BC3403 build/ios/iphonesimulator/Runner.app
```

From `T`, build the independent reference/public input driver:

```sh
xcodebuild build-for-testing -project driver/Control.xcodeproj -scheme Control -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' -derivedDataPath driver-build -parallel-testing-enabled NO IPHONEOS_DEPLOYMENT_TARGET=26.0
xcodebuild test-without-building -project driver/Control.xcodeproj -scheme Control -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' -derivedDataPath driver-build -parallel-testing-enabled NO -collect-test-diagnostics never -only-testing:ControlTests/ControlTests/testAfterLight -only-testing:ControlTests/ControlTests/testAfterDark -only-testing:ControlTests/ControlTests/testAfterLarge -only-testing:ControlTests/ControlTests/testApplicationDisabledInput -resultBundlePath application-reproduction.xcresult
xcodebuild test-without-building -project driver/Control.xcodeproj -scheme Control -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' -derivedDataPath driver-build -parallel-testing-enabled NO -collect-test-diagnostics never -only-testing:ControlTests/ControlTests/testReferenceLight -only-testing:ControlTests/ControlTests/testReferenceDark -only-testing:ControlTests/ControlTests/testReferenceLarge -only-testing:ControlTests/ControlTests/testReferenceDisabledInput -resultBundlePath reference-reproduction.xcresult
```

`native-reference/` retains the task-owned driver project, Swift reference and
input tests. The reference uses public UIButton/Configuration APIs, native fitting
and defaults, with the same explicit content inputs. Its native toolbar structural
allocation is not an oracle for Natively's Dart outer layout. Compare body painted
content/fitting and use the independent native fitting tests for exact dimensions.
Screenshots come from XCTest attachments; export using `xcrun xcresulttool export
attachments --path <result> --output-path <directory>`. Contact sheets crop/scale
only; manifests identify originals. No generated mockups.

## Android offline build and input

From `T/application/android`:

```sh
./gradlew --offline --no-daemon :app:testDebugUnitTest --tests com.natively.android.NativeButtonTypographyTest --tests com.natively.android.NativeButtonIconMetricsTest :app:assembleDebug
```

From `T`:

```sh
adb -s emulator-5554 install -r application/build/app/outputs/flutter-apk/app-debug.apk
ruby android-input.rb
```

The Ruby driver uses public adb input and UIAutomator descriptions, actual center
taps, application-local activity modes and per-action count assertions. It does
not change system theme/font scale or touch another automation session. Its
`--references-only` option reruns only the independent controls. Retained activity
classes/manifest entries are listed in the provenance manifest. Their settings
select light, dark or scalar fontScale 1.8 without changing device settings.

The independent MaterialButton reference uses the same effective pixel font input
as Natively's already-declared scalar text-scale contract. Android 14 nonlinear
SP behavior is not claimed. The superseded nonlinear reference captures are
excluded from matched larger-text comparison, not evidence of a production bug.

## Before/after provenance

`checks/owned-dart.diff` and `checks/owned-native.diff` are the exact owned production
deltas against the two pre-task source files. The baseline binary/source hashes
and final source inventory are retained separately. Before checks ran against
those unchanged pre-task files; restoring/reversing this patch in the real dirty
checkout is not part of reproduction. Use a disposable source copy for the
failing-before cases. Full result bundles/build products remain disposable in T;
compact logs, original images, checksums and source fixtures are retained here.

## Exact final result provenance

- `native-final-scaled.xcresult`:33 native tests, final copied source.
- `application-scaled-final.xcresult`:4 actual application cases, final verified build.
- `reference-scalar-final.xcresult`:matched UIKit larger-text reference; light/dark
  reference runs and disabled input are additionally retained in earlier named logs.
- `checks/app-scaled-build-verified.log`:the final fixture build. The preceding
  `app-scaled-build.log` is excluded because its preceding source-copy failed.
- `checks/native-scaled-before.log`:six independent failed comparisons, followed
  by the passing `native-final-scaled.log`; no production timings were adjusted.

To inspect the final result summary without running a target:

```sh
xcrun xcresulttool get test-results summary --path native-final-scaled.xcresult
xcrun xcresulttool get test-results summary --path application-scaled-final.xcresult
```

Run these from `T`. Full result bundles remain disposable; retained compact logs,
original attachment metadata, fixtures and SHA256 checksums do not depend on a
result bundle being committed. `checks/android-input-results.json` is append-only:
the last three reference entries use the corrected scalar input; earlier nonlinear
large-reference results are historical and excluded from matched scale claims.

## Fresh iOS27 follow-through and menu state colors

The owner subsequently authorized iOS27. Repeat the existing application/reference
commands with destination `394B2939-328F-412D-9199-74C45E9164E6`, a new result path,
and the retained scene-based reference. Its build uses
`IPHONEOS_DEPLOYMENT_TARGET=26.0`; that is a disposable reference setting, not a
framework OS-floor change. Final results in T:
`ios27-application-reference-final.xcresult` (application4 pass, initial reference4
launch failures) and `ios27-reference-final.xcresult` (corrected reference4 pass).
Retained logs and `evidence/ios27-attachments.json` distinguish the two. The first
reference scene build failure is preserved as `ios27-reference-scene.log`.

The additional MenuItemButton request has its own
[commands, snapshots and native-reference results](menu-state-colors/README.md).
Its 279-pass focused Dart run supersedes the earlier278 count while retaining that
historical log. Menu presentation and descriptor behavior did not change.
