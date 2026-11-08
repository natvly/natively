# Disposable native comparison reproduction

Use the existing approved simulator only:
`394B2939-328F-412D-9199-74C45E9164E6`. No test cloning/parallel devices.
The source files in this folder are executed-source snapshots, not production code.

The manual-frame hypothesis used LiveProbe.swift.txt. Copy it to the existing
`/tmp/chat-oldest-native-probe/LiveProbe.swift`, preserve the archived Info.plist,
then compile into the existing disposable application:

```sh
probe_sdk=$(xcrun --sdk iphonesimulator --show-sdk-path)
xcrun swiftc -parse-as-library -sdk "$probe_sdk" -target arm64-apple-ios17.4-simulator /tmp/chat-oldest-native-probe/LiveProbe.swift -o /tmp/chat-oldest-native-probe/KeyboardProbe.app/KeyboardProbe
codesign --force --sign - /tmp/chat-oldest-native-probe/KeyboardProbe.app
xcrun simctl install 394B2939-328F-412D-9199-74C45E9164E6 /tmp/chat-oldest-native-probe/KeyboardProbe.app
```

The existing external Control test target imports XCTest and UIKit. The archived
excerpt contains the executed comparison methods. Run one at a time:

```sh
xcodebuild test -project /tmp/natively-chat-ui/Control.xcodeproj -scheme Control -destination 'platform=iOS Simulator,id=394B2939-328F-412D-9199-74C45E9164E6' -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 -collect-test-diagnostics never -only-testing:ControlTests/ControlTests/testOldestNativeManualBefore
```

Repeat with testOldestNativeManualLive, testOldestNativeManualLongBefore and
 testOldestNativeManualLongLive. The driver launches --oldest --manual-frame,
optionally --long and --live, taps/types into the native editor, verifies an open
keyboard, then drags its finger coordinate from (200,220) down to (200,920), holds
0.2 seconds and releases. These are real UI input events for native motion, not a
production gesture/keyboard replay mechanism. Drivers do not claim cancellation.

After each launch, save Documents/geometry.jsonl before the next one truncates it:

```sh
probe_data=$(xcrun simctl get_app_container 394B2939-328F-412D-9199-74C45E9164E6 dev.natively.chat.keyboardprobe data)
cp "$probe_data/Documents/geometry.jsonl" /tmp/native-comparison-saved.jsonl
```

For the earlier frame/inset four drivers, use Probe.swift.txt and methods
 testOldestNativeFrameShort/FrameLong/InsetShort/InsetLong. Their display sampler
also updated inset in the inset variant; these are negative comparisons, not a
proposed production callback owner. The later LiveProbe sample's display path is
strictly read-only. testNativeViewportFrameVersusBounds is a detached idle setter
comparison. testNativeViewportOcclusionInset intentionally fails four assertions;
do not report that rejected alternative as passing.

The 72.548-second movie's chronological variants are manual-frame short baseline,
short live, long baseline, long live. Dense baseline/preserved sheets extract
seconds15–19 and32–36 respectively at4fps and220-pixel width; they are not exact
shared gesture-time overlays. Full-sheet timestamps refer to the movie. All traces
have per-launch relative clocks. The recorder has its own later start.
