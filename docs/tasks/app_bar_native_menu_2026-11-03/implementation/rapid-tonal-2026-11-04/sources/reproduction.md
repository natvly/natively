# Reproduction and provenance

This follow-up uses the pinned Dart/Flutter oracle (3.47.2 / Dart3.13.2) and the existing managed Natively runtime. Production architecture is unchanged. Independent reference and driver sources are provided as text, not production registration. No generated mockups are used.

External complete evidence root:
`/Users/binemmanuel/.codex/tmp/natively-menu-rapid-tonal-20261104/`.
It retains task-start snapshots (`before/`), generated application/SDK, original `.xcresult` bundles, full logs, original screenshot manifests and uncut recordings. Task-start snapshots preserve the concurrent checkout baseline; Git HEAD is not a clean baseline for this task.

## Native regressions

From `native/ios`, with a new task-owned result/derived-data output path, run:

```sh
xcodebuild test -scheme NativelyIos \
  -destination 'platform=iOS Simulator,id=394B2939-328F-412D-9199-74C45E9164E6' \
  -parallel-testing-enabled NO \
  -derivedDataPath /tmp/natively-menu-native-review \
  -resultBundlePath /tmp/natively-menu-native-review.xcresult \
  -only-testing:NativelyIosTests/ConfiguredButtonFittingTests \
  -only-testing:NativelyIosTests/NavigationPageTests \
  -only-testing:NativelyIosTests/AppBarSubtreeTests \
  -only-testing:NativelyIosTests/NativelyIosTests/testImplicitTonalBackgroundOwnershipInLeadingAndActionsRetainsControls \
  -only-testing:NativelyIosTests/NativelyIosTests/testMenuAnchorBackgroundOwnershipRetainsIconAvatarAndOrdinaryGroups
```

Existing26.4 target: `21D1D23A-4F67-45D6-8002-4522F9BC3403`.
Existing27.0 target: `394B2939-328F-412D-9199-74C45E9164E6`.
Do not create, clone or automatically provision destinations. Confirm current availability with the owner before future input.

Failing-before: `failing-regressions-executed.xcresult` applies new tests to task-start Swift production sources in the disposable package. It records real executed failures, not missing-test or compile failure. Intermediate failures and final passes remain separate.

## Generated application and native reference

The task-owned normal generated project is `application/` in the external root (bundle `dev.natively.bodymenu`). `acceptance.dart.txt` is exactly `application/lib/acceptance.dart`; it uses production native hosts and normal transport. From that project:

```sh
'/Users/binemmanuel/Projects/natively (antigravity)/bin/natively' build ios \
  --simulator --debug --target lib/acceptance.dart
xcrun simctl install 394B2939-328F-412D-9199-74C45E9164E6 \
  build/ios/iphonesimulator/Runner.app
```

Task-owned `SceneDelegate.swift.txt` shows only the window theme launch-argument environment additions alongside its inherited generated setup. `-menu-dark`/`-menu-light` changes this window, not simulator settings. Dart obtains matching initial native brightness. SDK `diagnostics.diff.txt` contains the exact logging-only delta from current production; the older copied SDK lacks the latest R2 prose comment but executes the same corrected implementation. Swift logs go to Documents/rapid-native.log; Dart logs go to tmp/rapid-dart.log. Do not apply diagnostic patches to the production checkout.

The earlier byte-identical Counter source run used `lib/main.dart` in the same isolated project. That source is frozen to the task-start SHA256 recorded in `protected-files.json`. Current protected example changes are not copied over it. `acceptance-before-aligned.app` and `acceptance-after-aligned.app` retain the matched old/new production snapshots with the same final environment/fixture.

`AppDelegate.swift.txt` is the independent public UIKit app, with no Natively import. Restore `Control.project.pbxproj.txt` as `Control.xcodeproj/project.pbxproj`, `Control.xcscheme.txt` under `Control.xcodeproj/xcshareddata/xcschemes/Control.xcscheme`, and both Swift text sources without `.txt`, in a disposable folder. Its unique app/runner bundle IDs avoid another task's session. From there:

```sh
xcodebuild test -project Control.xcodeproj -scheme Control \
  -destination 'platform=iOS Simulator,id=394B2939-328F-412D-9199-74C45E9164E6' \
  -parallel-testing-enabled NO \
  -derivedDataPath /tmp/natively-menu-reference-review \
  -resultBundlePath /tmp/natively-menu-reference-review.xcresult \
  -only-testing:ControlTests/ControlTests/testIndependentRapidReference \
  -only-testing:ControlTests/ControlTests/testIndependentTonalMapping
```

For actual application input substitute the two selectors:
`testApplicationTonalAfter`, `testApplicationRapidAcrossSlotsAndLiveAvatar`.
Install the generated application first. Tests activate only their task-owned bundles.
The equivalent final invocation/result names are retained at the top of each compact test excerpt. The26.4 final run used fresh `driver-build-26-fresh` after a stale installed runner fixture failure.

Driver PAINT outputs use screenshot pixels and public button frames only to locate independent regions. The checker measures actual native painted union, or the light-mode four-axis bright rim where thresholding sees only a glyph. It asserts roundness with a3px rendering tolerance; it does not impose control geometry. All before/after/reference screenshots have identical1320px screen width,3× scale and matching toolbar configuration. Large text is1.8; RTL is application configuration. `paint-metrics.json` preserves every emitted check including repeated associations, theme/direction and clearing.

## Visual/motion provenance

`application-native-matched-26/27.png`: six labelled toolbar strips in order before-dark, after-dark, reference-dark, before-light, after-light, reference-light. Each source crop is1320×205 at(0,174), uniformly scaled to990px, with a label margin. No pixel recoloring or geometry correction.

Original screenshot sources:
-26.4: `app-before-aligned-26-images/`, `app-final-fresh-26-images/`, `tonal-matched-attachments/`.
-27.0: `app-before-aligned-27-images/`, `app-after-aligned-27-images/`, `independent-matched-27-images/`.
Their manifests include original attachment timestamps and filenames. Full flow frames in this evidence folder are unmodified attachment PNGs.

Motion clips are5.5s excerpts at original speed, uniformly scaled to660px width, no audio:
- application: `app-after-aligned-27.mov`, start100s;
- reference: `independent-tonal-motion-27.mov`, start12s.

Reproduce an excerpt with:

```sh
ffmpeg -ss 100 -t 5.5 -i app-after-aligned-27.mov \
  -vf 'scale=660:-2' -c:v libx264 -crf 20 -preset fast -an \
  -movflags +faststart application-opening-dismissal-27.mp4
```

Transition board source times (seconds in each original recording): application100.9,101.5,101.6,102.5,104.4; reference12.8,13.5,13.7,14.3,16.4. Crops1320×560 at(0,174), scaled330px, labels added outside content. These select the qualitative idle/pressed/opening/open/dismissed phases, not synchronized durations or a timing performance claim. Reference body content differs and is visible through native blur. Both pressed surfaces and post-dismissal surfaces were inspected. Original motion records include both themes; compact clips show dark. Light open/dismissed originals are included separately.

## Dart and Android

From `packages/natively_widgets` with pinned SDK:

```sh
dart test test/app_bar_native_menu_test.dart
dart analyze lib/src/native_menu.dart
dart format --output=none --set-exit-if-changed lib/src/native_menu.dart
```

Existing isolated Android project:
`/Users/binemmanuel/.codex/tmp/natively-body-menu-20261104/bodymenu/android`.
Its existing wrapper runs:
`./gradlew :app:testDebugUnitTest --tests com.natively.android.NativeMenuTest`.
Five tests pass; XML is retained. Production Android code is unchanged by R2/T1.
No adb target was connected for fresh input; earlier input/TalkBack/reload evidence is explicitly scope-limited in the report.

## Integrity

`follow-up-change.diff.txt` is a **partial task-start snapshot diff**: it covers the two Swift production files and the fitting/navigation test files for which task-start snapshots were retained. It excludes the new `NativelyIosTests.swift` background regression, the controller documentation comment and documentation changes. Use the report’s exact inventory and current sources for those changes; this file is not a complete patch for the dirty checkout.


`SHA256SUMS` covers compact evidence and source files, excluding itself. `protected-files.json` records both the untouched protected files and the concurrent icon-example change (task_edited=false); it does not incorrectly describe that concurrent change as ours or restore it. No simulator settings were changed by these runs; both original device appearances remain dark. All task-owned recording processes were stopped.
