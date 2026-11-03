# Reproduce the identity correction checks

From the repository root, use the pinned Dart SDK:

```sh
/Users/binemmanuel/Projects/flutter-3.47.2-oracle/bin/cache/dart-sdk/bin/dart test packages/natively_widgets/test/circular_progress_test.dart
```

Run full `dart test` in natively_widgets, natively_layout, natively_ffi and, separately,
natively. The broader publication results must be attributed to the current shared
checkout, not to this correction. The task report records the earlier two failures
separately. Never change their assertions or publication behavior for this task.

The separate fixture is `identity_main.dart`. Existing constructor/API behavior is
unchanged. It updates the same keyed body and passive AppBar status through:

| Steps | Configuration |
| --- | --- |
| 0–3 | no padding → directional7/11/13/17 → all2 → clear |
| 4–6 | tight48 → tight56 → clear constraints |
| 7–12 | both set → padding changed → constraints changed → only padding → only constraints → both clear |
| 13–15 | directional padding RTL → LTR → clear |
| 16–18 | wavy + large + explicit color → numeric.5 → clear all styling/value |
| 19 | explicit progress key replacement |

Android displays native determinate progress at17; UIKit still displays activity.
The explicit semantics value always describes the application step.

## Android mounted application

From `examples/counter/android` (substitute an absolute TASK path):

```sh
./gradlew :app:assembleDebug :app:assembleDebugAndroidTest \
  -I /ABSOLUTE/TASK/reference/identity-tests.gradle \
  -Ptarget=/ABSOLUTE/TASK/reference/identity_main.dart
adb -s emulator-5554 install -r ../build/app/outputs/apk/debug/app-debug.apk
adb -s emulator-5554 install -r ../build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk
adb -s emulator-5554 shell am force-stop com.natively.counter
adb -s emulator-5554 shell am instrument -w -r \
  -e class com.natively.android.CircularProgressIdentityAcceptanceTest \
  com.natively.counter.test/androidx.test.runner.AndroidJUnitRunner
```

Wait for build completion before installing. The init script includes only the
task-local driver and the existing native reference resources. It changes no
example source/Gradle file. The test uses actual pointer events to the mounted
button and asserts retained Java object and native drawable identity. Pull captures
from `/sdcard/Android/data/com.natively.counter/files/progress-identity`. Capture
logcat tag PROGRESS_IDENTITY. Native View.draw pixel comparisons verify motion;
MDC's inherited isRunning is not the cycle animator.

## UIKit mounted application

XcodeBuildMCP was not available in this session. The native Xcode test runner used
the existing approved26.4 simulator. Make a disposable copy outside the repository
of `examples/counter/ios` with ditto. In **that copy only**:

1. Replace RunnerTests/RunnerTests.swift with this directory's IdentityTests.swift.
2. Change project.pbxproj's `../../../native/` source references to absolute paths
   to this repository's native directory; quote those paths, which contain spaces.
   All other project settings remain as copied from the owner's current project.
3. Keep Generated.xcconfig's Flutter application/package configuration pointing to
   the existing example; override only FLUTTER_TARGET on the command line.

```sh
xcodebuild test \
  -project /tmp/natively-progress-identity/ios/Runner.xcodeproj \
  -scheme Runner \
  -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' \
  -derivedDataPath /tmp/natively-progress-identity-ios-build \
  -parallel-testing-enabled NO \
  -only-testing:RunnerTests/IdentityTests/testMountedLayoutIdentity \
  FLUTTER_TARGET=/ABSOLUTE/TASK/reference/identity_main.dart
```

The hosted XCTest runs in the actual application, inspects native registry objects,
and sends native UIButton activation through the ordinary callback into Dart state.
It samples animation/visibility during relayout and requires settled animation.
Never allow automatic destination selection or parallel test clones. Do not create
or operate another device without owner approval.

Export final result attachments with `xcrun xcresulttool export attachments`.
The report's ios-mounted.log records the precise final result path. Review boards
use the existing read-only `docs/tasks/app_bar_composition_2026-11-03/evidence/assemble_review.swift`
with the retained JSON recipes. Recreate after pulling/exporting originals; their
local paths and SHA256 hashes are recorded in the review manifests. No Python.
