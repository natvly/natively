# Button label / native disabled state — accepted evidence

**COMPLETE: owner-approved experimental correction only**, 2026-10-11.
See the [implementation record](../stage_2_button_label_disabled_preimplementation.md),
[exact reviewed files](changed_files.json) and [SHA-256 ledger](SHA256SUMS).
No staging, commits or push. Historical Phase 15 evidence is preserved.

## Results and provenance

| Layer | Final evidence | Outcome |
|---|---|---|
| Dart API/state plus affected control/projection tests | [Focused run](checks/dart-tests.txt), [four final added cases](checks/dart-final-tests.txt), [Counter projection fixtures](checks/counter-projection-tests.txt) | 15 distinct passes; four rerun cases counted once; seven compile fixtures inside two API cases. Counter fixtures are deterministic Dart evidence. |
| iOS host | [Corrected host run](checks/ios-host-corrected.txt) | 2 tests, 0 failures; macOS non-UIKit test layer. |
| Android host | [Gradle run](checks/android-host.txt), [JUnit XML](android/host-tests.xml) | 2 tests, 0 failures. |
| iOS genuine public touch / native inspection | [Mounted transcript](checks/ios-mounted-test.txt), [external transcript](checks/ios-ui-test.txt), [mounted summary](ios/mounted-summary.json), [UI summary](ios/ui-summary.json) | One flow: 1 mounted test/0 failures/52.735 s; 1 external test/0 failures/38.821 s. |
| Android genuine public runtime | [Instrumentation transcript](checks/android-public-test.txt), [measured observations](android/observations.json), [log](android/logcat.txt), [removal screenshot](android/removed.png) | 1 test/0 failures/10.387 s; test-method entry recorded. |
| Native test environment | [Independent pre-launch health](checks/android-health.json), [AVD](android/avd-config.txt), [actual renderer](android/renderer.json), [restored settings](checks/text-settings-restored.json) | Responsive API 36 control; font scale 1.3 and iOS XXXL during flows, original settings restored. |
| ABI / architecture / hygiene | [ABI](checks/abi.txt), [architecture](checks/architecture.txt), [hygiene](checks/hygiene.txt) | 6 golden cases, 12 packages/0 violations, six hygiene suites/0 violations. |
| Analysis / formatting | [Affected analysis](checks/affected-analysis.json), [final workspace analysis](checks/analysis-final.txt), [canonical formatting](checks/format-final.txt), [44 affected files](checks/affected-format-final.txt) | Affected scopes clean. Two unrelated signup warnings remain; whole-workspace strict analysis is not green. Formatting passes. |
| Documentation / preservation | [Links and whitespace](checks/documentation.json), [entry comparison](checks/preservation.json), [checksum verification](checks/checksum-verification.json) | Local references and whitespace pass; unrelated work/head/index retained; all ledger entries verify. |

[Mounted attachments](ios/mounted/manifest.json) identify the eleven-phase native
JSON. [UI attachments](ios/ui/manifest.json) identify ten measured screenshots,
including disabled before/after a genuine tap. UIKit preserves native ID 7 and
its parent/sibling while flags/label change. Android preserves ID 7 and the same
native bounds/accessibility state through five retained observations; covered
input and removal add two more samples. Final counters are Old=1/New=2.
Both layers assert retained sibling/parent objects and listener/registry cleanup.

The shared [public Dart demo](../../../example/counter/lib/button_demo.dart) uses
dedicated private widget classes, existing Router/Scaffold and finite-sized
buttons. Input comes from XCUITest or Android touchscreen MotionEvents using
actual measured bounds. Callback activation is never directly invoked by the
native acceptance. Removal-only host dispatch checks event absence; deterministic
Dart dispatch separately proves the existing inactive-route gate.

## Exact commands

From repository root unless a different working directory is stated. The
existing `natively` executable is `/Users/binemmanuel/.pub-cache/bin/natively`;
ADB is `/Users/binemmanuel/Library/Android/sdk/platform-tools/adb`.

```sh
dart test packages/natively/test/button_public_api_test.dart packages/natively_widgets/test/button_state_test.dart packages/natively_widgets/test/native_controls_test.dart --reporter expanded
dart test packages/natively_widgets/test/button_state_test.dart packages/natively/test/button_public_api_test.dart --reporter expanded
dart test test/native_integration/ios_counter_vertical_slice_test.dart test/native_integration/android_counter_vertical_slice_test.dart --reporter expanded
swift test --package-path native/ios --filter 'NativelyIosTests.testButtonEnabled'
dart test test/abi/cross_language_abi_test.dart --reporter expanded
dart run tool/format.dart --check
dart analyze --fatal-infos
dart run tool/verify_architecture.dart
dart run tool/verify_hygiene.dart
git diff --check
```

Affected analysis additionally ran `dart analyze --fatal-infos` for each of
`packages/natively_widgets`, `packages/natively`, `test`, `benchmark` and
`example/counter`. The affected-format transcript checks the 40 migration paths
plus the four changed/new Dart API/demo/test sources, with
`dart format --output=none --set-exit-if-changed`.

From `example/counter`:

```sh
natively build apk --debug --target lib/button_demo.dart
natively build ios --simulator --debug --target lib/button_demo.dart
xcodebuild build-for-testing -workspace ios/Runner.xcworkspace -scheme Runner -destination 'platform=iOS Simulator,id=A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B' -parallel-testing-enabled NO
xcodebuild test-without-building -workspace ios/Runner.xcworkspace -scheme Runner -destination 'platform=iOS Simulator,id=A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B' -parallel-testing-enabled NO -only-testing:RunnerTests/RunnerTests/testButtonLabelDisabledMountedInspection -resultBundlePath /tmp/natively-button-ios-mounted.xcresult
```

Run the external driver once the mounted transcript reports
`BUTTON_INSPECTION_READY`, while that test is still active. From repository root:

```sh
xcodebuild build-for-testing -project tool/ios_navigation_control/Control.xcodeproj -scheme Control -destination 'platform=iOS Simulator,id=A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B' -parallel-testing-enabled NO
xcodebuild test-without-building -project tool/ios_navigation_control/Control.xcodeproj -scheme Control -destination 'platform=iOS Simulator,id=A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B' -parallel-testing-enabled NO -only-testing:ControlTests/ControlTests/testNativelyButtonLabelDisabled -resultBundlePath /tmp/natively-button-ios-ui.xcresult
```

From `example/counter/android`, with the existing Java 17 runtime:

```sh
JAVA_HOME=$(/usr/libexec/java_home -v 17) ./gradlew :app:testDebugUnitTest --tests 'com.natively.android.NativelyAndroidHostTest.testButtonEnabled*' --no-daemon
JAVA_HOME=$(/usr/libexec/java_home -v 17) ./gradlew :app:assembleDebugAndroidTest --no-daemon
```

From root, after the independent health check, APK build and test build:

```sh
adb -s emulator-5562 install -r example/counter/build/app/outputs/flutter-apk/app-debug.apk
adb -s emulator-5562 install -r example/counter/build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk
adb -s emulator-5562 shell am force-stop com.natively.counter
adb -s emulator-5562 shell am instrument -w -r -e class 'com.natively.android.CounterAcceptanceTest#buttonLabelDisabledPublicDemo' com.natively.counter.test/androidx.test.runner.AndroidJUnitRunner
```

Build, install and APK hash transcripts are under `checks/`. Full local xcresult
bundles remain in `/tmp`; portable summaries/attachments are retained here rather
than committing generated app binaries or build directories.

## Historical failures and exclusions

[Tests before migration](checks/tests-before.txt) fail to load against the old
API. [Old host validator](checks/ios-host-before.txt) rejects Button enabled.
[First Swift build](checks/ios-host.txt) fails because the non-UIKit test shim
lacks `isEnabled`; the corrected host run passes. The temporary migration tool's
initial analyzer API mismatch and early unmigrated caller compile failures are
described in the task record; not every transient tool error has a separate log.
[Initial analysis](checks/analysis.txt) includes the now-corrected null-aware
element lint. The final equivalent callback-map spelling is covered by the four
rerun added cases; native owners/behaviour did not change after native acceptance.
[Affected format baseline](checks/migration-format-baseline.txt) proves the
missing terminal newline existed before migration; its correction is formatting
only. These failures are not represented as final passes.

Final review found that the two existing Counter fixtures still expected only
the button title in the initial property projection. Their expected batch and
snapshot now include `enabled=true`; both focused cases pass, retaining the
single-property increment update and identity assertions. No old native
acceptance programme was repeated for these deterministic expectations.

Existing `.gitignore`, ADR-0036/motion work, blocked AppBar investigation,
ignored navigation/signup work and accepted evidence are byte-preserved against
the entry snapshot. Build-generated `.cxx`, Swift `.build` and iOS Flutter
metadata differences are recorded and excluded. No generated binary/cache is
part of the reviewed path set. The manifest excludes its own hash; SHA256SUMS
covers that manifest as well. The ledger and final checksum-verification report
exclude their own hashes to avoid self-reference.

No intrinsic Button sizing, Flutter button family/content/style/focus facade,
AppBar integration or full native Button typography scaling is claimed. No ABI,
layout/navigation ownership or dependency changes. Stop after this correction.
