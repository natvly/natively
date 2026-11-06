# Reproduction and evidence boundaries

Use the existing dirty checkout on `phase/15-theme-adaptive-design`; do not reset
or switch branches. Flutter oracle/Dart path:
`/Users/binemmanuel/Projects/flutter-3.47.2-oracle/bin/dart`.
External task workspace:
`/Users/binemmanuel/.codex/tmp/natively-appbar-fitting-20261104/`.
Application workspace:
`/Users/binemmanuel/.codex/tmp/natively-body-menu-20261104/bodymenu/`.

The retained source files have `.txt` suffixes to avoid admitting task fixtures
as production/analyzer entrypoints. The UIKit reference imports no Natively code.
The task-owned generated SceneDelegate's two launch-argument overrides select the
window's native appearance without changing simulator-wide settings. The driver's
`-menu-dark` and `-menu-light` launches select them. Dart-only theme switching is
insufficient to establish the window's native appearance in this fixture.

## Focused checks

From `packages/natively_widgets`:

```sh
/Users/binemmanuel/Projects/flutter-3.47.2-oracle/bin/dart test \
  test/app_bar_native_menu_test.dart test/icon_button_app_bar_test.dart \
  test/app_bar_subtree_test.dart test/button_state_test.dart
/Users/binemmanuel/Projects/flutter-3.47.2-oracle/bin/dart analyze \
  lib/src/text_button.dart test/app_bar_native_menu_test.dart
```

From `native/ios`, run on each existing approved simulator below, with a distinct
task-owned DerivedData directory. Disable parallel device testing to avoid clones.

```sh
xcodebuild test -scheme NativelyIos -destination id=SIMULATOR_UUID \
  -parallel-testing-enabled NO -derivedDataPath TASK_DERIVED_DATA \
  -only-testing:NativelyIosTests/ConfiguredButtonFittingTests \
  -only-testing:NativelyIosTests/AppBarSubtreeTests \
  -only-testing:NativelyIosTests/NativeMenuTests \
  -only-testing:NativelyIosTests/NativelyIosTests/testMenuAnchorBackgroundOwnershipRetainsIconAvatarAndOrdinaryGroups \
  -only-testing:NativelyIosTests/NativelyIosTests/testBodyAvatarHostKeepsButtonInItsOriginalParent
```

- iOS26.4: `21D1D23A-4F67-45D6-8002-4522F9BC3403`
- iOS27.0: `394B2939-328F-412D-9199-74C45E9164E6`

The AppBar-only generated app uses retained `sources/main.dart.txt`. Synchronize
the two changed production configuration/fitting files into its existing copied
SDK; leave unrelated files unchanged. Build from the application workspace with
the normal production CLI, not an alternate native host:

```sh
PATH='/Users/binemmanuel/Projects/flutter-3.47.2-oracle/bin:/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin' \
  '/Users/binemmanuel/Projects/natively (antigravity)/bin/natively' \
  build ios --simulator --debug
```

Install the resulting `build/ios/iphonesimulator/Runner.app` only on those existing
simulators. The existing external `driver/Control.xcodeproj` contains the retained
UIKit source and test driver. Build it for testing, then run without rebuilding:

```sh
xcodebuild test-without-building -project driver/Control.xcodeproj -scheme Control \
  -destination id=SIMULATOR_UUID -parallel-testing-enabled NO \
  -derivedDataPath driver-paint-build \
  -only-testing:ControlTests/ControlTests/testAppBarSurfacePairs \
  -resultBundlePath UNIQUE_RESULT.xcresult
```

`testIndependentUIKitSurfacePairs` exercises the complete independent eight-style
matrix; `testIndependentUIKitSemanticBarPairs` is the narrow second-runtime check
for the corrected standalone/prominent combination. `testAppBarSemanticPaintPairs`
and the latter reference test also form the final26.4 bright-rim measurement run.
Never run competing UI tests
on the same target simultaneously.

## Image measurement

Style numbers: 0 default, 1 implicit filledTonal, 2 explicit glass, 3 explicit plain,
4 filledTonal + standalone bar, 5 filledTonal + prominent bar, 6 filled, 7 filledTonal
+ shared bar. All use the same native-size ellipsis. Three positions are leading
menu, action menu and ordinary action; leading can become ordinary independently.

The driver measures screenshot pixels in a 54×50pt isolated crop centered on each
AX frame. AX supplies the search region only. Pixels above dark-background RGB18
or below light-background RGB230 identify the surface; their **union** includes
disconnected glass-outline arcs. It requires measurable paint, no crop clipping
and width/height agreement within3px. The final checker also requires both
dimensions above90px, so a circular glyph cannot pass as a surface. When pale
26.4 light glass is missed by the dark-pixel threshold, four independent outward
contrast edges locate its bright rim, outside the glyph; each must have a
measurable brightness drop. Raw method and dimensions are printed. It does not
impose this circular expectation
on explicit standalone factories or multi-item shared groups. Visual inspection
and an independent UIKit comparison accompany those assertions.

Export attachments with `xcrun xcresulttool export attachments`. The retained
Swift panel/measurement source reads the export manifest, crops actual toolbar
pixels without redrawing controls, and records the source file for each result.
Its inputs are `attachments-final-26`, `attachments-reference-26`,
`attachments-paint-final-27` and, for final26.4 semantic styles4/5,
`attachments-paint-refined-26`. Run `sources/retained-panels.swift.txt` as Swift
with the external workspace path followed by the output evidence directory.
The before measurement source uses the recorded pre-correction AX centers; it
detects 167×132 menu versus132×132 ordinary paint with both the original component
analysis and corrected union analysis. Crops are not animation evidence.

## Failed evidence retained

Raw logs and results remain in the external task workspace; compact excerpts and
hashes accompany this report. Preserve these distinct failures:

| Artifact | Classification |
| --- | --- |
| `native-failing-before-corrected-fixture.log` | Confirmed contextual-fitting defect:28 assertion failures, including standalone insets/intrinsic fitting. |
| `widget-failing-before.log` | Confirmed configuration-marker mismatch. |
| `native-failing-before.log` | First fixture did not compile because Swift initializer arguments were misordered; not defect proof. |
| `native-styling-final-{26,27}.log` | New wire test lacked the existing host root required for a metric context (`-19`); fixed fixture establishes a window/root, preserving all assertions. |
| `widget-final.log` | Mistyped test filename prevented loading one suite; corrected path passes all198. |
| `appbar-after-27.log` | Initial fixture only toggled Dart theme, so its alleged light images remained native dark; not light acceptance. |
| `application-final-27.log` | Six paint assertions measured one disconnected light outline arc (30×107), including the ordinary control; union measurement corrects the checker. Input assertions passed. |
| `application-final-26.log` / `reference-26.log` | Input suites passed, but the first light standalone checker accepted individual glyph components. Those paint assertions are superseded by `application-paint-refined-26.log`, which measures132×132 bright rims in application and independent UIKit. The original input/screenshots remain valid evidence. |
| `fixture-analysis-final.log` | Whole generated-project analysis finds stale unrelated scaffold entrypoints importing absent Counter/external-router classes. Current `lib/main.dart` and changed production/test files analyze cleanly; those entrypoints were not changed. |

Failed iOS27 tests left Xcode collecting diagnostics after test completion. Only
this task's stalled build/diagnostic processes were stopped. The corresponding
partial result bundle has no final Info.plist and cannot be exported; its raw
failure log remains. Completed final bundles/exports are identified separately.
No other task's process, automation endpoint, simulator settings or app was stopped.
