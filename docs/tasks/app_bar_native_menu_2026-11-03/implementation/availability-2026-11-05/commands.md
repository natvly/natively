# Reproduction — availability correction

These commands describe checks on the current mixed checkout. They are not
authorization to create devices, download dependencies, change signing, stage
files or rerun the five completed overlap sequences. Paths containing spaces must
remain quoted. Existing devices only; parallel simulator cloning disabled.

From `/Users/binemmanuel/Projects/natively (antigravity)/packages/natively_widgets`:

```sh
dart test test/app_bar_native_menu_test.dart test/icon_button_app_bar_test.dart --reporter expanded
dart test test/button_state_test.dart test/navigation_presentation_root_test.dart --reporter expanded
dart analyze lib/src/native_menu.dart test/app_bar_native_menu_test.dart '../../docs/tasks/app_bar_native_menu_2026-11-03/implementation/availability-2026-11-05/examples/availability_fallback.dart'
dart format --output=none --set-exit-if-changed lib/src/native_menu.dart test/app_bar_native_menu_test.dart '../../docs/tasks/app_bar_native_menu_2026-11-03/implementation/availability-2026-11-05/examples/availability_fallback.dart'
```

From `/Users/binemmanuel/Projects/natively (antigravity)/packages/natively_ffi`:

```sh
dart test test/menu_active_wire_test.dart test/body_subtree_measurement_v23_test.dart --reporter expanded
```

From `/Users/binemmanuel/Projects/natively (antigravity)/packages/natively_cli`:

```sh
dart test test/create_test.dart --reporter expanded
```

From `/Users/binemmanuel/Projects/natively (antigravity)/native/ios`:

```sh
xcodebuild test -scheme NativelyIos \
  -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' \
  -derivedDataPath /Users/binemmanuel/.codex/tmp/natively-menu-availability-20261105/ios-tests \
  -parallel-testing-enabled NO \
  -only-testing:NativelyIosTests/MenuAvailabilityTests \
  -only-testing:NativelyIosTests/NativeMenuTests \
  -only-testing:NativelyIosTests/NavigationPageTests/testMenuSwitchingKeepsEachOwnersConfigurationAndCompletionAuthority \
  -only-testing:NativelyIosTests/NavigationPageTests/testMenuReopeningKeepsCurrentConfigurationAndCompletionAuthority \
  -only-testing:NativelyIosTests/NativelyIosTests/testImplicitTonalBackgroundOwnershipInLeadingAndActionsRetainsControls \
  -only-testing:NativelyIosTests/NativelyIosTests/testMenuAnchorBackgroundOwnershipRetainsIconAvatarAndOrdinaryGroups \
  -only-testing:NativelyIosTests/NativelyIosTests/testAppBarMenuMetadataDoesNotChangeButtonAppearanceParsing
```

The independent test logs retain exact original invocations and result-bundle
paths; this combined invocation covers the 12 unique tests without double counting.
Swift-package macOS testing is not the UIKit test destination.

The separate generated fixture is
`/Users/binemmanuel/.codex/tmp/natively-menu-availability-20261105/application`.
It comes from the retained navigation acceptance fixture; current production
sources were copied in and compared using evidence/application-sources.json.
The source and schema of the fixture remain in the earlier acceptance manifests.
The copied SceneDelegate and corrected input driver are retained here as text;
neither changes the production host. Driver project layout is reused from
`/Users/binemmanuel/.codex/tmp/natively-menu-navigation-20261104/driver/Control.xcodeproj`.
Use the copy under this continuation's scratch path for the corrected driver.

From the separate fixture's `android` directory (cached dependencies):

```sh
./gradlew --offline :app:testDebugUnitTest \
  --tests com.natively.android.NativeMenuTest \
  --tests com.natively.android.NativeButtonIconMetricsTest \
  --tests com.natively.android.AppBarSubtreeTest \
  --tests com.natively.android.NativelyAndroidHostTest
```

Normal build from the separate fixture, using the current CLI package configuration:

```sh
dart --packages='/Users/binemmanuel/Projects/natively (antigravity)/.dart_tool/package_config.json' \
  '/Users/binemmanuel/Projects/natively (antigravity)/packages/natively_cli/bin/natively.dart' \
  build apk --debug --no-pub --target lib/navigation_acceptance.dart
```

The equivalent iOS build uses `build ios --simulator --debug --no-pub --target
lib/navigation_acceptance.dart`. It uses the already cached Flutter Zero engine.
The generated JNI namespace substitution must match the fixture application ID,
as performed by create.dart; do not retain Counter's namespace in a copied SDK.

After the fixture is installed/running on the already approved iOS 26.4 target,
build/test the copied driver with `-parallel-testing-enabled NO` and that exact
destination ID. Run only:

- `ControlTests/ControlTests/testBodyMenuPositioningAndAccessibility`
- `ControlTests/ControlTests/testMenuNavigationCurrentCallbacksAndOpeningTransition`

The retained logs contain complete build/test-without-building invocations.
The final driver excludes opening-push overlap steps. Do not substitute the five
strict overlap cases or claim the normal navigation case revalidates them.

Android actual-input coordinates are specific to the captured 1280×2856 display:

| Intent | Input |
| --- | --- |
| Leading menu | tap 72 250 |
| AppBar live avatar | tap 1200 250 |
| Body text menu / body avatar | tap 640 420 / 1208 420 |
| Disabled body row / checked row | tap 670 855 / 670 710 |
| More / child selection | tap 680 995 / 950 1000 |
| Replace callbacks | tap 640 1190 |
| Toggle whole-trigger enabled | tap 640 1335 |
| Avatar selection / leading selection | tap 1030 410 / 250 395 |
| Body avatar selection | tap 1030 570 |
| Dismiss | `adb -s emulator-5554 shell input keyevent 4` |

Inputs use `adb -s emulator-5554 shell input tap X Y`. Observe the settled menu
before selecting coordinates; native placement changes with content and available
space. No automation endpoint or accessibility setting was changed. The input
JSONL records a subset of actions; the intent log records delivered application
callbacks and observations. No fabricated timestamps were added for unlogged
driver commands. Screenshots are `adb ... exec-out screencap -p` captures.

From the repository root, historical provenance/links and whitespace:

```sh
ruby docs/tasks/app_bar_native_menu_2026-11-03/implementation/commit-review-resolution-2026-11-05/verify.rb
git diff --check -- docs/API_FIDELITY.md docs/COMPATIBILITY.md docs/FFI_ABI.md docs/NATIVE_HOSTS.md docs/PLATFORM_CAPABILITIES.md docs/ROADMAP.md docs/SUPPORTED_SURFACE.md native/ios/Sources/NativelyIos/NativelyIosHost.swift native/ios/Sources/NativelyIos/NativelyIosHost+Validation.swift native/ios/Sources/NativelyIos/NativelyMeasurementHost.swift
```

Untracked source/tests/report whitespace and all retained SHA-256 entries were
also checked directly. manifest.json distinguishes retained files from external
build products; do not add external outputs to a source commit.
