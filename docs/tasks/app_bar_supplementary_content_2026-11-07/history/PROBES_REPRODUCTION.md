# Reproducing the bounded contract evidence

These are disposable comparisons, not production architecture. Use an already
approved, free target. None of the commands creates/clones a device or downloads
a simulator runtime. Existing local SDK/build caches were used for the recorded
runs. Device IDs below identify the approved targets used in this task, not a
permission to operate another device.

## UIKit build and manual comparison

From the repository root, build into a temporary directory:

```sh
task_native="$PWD/docs/tasks/chat_example_2026-11-07/native"
probe_build=/tmp/chat-contract-probe
mkdir -p "$probe_build/ContractsProbe.app"
cp "$task_native/ContractsInfo.plist" "$probe_build/ContractsProbe.app/Info.plist"
cp "$task_native/ExistingSubtreeSlot.swift.txt" "$probe_build/ExistingSubtreeSlot.swift"
xcrun --sdk iphonesimulator swiftc -parse-as-library \
  -target arm64-apple-ios17.4-simulator \
  -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" \
  "$task_native/ContractsProbe.swift" "$probe_build/ExistingSubtreeSlot.swift" \
  -o "$probe_build/ContractsProbe.app/ContractsProbe"
codesign --force --sign - "$probe_build/ContractsProbe.app"
```

The slot fixture is the verbatim class extracted from
`native/ios/Sources/NativelyIos/NativelyIosHost+AppBarContent.swift`, with UIKit
import and a minimal NativelyValue.doubleValue declaration. No production host
was edited for these probes. Compare the fixture with its owning source before
reusing it after framework changes. It tests native fitting of that class; it
does not execute Dart subtree callbacks or native route reconciliation.

On the approved, booted iOS 27 simulator:

```sh
xcrun simctl install 394B2939-328F-412D-9199-74C45E9164E6 \
  /tmp/chat-contract-probe/ContractsProbe.app
xcrun simctl launch 394B2939-328F-412D-9199-74C45E9164E6 \
  dev.natively.chat.contractsprobe --existing-slot
```

Launch writes 24 native text comparisons and nine stretch images into the app's
Documents directory. Tap Open comparison, Record, Large, Record, Narrow, Record,
RTL, Record, Clear, Record for the retained header sequence. A separate fresh run
uses Large → Bounded → Record → Narrow → Record to test the native fitting limit.
Bounded is a disposable constraint experiment; its result is not a production fix.
Use `simctl get_app_container <approved-id> dev.natively.chat.contractsprobe data`
to locate the JSON/PNG output. Omit --existing-slot for the initial direct-view
comparison. The UIKit app owns no Chat conversation or editor data.

`native/ContractsUITests.swift` retains the executed XCTest driver. It was copied
into the existing disposable `/tmp/natively-chat-ui/ControlTests.swift` harness.
Recorded invocations use that harness's Control scheme, the exact destination ID,
`-parallel-testing-enabled NO` and
`-maximum-concurrent-test-simulator-destinations 1`; no automatic destination was
selected. Test/result paths are recorded in CONTRACT_PROBES.md and copied logs.
The original Chat UI driver remains `ChatUITests.swift` in this task directory.

`native/PaintComparison.swift <paint-directory> <output.png>` assembles the six
retained 120-wide/1.6× paint pairs for inspection. It changes no source image.

## Android independent native controls

The recorded temporary Gradle project is `/tmp/chat-android-contract-probe`:

- native/settings.gradle.kts → settings.gradle.kts
- native/build.gradle.kts → build.gradle.kts (AGP 9.1.1)
- native/contracts-app.gradle.kts → app/build.gradle.kts (Java 17, SDK 36)
- native/ContractsAndroidManifest.xml → app/src/main/AndroidManifest.xml
- native/ContractsActivity.java →
  app/src/main/java/dev/natively/chat/contractsprobe/ContractsActivity.java
- generated stretch.9.png → app/src/main/res/drawable-mdpi/stretch.9.png

Create the original diagnostic resource and build using the existing wrapper:

```sh
swift docs/tasks/chat_example_2026-11-07/native/MakeStretchFixture.swift \
  /tmp/chat-android-contract-probe/app/src/main/res/drawable-mdpi/stretch.9.png
examples/chat/android/gradlew -p /tmp/chat-android-contract-probe assembleDebug
adb -s emulator-5554 install -r \
  /tmp/chat-android-contract-probe/app/build/outputs/apk/debug/app-debug.apk
adb -s emulator-5554 shell am start \
  -n dev.natively.chat.contractsprobe/.ContractsActivity
adb -s emulator-5554 exec-out run-as dev.natively.chat.contractsprobe \
  cat files/text.json
```

The app writes text.json, stretch.json and three PNGs to its private files folder.
The final source and APK say 24 paragraphs; the first build's completion label
mistakenly said 48. The final rebuild/rerun replaced JSON from the same 24 cases.
Only density 3 was checked freshly on Android; iOS checks image scales 1/2/3.

## Pinned Flutter and scheduling

The pinned SDK is `/Users/binemmanuel/Projects/flutter-3.47.2-oracle`, commit
d3b14c876900e553bc736ca19295fc09e3853e8e. Copy
native/stretch_oracle_test.dart.txt to test/stretch_test.dart in the existing
temporary Flutter test project `/tmp/native-sizing-flutter-oracle`; run that SDK's
`flutter test test/stretch_test.dart`. This is an engine test with no device.
It verifies valid 96/240 destinations and the 16-unit centerSlice assertion.
It does not establish all image combinations or native platform conformance.

The scheduling probe uses the existing RuntimeSession/engine and runs with:

```sh
dart test test/unit/chat_environment_scheduling_probe_test.dart
```

Its latest 49-test combined invocation is retained in CONTINUATION_VALIDATION.md's
evidence log. It demonstrates ordering/coalescing and reversal, not continuous
keyboard latency in the actual Chat app. Reused native keyboard guide evidence
remains under evidence/continuation/native-keyboard/.
