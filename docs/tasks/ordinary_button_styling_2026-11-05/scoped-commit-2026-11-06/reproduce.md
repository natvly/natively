# Reproduction commands

The commit run area is `/Users/binemmanuel/.codex/tmp/natively-menu-scoped-commit-20261106`.
Existing source export is `export`; Android/iOS fixture copies use those exact
source bytes, with four documented JNI package substitutions. All dependency
resolution/builds are offline; no graph changes or downloads.

```sh
# From exported repo
dart pub get --offline
# From packages/natively_widgets
dart test test/text_button_projection_test.dart test/button_state_test.dart test/icon_button_app_bar_test.dart test/app_bar_native_menu_test.dart test/button_styling_variants_test.dart --reporter expanded
# From packages/natively_ffi
dart test test/configured_button_measurement_wire_test.dart test/menu_active_wire_test.dart test/body_subtree_measurement_v23_test.dart --reporter expanded
# From packages/natively_layout
dart test test/configured_button_measurement_cache_test.dart --reporter expanded
# From packages/natively_cli
dart test test/create_test.dart --reporter expanded
# From isolated application/android
./gradlew --offline --no-daemon --console=plain :app:testDebugUnitTest --tests com.natively.android.NativeMenuTest --tests com.natively.android.NativelyAndroidHostTest --tests com.natively.android.AppBarSubtreeTest --tests com.natively.android.NativeButtonIconMetricsTest :app:assembleDebug
# From isolated native-ios. Only use this already approved target if available.
xcodebuild test -scheme NativelyIos -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' -derivedDataPath ../native-build -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 -only-testing:NativelyIosTests/NativeMenuTests -only-testing:NativelyIosTests/MenuAvailabilityTests -only-testing:NativelyIosTests/ConfiguredButtonFittingTests -only-testing:NativelyIosTests/AppBarSubtreeTests -only-testing:NativelyIosTests/NativelyAppBarSearchTests -only-testing:NativelyIosTests/NavigationPageTests -resultBundlePath ../native-validation.xcresult
```

Use new result paths; never overwrite historical failed evidence. These native
commands compile/test production sources. Earlier application gestures, reference
capture and per-platform state-color commands remain in the linked reports and
are reused here. A normal generated project sources the selected Counter Android
template and vendors the selected native files; create_test verifies that closure.
