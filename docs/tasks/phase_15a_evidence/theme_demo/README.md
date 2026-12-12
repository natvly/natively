# Shared Dart theme demo — focused smoke evidence

Recorded 2026-10-09, on `phase/15-theme-adaptive-design`. This follow-up runs
the actual [public Dart demo](../../../../example/counter/lib/theme_demo.dart)
on both platforms. The [instrumented iOS fixture](../../../../example/counter/lib/theme_acceptance.dart)
and the [completed Stage 1 acceptance record](../../phase_15a_theme_foundation_preimplementation.md#11-stage-1-implementation-and-acceptance--2026-10-09)
retain their separate evidence paths.

## Targets and launch

Run from `example/counter`, sequentially:

```sh
../../bin/natively run -d A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B -t lib/theme_demo.dart
../../bin/natively run -d emulator-5554 -t lib/theme_demo.dart
```

- iOS: existing iPhone 17 Pro simulator, iOS 26.0,
  `A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B`, app `com.natively.example.counter`.
  CLI observed `Launching lib/theme_demo.dart on iPhone 17 Pro in debug mode...`;
  generated Xcode configuration also named this absolute Dart target. Build and
  installation succeeded before the external UI test relaunched the installed app.
- Android: existing Pixel_9_Pro AVD, API 36 arm64-v8a, `emulator-5554`,
  app `com.natively.counter`. CLI observed
  `Launching lib/theme_demo.dart on sdk gphone16k arm64 in debug mode...`;
  build/install succeeded. The title, labels and controls in the captured UI
  identify this demo, rather than `main.dart` or a native substitute fixture.
- Both used the configured Flutter Zero runtime
  `0.1.0-851a7be53b09c99a7ca52a5f32e5b627592ba1de`. No dependency or SDK change.

## Finite sequence and observed results

Both platforms passed each row. Every row includes the local amber card and
the separate ambient text below it. After tapping **Increment**, `Count: 1`
survived all appearance and mode changes.

| Action / checkpoint | System label | Selected label / rendered palette | Count | iOS screenshot | Android screenshot |
|---|---|---|---|---|---|
| Launch in System, OS light | light | light | 0 | [initial](ios-initial-light.png) | [initial](android-initial-light.png) |
| Tap Increment; OS dark | dark | dark | 1 | [dark](ios-system-dark.png) | [dark](android-system-dark.png) |
| OS light | light | light | 1 | [light](ios-system-light.png) | [light](android-system-light.png) |
| Tap Light; OS dark | dark | light | 1 | [explicit light](ios-explicit-light-os-dark.png) | [explicit light](android-explicit-light-os-dark.png) |
| Tap Dark; OS light | light | dark | 1 | [explicit dark](ios-explicit-dark-os-light.png) | [explicit dark](android-explicit-dark-os-light.png) |
| Tap System, OS still light | light | light | 1 | [System again](ios-return-system-light.png) | [System again](android-return-system-light.png) |

The original full-resolution PNGs show the rendered interface. Visual inspection
and [pixel observations](rendered_pixels.json) confirm all twelve captures:
light body background RGB `(240,245,255)` with dark text `(24,43,73)`; dark body
with those colours reversed; local amber `(255,227,161)` and brown text
`(89,55,0)` remain scoped. Pixel counts describe captured images, not native
object identity or measurement work.

## External driving and settings restoration

iOS uses the existing [external UI harness](../../../../tool/ios_navigation_control/ControlTests.swift),
with one new `testNativelyThemeDemoSmoke` method. It taps the installed app's
visible Buttons through XCUITest and changes real simulator system appearance
through [`XCUIDevice.appearance`](https://developer.apple.com/documentation/xcuiautomation/xcuidevice/appearance-swift.property).
No app environment injection or native property editing occurs.

From repository root, after installing the Dart demo:

```sh
xcodebuild test -project tool/ios_navigation_control/Control.xcodeproj \
  -scheme Control \
  -destination 'platform=iOS Simulator,id=A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B' \
  -only-testing:ControlTests/ControlTests/testNativelyThemeDemoSmoke \
  -resultBundlePath /tmp/natively-theme-demo-ios-20261009.xcresult
```

Result: **1 test, 0 failures**, 22.125 seconds. [Build/test output](ios-smoke.txt)
contains all six checkpoints; screenshots were exported unchanged from its
XCTest attachments. The harness saves/restores appearance with `defer`.
Independent `simctl ui ... appearance` queries before and after reported **light**.

Android uses `adb -s emulator-5554` for every operation. UIAutomator dumps
identify actual clickable controls; `input tap` uses their observed bounds,
recorded in [the smoke output](android-smoke.txt). Genuine OS changes use:

```sh
adb -s emulator-5554 shell cmd uimode night yes
adb -s emulator-5554 shell cmd uimode night no
```

The single finite sequence completed without a failed checkpoint. Matching
`android-*.xml` UI dumps accompany all six screenshots, captured with
`exec-out screencap -p`. Initial and restored `cmd uimode night` both reported
**no**. No font, accessibility or animation preference was changed. The same app
process remained running throughout; that observation is not a native-view
identity assertion.

A later redundant read-only Android settings query produced no output and its
own client process was terminated. The immediate post-sequence restoration query
had already succeeded; the stalled repeat is not reported as a passing check.

## Scope, checks and ownership

Existing abstractions inspected:
- NativeApp selection; NativeTheme/NativeThemeData inheritance and token lookups;
  MediaQuery platform brightness; State/ValueKey identity.
- Existing Button, Text/TextStyle, Container/BoxDecoration, SafeArea, Padding,
  Row/Column/Expanded/SizedBox composition.

Reason a new abstraction is necessary:
- No new framework abstraction. App-local widgets separate mode selection,
  counter state and local token consumers for readability.

Ownership analysis:
- Dart owns: demo mode choice and counter state.
- Natively owns: existing theme selection, inherited dependencies, reconciliation
  and layout/property propagation.
- Native platform owns: visible native control interactions and OS appearance.
Platform requirement being satisfied: genuine OS appearance reaches the app,
while explicit application selection determines its palette.
Why existing ownership is insufficient: it is sufficient; no new coordination
or environment channel is needed.

Flutter API verified: reuse the completed Stage 1 audit in the linked record;
Flutter baseline: **3.47.2 / Dart 3.13.2**. Intentional deviations: the existing
experimental NativeTheme subset, explicit text styling and existing native Button
defaults remain unchanged. No public API is added or reclassified.

Focused checks: demo analysis **no issues**; final Dart format **1 file, 0 changes**;
`git diff --check` passed; **113 relative file links, 0 missing** across the
example guide, task record and this evidence guide. `theme_acceptance.dart`
remains unchanged (SHA-256 `2cc4274a73a481f80a113c6626331dd0ac48bed19b43f6090350c3aa7777a13b`).
No framework defect surfaced and no production framework/native-host fix was made.
Exact native identity and measurement counts retain their earlier acceptance
evidence; accessibility, typography and reload/restart suites were not rerun.
Native Buttons keep their existing styling, and system chrome is outside this
demo's body-theme slice. No requested smoke checkpoint remains unverified.

Stop after this example and smoke check. Root NATE v3 (192 bytes), route NATE v2
(176 bytes), mutation v5, native/environment ownership and approved linear-scaling
limitations are unchanged. No staging, commit, push, Stage 2 or Stage 3 work.
