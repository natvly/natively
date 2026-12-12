# iOS navigation control and touch acceptance

This independent UIKit app records the visible-bar interactive-pop reference on
the iOS 26.0 iPhone 17 Pro Max simulator. Its tests also drive the installed
Counter example through real XCUITest touches. It is evidence, not a Natively
runtime component.

Use the iOS 26.0 iPhone 17 Pro Max simulator ID for `IOS_SIMULATOR_ID`:

```sh
xcodebuild test -project tool/ios_navigation_control/Control.xcodeproj \
  -scheme Control \
  -destination "platform=iOS Simulator,id=$IOS_SIMULATOR_ID" \
  -only-testing:ControlTests/ControlTests/testVisibleBar \
  -only-testing:ControlTests/ControlTests/testHiddenBar
```

Run the public example before its corresponding touch test:

```sh
cd examples/counter
natively run -d "$IOS_SIMULATOR_ID" -t lib/navigation_public_main.dart
```

In another shell, from the repository root:

```sh
xcodebuild test -project tool/ios_navigation_control/Control.xcodeproj \
  -scheme Control \
  -destination "platform=iOS Simulator,id=$IOS_SIMULATOR_ID" \
  -only-testing:ControlTests/ControlTests/testNativelyNoChromeInteractiveFallback \
  -only-testing:ControlTests/ControlTests/testNativelyRTL
```

For the editor, cancellation, and exactly-once route-result check, install
`lib/navigation_interactive_acceptance_main.dart` instead and run
`testNativelyEditorCancellationAndResult`. The test expects a visible keyboard
and preserved editor text after cancellation, then one result completion after
commit. `testNativelyAcceptanceMidHold` holds a real swipe for visual capture.

The `-NativelyAcceptanceRTL` launch argument belongs only to the Counter
example's acceptance harness. It forces UIKit view semantic direction for the
RTL gesture test; it is never used by normal app launches.

The `-custom` control mode compared public `UIScreenEdgePanGestureRecognizer`
with `UIPanGestureRecognizer` under the same synthesized drag. On the tested
simulator, the edge recognizer received the touch but did not begin, while the
pan began. Natively therefore uses a pan admitted only from a 32-point-or-less
leading-edge strip on this configuration.

## Repeatable push-latency capture

Run the public example with `--dart-define=NATIVELY_NAV_BENCH=true`. That opt-in
prints `NAV_BENCH_CALLBACK_US` at the actual Dart button callback. In another
shell, record the same simulator with `xcrun simctl io "$IOS_SIMULATOR_ID"
recordVideo --force /tmp/natively-push.mov`, then run
`testNativelyPublicPushOnly`. Stop recording after the detail route is visible.
Use the first movie frame that visibly contains destination content for the
tap-to-first-visible-frame estimate; do not substitute a display-link callback
or terminal transaction settlement for a visible pixel. Compare the callback
timestamp with the movie capture clock, and report frame-rate/capture-clock
uncertainty. Repeat from a settled home route rather than mixing queued pushes
with clean pushes.

For the UIKit control, record the same simulator and run
`testVisibleBarPushBench`. Its opt-in `CONTROL_BENCH_CALLBACK_US` marker is
emitted by the control button action. Both are debug-simulator measurements;
profile or release performance requires a real device and must be labelled
separately. The control has a visible UIKit navigation bar, so it is a timing
reference rather than a geometry-identical substitute for Natively's
no-chrome route.


## Sheet-owned AppBar regression

Run Counter with `lib/app_bar_sheet_main.dart`, then select
`ControlTests/ControlTests/testNativelySheetAppBar` on the same simulator. This
fixture keeps the user-edited `icon_button.dart` untouched. The driver opens the
sheet, checks its own bar and SafeArea body, expands its detent with a drag,
closes through its action, reopens and swipe-dismisses, then opens/closes again.
The scene-hosted `RunnerTests` sheet-chrome methods independently inspect native
identity, safe areas, detents, release and failed-preparation restoration.
