# Generic Scaffold bottom-spacing acceptance — 2026-10-10

Status: **PASS for the owner-approved spacing revision only**. See the
[contract and measurement table](../phase_15_scaffold_bottom_spacing_keyboard_motion_review.md#7-approved-spacing-correction-and-focused-acceptance--2026-10-10).
No motion, native-chrome or Phase 15E implementation acceptance is claimed.
Previous Phase 15B–15D evidence remains unchanged.

## Public application and independent measurements

All native observations use the actual shared
[Dart Scaffold demo](../../../example/counter/lib/scaffold_demo.dart). Body
**SafeArea: off** remains independent of the explicit bottom **Bar safe** toggle.
Top/bottom slots, floating action, resize and top extension retain their existing
defaults. The flow enables both bars, switches only bottom SafeArea, focuses the
visible native editor, shows the full software keyboard and hides it normally.

The Text native allocated height is checked against a separate intrinsic source:
iOS `ceil(UIFont.lineHeight)` at the Text's actual font; Android a separate
TextView measured with the actual typeface/text size, no font padding and the
same width. Slot D is independently confirmed by `H − I − body.bottom` and the
Text's origin: bare D=h; explicit SafeArea D=h+P.bottom. The text is single-line
at these widths. No historical fixed 48-high child substitutes for its height.

| Runtime / state | Ambient bottom P/V/I | Bottom child's P/V/I before optional explicit SafeArea | Child / slot height |
|---|---|---|---|
| Natively iOS hidden | 34/34/0 | 34/34/0 | bare 20/20; safe 20/54 |
| Natively iOS full keyboard | 0/34/345 | 0/0/0 | either 20/20 |
| Flutter iOS hidden | 34/34/0 | 34/34/0 | bare 23/23; safe 23/57 |
| Flutter iOS full keyboard | 0/34/345 | 0/34/345 | either 23/23 |
| Natively Android hidden | 24/24/0 | 24/24/0 | bare 19/19; safe 19/43 |
| Natively Android full keyboard | 0/24/336 | 0/0/0 | either 19/19 |

Natively's Q uses the existing `removeViewInsets(removeBottom: true)` transform
before bottom-slot top-padding removal. Flutter's generic slot does not use that
resize transform and stays at the original screen bottom. These residual-media
and placement deviations remain explicit. Hidden **D−h=0** for bare Text on
both runtimes, and **D−h=P.bottom** with caller SafeArea. No double consumption.

## Deterministic and pinned evidence

- [Dart log](dart-tests.log): 72 passed across `scaffold_test.dart`,
  `scaffold_floating_action_test.dart` and `scaffold_body_extension_test.dart`.
  Expectations cover hidden/partial/full insets, consumed ancestors, independent
  overrides, null/zero slots, affected geometry, retained State/IDs, unrelated
  inherited aspects and failed transaction boundaries.
- [Pinned generic-slot fixture](../../../tool/flutter_scaffold_oracle/fixtures/bottom_spacing.json)
  and [generator template](../../../tool/flutter_scaffold_oracle/bottom_spacing_test.dart.template):
  six hidden/partial/full × bare/explicit-SafeArea cases. Ahem 16/height 1
  independently measures Text height 16. The injected intrinsic information is
  oracle evidence, not a Dart text-measurement implementation.
- Existing floating/top-extension oracle JSON is preserved. The floating test's
  caller now supplies the explicit SafeArea already present in its old fixture.

Flutter baseline is **3.47.2 / Dart 3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, engine
`a804b261645ef8c13eb3d5c44a5c2fb0340c5539`, Scaffold blob
`efe8ff9d1a32c8ddc97303605a39d84104f4b1cf`. The standalone pinned SDK was
`/tmp/natively-phase15-flutter-oracle`; Natively ran through its managed Flutter
Zero runtime, not this Flutter renderer.

## Natively iOS Simulator

iPhone 17 Pro, iOS 26.0, UDID
`A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B`; root 402×874 logical points.
Actual keyboard frame `[0,529,402,345]`, including the complete key surface.

- `RunnerTests.testScaffoldBottomSpacingMountedInspection`: **1 passed**,
  17.337 seconds. [Mounted log](ios/mounted-test.log) and
  [four measured snapshots](ios/bottom-spacing.json) retain actual Dart-mounted
  views and independently checked geometry. Editor, scroll and action objects
  remain identical; existing earlier parent/State evidence is retained.
- `ControlTests.testNativelyScaffoldBottomSpacing`: **1 passed**, 15.113 seconds.
  [External UI log](ios/ui-test.log): real taps, typing, bounded native scrolling
  to the control and Count 1 verification followed by a second genuine completion
  tap. No callback invocation or native substitute fixture.
- [Bare hidden](ios/bare-hidden.png), [explicit-safe hidden](ios/explicit-safe-hidden.png),
  [full keyboard](ios/full-keyboard.png). D=20/54 hidden, D=20 with keyboard.
  The driver confirms actual keyboard disappearance and restored bare geometry.

The concurrent selected tests used `xcodebuild test-without-building`, Runner
workspace/scheme and Control project/scheme, `-parallel-testing-enabled NO` and
only these methods. Original result bundles remain outside the repository at
`/tmp/natively-spacing-ios-mounted-3.xcresult` and
`/tmp/natively-spacing-ios-ui-3.xcresult`. Mounted log omits only repetitive
CoreHaptics warning lines; assertions, measurements and result are retained.
The full original log is `/tmp/natively-spacing-ios-mounted-3.log`.

## Pinned Flutter iOS comparison

`ControlTests.testFlutterScaffoldBottomSpacing`: **1 passed**, 10.036 seconds,
same simulator. [UI log](flutter/ui-test.log), [runtime measurements](flutter/public-runtime.log),
[bare hidden](flutter/bare-hidden.png), [explicit-safe hidden](flutter/explicit-safe-hidden.png)
and [explicit-safe full keyboard](flutter/explicit-safe-keyboard.png).

[Comparison source](flutter/comparison_main.dart.txt) archives the shared demo
subtree with adapters required by Flutter: MaterialApp instead of NativeApp,
TextButton instead of Natively Button, Flutter Theme text-style lookup and a
PreferredSize wrapper for the generic appBar. Sheet navigation is not invoked.
The added GlobalKeys/post-frame logging measure existing Flutter RenderBox
rectangles; they are QA observation, not Natively production scheduling.
Native font line height is 23 here versus UIKit 20; compare D−h. The generic
PreferredSize child has T=56 versus Natively's T=118 including top safe padding.
These known differences prevent a whole-screen pixel-equivalence claim.

Full-keyboard settled `FLUTTER_MEASURE` entries show I=345 and D=23 for both
wrappers; the slot stays at `[0,851,402,23]` while body ends at 529. Natively's
slot ends at 529 and body ends at 509. The accepted above-keyboard policy is
preserved. Final hidden measurements restore D=23, body and action rectangles.
Result bundle: `/tmp/natively-spacing-flutter-ios-ui-2.xcresult`.

## Android API 36 public runtime

Target `emulator-5558`, preserved second AVD
`Natively_Phase15D_Pixel9Pro_API36`; Android 16/API 36,
`google_apis_playstore_ps16k/arm64-v8a`, revision 7. Image fingerprint:
`google/sdk_gphone16k_arm64/emu64a16k:16/BE2A.250530.026.F3/13894323:user/dev-keys`.
Emulator 37.2.12 (16428233), HVF, 4 CPU cores / 4096 MB RAM, existing automatic
graphics with ANGLE SwiftShader/lavapipe. No AVD wipe or graphics change.

Before Counter launch, boot completion was 1, ADB responded, Home rendered and
unrelated Settings launched in 760 ms / WaitTime 770 ms. The original API 37
emulator/data were preserved. This healthy API 36 result does not resolve the
historical API 37 ANR. Root 426.667×952, density 3; actual software IME 1008
physical pixels = 336 logical pixels.

`CounterAcceptanceTest.scaffoldBottomSpacingPublicDemo`: **OK (1 test)**,
10.578 seconds. [Instrumentation log](android/public-runtime-test.log) records
entry into the test method; [five snapshots](android/bottom-spacing.json)
cover both wrappers hidden/full keyboard and restored hidden geometry.
[Explicit-safe hidden](android/explicit-safe-hidden.png) and
[full software keyboard](android/full-keyboard.png) confirm the actual UI.
Bounded MotionEvent input uses measured viewport/target intersections. Editor,
scroll, action and registered parent identities are retained. D=19/43 hidden,
D=19 with keyboard; restored body/action match initial bare geometry.

Exact selector:
`adb -s emulator-5558 shell am instrument -w -r -e class com.natively.android.CounterAcceptanceTest#scaffoldBottomSpacingPublicDemo com.natively.counter.test/androidx.test.runner.AndroidJUnitRunner`.
APK/test builds succeeded before final installation/launch. The app's JSON/PNG
copies remain under its external-files directory; repository copies are evidence.

## Earlier attempts and stopping scope

Earlier failed test attempts are not passes. The first Android run raced pending
installation; the second reached the demo but its test lookup compared an
Editable hint directly to String. `.hint?.toString()` corrected only lookup.
Earlier iOS geometry checkpoints passed but teardown raced the external driver's
last Count assertion; a second real Count tap now signals mounted completion.
The first Flutter UI pass lacked an explicit-safe keyboard media log because
parent setState logging missed an inherited-media-only rebuild. Logging was moved
to the comparison's existing bottom widget and the same bounded flow rerun once.
No production requirement/assertion was bypassed.

Final affected analysis, formatting, architecture, hygiene and relative-link
results are recorded in the review and `checks/` logs. [File manifest](file_manifest.md)
and `SHA256SUMS` cover reviewed files and retained evidence. Historical acceptance
programmes were not rerun. Root NATE v3/192, route NATE v2/176 and mutation v5
remain intact. No native host, ABI, dependency, SDK floor, runtime scheduler or
navigation code changed. No staging, commit or push.

[Proposed ADR-0036](../../adr/0036-ios-keyboard-following-geometry.md) is **BLOCKED**
pending route timing/actual-hidden scroll cleanup and owner architectural approval.
Endpoint/screenshot evidence above is not keyboard-motion acceptance. Phase 15E
and Stage 3 remain unapproved. Stop after the spacing correction and ADR report.
