# Reproduction — variant styling

Use only an available, approved existing target. Nothing here authorizes creating
a device or occupying another session. No phone, settings change or Counter is
needed. `R` is `/Users/binemmanuel/Projects/natively (antigravity)` and `T` is
`/Users/binemmanuel/.codex/tmp/natively-button-variants-20261106`.

## Dart and pinned oracle

From `R/packages/natively_widgets`:

```sh
dart test test/text_button_projection_test.dart test/button_state_test.dart test/icon_button_app_bar_test.dart test/app_bar_native_menu_test.dart test/button_styling_variants_test.dart --reporter expanded
dart analyze lib/src/icon_button.dart lib/src/text_button.dart test/button_styling_variants_test.dart test/text_button_projection_test.dart
dart format --output=none --set-exit-if-changed lib/src/icon_button.dart test/button_styling_variants_test.dart
```

From `R/packages/natively_ffi`: `dart test test/configured_button_measurement_wire_test.dart`.
From the parent task's `oracle` directory:

```sh
/Users/binemmanuel/Projects/flutter-3.47.2-oracle/bin/flutter test --no-pub
```

The new oracle file tests all four constructors; the existing three TextButton
cases are reused in the same seven-case run. Flutter3.47.2/Dart3.13.2, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`. Default local Dart is3.13.5; it is not
mislabelled as the pinned oracle runtime.

## iOS native and actual application

From `T/native-ios` (copied package, no production Xcode edits):

```sh
xcodebuild test -scheme NativelyIos -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' -derivedDataPath ../native-tests-build -parallel-testing-enabled NO -only-testing:NativelyIosTests/ConfiguredButtonFittingTests -only-testing:NativelyIosTests/AppBarSubtreeTests -resultBundlePath ../native-reproduction.xcresult
```

Always use a new result path; retain failed evidence. From `T/application`:

```sh
/Users/binemmanuel/.natively/runtimes/0.1.0-c61ae743ad8c7cf5ebd3152dd62442708f9987c7-f98b486b54eb4fa6237be0c29842fd0ef5c76412/flutter-zero/bin/flutter build ios --simulator --debug --no-pub
xcrun simctl install 21D1D23A-4F67-45D6-8002-4522F9BC3403 build/ios/iphonesimulator/Runner.app
```

The separate generated project uses the retained `examples/main-built.dart.txt`;
`examples/main.dart` is its mechanically formatted equivalent. Its SDK is copied
from the current checkout. `checks/ios-source-comparison.json` verifies all15
native source files; `checks/icon-binary-vs-current.diff` records the only final
IconButton source difference: the adjacent documentation added after the binary
copy. The executable resolver is identical. No hidden renderer or widget rewrite.

From `T` (copy retained `reference/ios` to `driver` if recreating):

```sh
xcodebuild build-for-testing -project driver/Control.xcodeproj -scheme Control -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' -derivedDataPath driver-build -parallel-testing-enabled NO IPHONEOS_DEPLOYMENT_TARGET=26.0
xcodebuild test-without-building -project driver/Control.xcodeproj -scheme Control -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' -derivedDataPath driver-build -parallel-testing-enabled NO -collect-test-diagnostics never -only-testing:ControlTests/ControlTests/testVariantsLight -only-testing:ControlTests/ControlTests/testVariantsDark -only-testing:ControlTests/ControlTests/testVariantsLarge -only-testing:ControlTests/ControlTests/testColorComparison -resultBundlePath application-reproduction.xcresult
xcodebuild test-without-building -project driver/Control.xcodeproj -scheme Control -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' -derivedDataPath driver-build -parallel-testing-enabled NO -collect-test-diagnostics never -only-testing:ControlTests/ControlTests/testReferenceLight -only-testing:ControlTests/ControlTests/testReferenceDark -resultBundlePath reference-reproduction.xcresult
```

No automatic parallel destinations/cloning. Reference uses public native glass
factories/UIImage tint, not Natively fitting/configuration. Root canvas/structural
positions differ; compare equivalent button surfaces/content, not whole screens.
AppBar native surface evidence is reused from T1/R2. For exports:

```sh
xcrun xcresulttool get test-results summary --path variants-final.xcresult
xcrun xcresulttool export attachments --path variants-final.xcresult --output-path variants-final-images
```

Native failing-before result is `native-icon-before-correct-cwd.xcresult` (12
assertions); final is `native-icon-after.xcresult` (34 tests). Dart-only before
binary is `before-Runner.app`, `color-before.xcresult`; it predates the resolver
correction and the native body-image correction. `color-after-correct-target.xcresult`
has only the Dart fix and exposes the remaining body-image defect. The final
`variants-final.xcresult` executes both corrections. Do not use the excluded
`excluded-after-copy-not-before.app` as baseline evidence. Source/artifact hashes
are retained in checks; result bundles/binaries/build caches stay disposable.

## Android offline native/application/reference

From `T/application/android`:

```sh
./gradlew --offline --no-daemon :app:testDebugUnitTest --tests com.natively.android.NativeButtonTypographyTest --tests com.natively.android.NativeButtonIconMetricsTest :app:assembleDebug
```

From `T`:

```sh
adb -s emulator-5554 install -r application/build/app/outputs/apk/debug/app-debug.apk
ruby android-input.rb
ruby android-reference.rb
ruby android-explicit-ref.rb
ruby measure-android.rb
```

Drivers use real public adb taps and UIAutomator descriptions, one target and no
interaction with another automation session. Theme/fontScale1.8 are local Activity
configuration; no system settings changed. The last script captures only corrected
mode3 reference insets after the earlier full reference input run. No application
or production change was required by that fixture correction.

Reference activities must be registered in the disposable AndroidManifest:
`.IconReferenceActivity`, `.DarkIconReferenceActivity`, `.LargeIconReferenceActivity`,
exported for the public driver. `reference/IconReferenceActivity.kt` contains
their public MDC-only implementation. The existing generated task app uses
`dev.natively.bodymenu`; its copied JNI symbol prefix requires the corresponding
package rather than Counter's prefix. Only that task-owned C++ copy changes (four
JNI entry prefixes). `checks/android-source-comparison.json` verifies all22 current
production Kotlin files, including the concurrent extraction, match the SDK used
by the application. No production Android source or dependency change belongs to
this correction.

`reference/pixels.swift` scans explicit colored painted pixels, not native frames.
`reference/contact-sheet.swift` only crops/scales/labels original captures.
Example from T:

```sh
swiftc pixels.swift -o pixels
./pixels android-input/application-light-p3-m3.png green 0,177,150,150 leading-outline
```

The full isolated root keeps superseded inputs/logs. Retained checks and manifests
identify fresh results and selected original captures; they do not depend on
committing binaries, caches, result bundles, signing material or unrelated work.
