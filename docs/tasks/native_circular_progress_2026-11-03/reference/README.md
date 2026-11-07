# Reproducing the focused evidence

These are the original capture instructions. The maintained RunnerTests methods
now require explicit XCTest-process opt-in flags; use the
[current hosted-test setup](../maintained-hosted-tests.md) before selecting them.
The archived observer remains byte-preserved historical source.

Run from the repository root unless another directory is named. These commands
reuse existing devices; do not substitute automatic simulator selection, cloning,
or device creation. The recorded Android target is `emulator-5554` (API36).
Recorded iOS destinations are `21D1D23A-4F67-45D6-8002-4522F9BC3403` (26.4) and
`394B2939-328F-412D-9199-74C45E9164E6` (27).

## Dart and independent wire/native checks

Run `dart test` from each of `packages/natively_ffi`, `natively_layout`,
`natively_native_model` and `natively_widgets`. The retained logs distinguish full
suites from the final focused circular-widget rerun. The pinned oracle uses
Flutter3.47.2 revision `d3b14c876900e553bc736ca19295fc09e3853e8e`:
The byte-preserved source is `flutter_progress_oracle_test.dart.txt`. The
maintained executable now has its own [Flutter package](../oracle/pubspec.yaml).
From the repository root, run all three task oracles with the exact pinned SDK:

```sh
dart tool/evidence/task_oracles.dart --flutter /tmp/avatar-flutter3472/bin/flutter
```

The runner validates Flutter/Dart versions and framework/engine revisions, then
resolves locked dependencies, analyzes and tests each isolated package. Override
the executable path for another checkout of that same pinned SDK. No device is
used. Do not run these oracles with Flutter Zero. See the
[repair provenance and validation](../../dart_analysis_2026-11-03/README.md) for
historical manifest path resolution; old evidence was not regenerated.

From `examples/counter/android`:

```sh
./gradlew :app:testDebugUnitTest \
  --tests com.natively.android.CircularProgressTest \
  --tests com.natively.android.CircularProgressWireTest \
  --tests com.natively.android.AppBarSubtreeTest \
  :app:assembleDebugAndroidTest
```

The isolated UIKit package used `Package.swift.txt` as its `Package.swift`, a
`Sources/NativelyIos` symlink to the repository's actual native source, and two
test-source symlinks in `Tests`: `CircularProgressTests.swift` and
`AppBarSubtreeTests.swift`. From that disposable package:

```sh
xcodebuild test -scheme NativelyProgressAcceptance \
  -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' \
  -derivedDataPath /tmp/natively-progress-ios-tests \
  -parallel-testing-enabled NO
```

Repeat with the explicit iOS27 ID and a separate derived-data directory. Isolation
avoids unrelated existing test discovery problems; it is not a second renderer.

## Actual application input

Build/install the counter example with `lib/circular_progress_main.dart` using
the existing Natively/Flutter Zero runner. Preserve the owner's source/project
edits. Install the Android instrumentation APK, then:

```sh
adb -s emulator-5554 shell am instrument -w -r \
  -e class com.natively.android.CircularProgressAcceptanceTest#mountedModesThemeOverflowAndInput \
  com.natively.counter.test/androidx.test.runner.AndroidJUnitRunner
```

The test restores the initial Android night-mode setting. It writes screenshots
under the app's external-files `circular-progress` directory and logs native
observations with `PROGRESS_VISIBILITY` and `PROGRESS_ACCEPTANCE` tags.

`talkback_input_driver.dart` is the exact temporary console driver used, copied
from the existing tooling driver with only its progress-test selection and import
path adapted. Invoke with `emulator-5554 OUTPUT_DIRECTORY avatar`. It enables the
already-installed TalkBack service, drives actual emulator touch input in response
to test markers, then restores accessibility settings. It does not create a device.
The retained result and event log record traversal to the disabled status and
double-tap nonactivation. This read-only tooling reuse did not modify migration
files.

For UIKit real input, a disposable copy of `tool/ios_navigation_control` used
`CircularProgressInputTests.swift` as `ControlTests.swift`; the repository tool
was not edited. Its appearance handshake uses `/tmp/progress7-appearance-dark`
and `-light`: an external `simctl ui EXISTING_ID appearance STYLE` sets the OS
appearance, then creates the corresponding `-done` file. Remove stale handshake
files before a rerun. Run `ControlTests/ControlTests/testCircularProgressActualInput`
with the explicit26.4 destination and `-parallel-testing-enabled NO`. The latest
result is `/tmp/natively-progress-ui-build/Logs/Test/Test-Control-2026.11.03_20-01-03-+0100.xcresult`.

From `examples/counter/ios`, the native application observer is:

```sh
xcodebuild test -workspace Runner.xcworkspace -scheme Runner -configuration Debug \
  -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' \
  -derivedDataPath /tmp/natively-progress-runner-visibility \
  -parallel-testing-enabled NO \
  -only-testing:RunnerTests/RunnerTests/testCircularProgressVisibilityAcrossNativePresentation
```

This observer invokes native button callbacks and native search presentation;
it is separate from the retained XCUI pointer/keyboard input evidence.

## Actual VM lifecycle

The Android `vmReloadRetainsProgressAndRestartReleasesIt` and iOS
`testCircularProgressLifecycleInspection` tests wait for actual VM-service work.
Attach Flutter Zero to the running fixture, change only its `Next value` label to
`Next value reload`, perform hot reload, then hot restart. The tests assert retained
native identity after reload and weak-reference release after restart. Restore
the source label afterward. Selecting these tests without the external VM steps
will time out; they do not simulate reload with ordinary widget updates.

## Captures and scope

UIKit application visuals are exported from the final XCUI result above. Android
application visuals and its side-by-side native comparison are from the preceding
passing input run7; run8 repeated the same input flow with added native visibility
observations. UIKit side-by-side pixels are from its independent native test run5.
These are fresh progress-specific evidence from this implementation session.
Accepted ADR-0045 generic hosting/refit evidence is reused separately, as identified
in the parent report. Native references, large-text clipping, overflow snapshots,
RTL and search captures were inspected. No assertion count substitutes for pixels.

Compact evidence and source SHA256 inventories accompany the report. They identify
the local candidate, not a commit, release, deployment or full acceptance verdict.

## Retained hosted observer without owner project edits

For reproduction from the scoped progress commit, replace only a disposable
copy's RunnerTests.swift with `ProgressLifecycleTests.swift`. It retains the two
progress-only hosted methods and their existing display-link observer from the
reviewed owner test file; that original file is excluded from the progress commit
and remains untouched. Keep the copy's source references pointed at the actual
native sources, as described in the identity task's reproduction notes.
