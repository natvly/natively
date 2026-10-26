# Follow-up inventory — 2026-10-26

This inventory compares the final files with the captured **already dirty** task-entry baseline at c437785. It does not attribute the entire working diff to this task. No staging or commits were performed.

## Tracked files changed by this follow-up

- `docs/API_FIDELITY.md`: `@@ -1922,2 +1922,11 @@
`
- `docs/SUPPORTED_SURFACE.md`: `@@ -1288,2 +1288,20 @@
`
- `docs/adr/0038-adaptive-native-icons.md`: `@@ -1906,2 +1906,34 @@
`
- `docs/tasks/stage_2_native_app_bar_api_preimplementation.md`: `@@ -3322,2 +3322,22 @@
`
- `native/ios/Sources/NativelyIos/NativelyIosHost.swift`: `@@ -6138,4 +6138,20 @@
`, `@@ -6538,5 +6554,5 @@
`
- `native/ios/Sources/NativelyIos/NativelyMeasurementHost.swift`: `@@ -733,5 +733,5 @@
`
- `native/ios/Tests/NativelyIosTests/NavigationPageTests.swift`: `@@ -88,4 +88,5 @@
`, `@@ -121,8 +122,8 @@
`, `@@ -158,5 +159,5 @@
`, `@@ -197,6 +198,7 @@
`, `@@ -246,4 +248,15 @@
`
- `packages/natively_widgets/lib/src/app_bar.dart`: `@@ -221,5 +221,4 @@
`
- `packages/natively_widgets/lib/src/icon_button.dart`: `@@ -167,5 +167,6 @@
`, `@@ -382,43 +383,5 @@
`, `@@ -438,5 +401,5 @@
`
- `packages/natively_widgets/lib/src/text_button.dart`: `@@ -400,5 +400,9 @@
`, `@@ -673,7 +677,4 @@
`, `@@ -707,18 +708,12 @@
`, `@@ -905,13 +900,14 @@
`, `@@ -1206,5 +1202,5 @@
`
- `packages/natively_widgets/test/icon_button_app_bar_test.dart`: `@@ -494,5 +494,163 @@
`
- `tool/ios_navigation_control/ControlTests.swift`: `@@ -59,4 +59,22 @@
`

Scope: explicit bar appearance supersedes constructor defaults through the existing shared resolver; native prominent configuration supports all current profiles; native toolbar group/menu projection changes only when its inputs change; independent regression/real-input checks and documentation. The inherited earlier hosting implementation is outside this follow-up inventory.

## Previously untracked acceptance sources

- `examples/counter/lib/app_bar_button_hosting_acceptance.dart`: already present at entry; extended with four bar-appearance phases for the IconButton profiles in both slots. The pre-change copy is `/tmp/natively-variants-20261026/acceptance-prechanges.dart` (local only).
- `examples/counter/android/app/src/androidTest/kotlin/com/natively/android/AppBarButtonHostingAcceptanceTest.kt`: already present at entry; extended with the same phase cycle and retained-control/background plus callback assertions. No Android production file changed in this task.

## Evidence

The existing `button_hosting_2026-10-25` directory was preserved. Added the `icon-variants-scroll-return-followup.md` report, this inventory, `variants*` result excerpts/contact sheets, and `return*` probe sources, observation excerpts, candidate data, annotated contact sheets and local-artifact manifest. Added only named log exceptions to `.gitignore`. Raw videos/result bundles/build products are outside the repository; manifest links explicitly say local-only.

## Existing dirty tracked files unchanged byte-for-byte

- `docs/FFI_ABI.md`
- `docs/NATIVE_HOSTS.md`
- `docs/adr/README.md`
- `examples/counter/android/app/src/test/kotlin/com/natively/android/NativelyAndroidHostTest.kt`
- `examples/counter/lib/icon_button.dart`
- `native/android/src/main/cpp/natively_android_jni.cpp`
- `native/android/src/main/kotlin/com/natively/android/NativelyAndroidHost.kt`
- `native/android/src/main/kotlin/com/natively/android/NativelyMeasurementHost.kt`
- `packages/natively/lib/natively.dart`
- `packages/natively/lib/src/ffi_measurement_service.dart`
- `packages/natively/test/bootstrap_test.dart`
- `packages/natively/test/ffi_measurement_service_test.dart`
- `packages/natively_ffi/lib/src/transport/bindings.dart`
- `packages/natively_ffi/lib/src/transport/ffi_measurement_transport.dart`
- `packages/natively_ffi/lib/src/wire/measurement_decoder.dart`
- `packages/natively_ffi/lib/src/wire/measurement_encoder.dart`
- `packages/natively_ffi/test/configured_button_measurement_wire_test.dart`
- `packages/natively_layout/lib/src/intrinsic_measurement.dart`
- `packages/natively_widgets/lib/src/button.dart`
- `packages/natively_widgets/test/adaptive_icon_test.dart`

## Disposable restoration

- Owner example hash matches entry: `1788631e9a5398a6d3d4d360df7e0175c42eb8d945287c4ec1509dafdc97cafd`.
- NativeControl, engine and LayoutOwner diagnostic edits restored against saved pre-probe copies. Host observation instrumentation restored against the retained production host copy.
- Disposable deep-return driver removed; ControlTests retains only the hosted appearance-cycle acceptance extension.
- Disposable `toolbar_scroll_probe.dart` copied to evidence as text, then removed.
- No physical-device operations, staging, commits or pushes. No XCTestDevices clones remain.
- No production scrolling, ABI, scope-admission or interaction-ownership change. Phase 15 and visual acceptance remain open.
