# Reproduce the approved destructive extension

Only reuse a currently available authorized target. These commands do not authorize
new devices, phone operations, settings changes or occupying another session.
Repository root is `R`; isolated root `D` is
`/Users/binemmanuel/.codex/tmp/natively-menu-destructive-20261106`.

From `R/packages/natively_widgets`:

```sh
dart test test/text_button_projection_test.dart test/button_state_test.dart test/icon_button_app_bar_test.dart test/app_bar_native_menu_test.dart test/button_styling_variants_test.dart --reporter expanded
dart analyze lib/src/native_menu.dart lib/src/icon_button.dart lib/src/text_button.dart test/app_bar_native_menu_test.dart test/button_styling_variants_test.dart
dart format --output=none --set-exit-if-changed lib/src/native_menu.dart lib/src/icon_button.dart test/app_bar_native_menu_test.dart test/button_styling_variants_test.dart
```

From `R/packages/natively_ffi`:

```sh
dart test test/configured_button_measurement_wire_test.dart test/menu_active_wire_test.dart
```

From `D/native-ios`, a current-source disposable package copy:

```sh
xcodebuild test -scheme NativelyIos -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' -derivedDataPath ../native-tests-build -parallel-testing-enabled NO -only-testing:NativelyIosTests/NativeMenuTests -only-testing:NativelyIosTests/MenuAvailabilityTests -only-testing:NativelyIosTests/ConfiguredButtonFittingTests -only-testing:NativelyIosTests/AppBarSubtreeTests -resultBundlePath ../native-reproduction.xcresult
```

Use new result paths. Never overwrite failed evidence. From `D/application/android`:

```sh
./gradlew --offline --no-daemon :app:testDebugUnitTest --tests com.natively.android.NativeMenuTest :app:assembleDebug
```

The isolated generated project copies all current production Kotlin/Swift sources,
including the concurrent Android host extraction; source comparisons are retained.
Its JNI copy alone substitutes Counter's package prefix with the fixture package
(four entrypoints). No production signing/Xcode/source changes for the fixture.
Existing pinned dependencies are unchanged; no new dependency or toolchain download.

From `D/application` use the existing Flutter Zero runtime:

```sh
/Users/binemmanuel/.natively/runtimes/0.1.0-c61ae743ad8c7cf5ebd3152dd62442708f9987c7-f98b486b54eb4fa6237be0c29842fd0ef5c76412/flutter-zero/bin/flutter build ios --simulator --debug --no-pub
```

`examples/main.dart` is the actual standalone four-mode fixture; `examples/delete.dart`
is the copyable minimal example. Copy either into a normal configured Natively
project's main.dart (matched capability5 hosts). Both are analyzed in the isolated
application, not against unrelated inherited fixture entrypoints.

From `D`:

```sh
adb -s emulator-5554 install -r application/build/app/outputs/flutter-apk/app-debug.apk
ruby android-input.rb
xcrun simctl install 21D1D23A-4F67-45D6-8002-4522F9BC3403 application/build/ios/iphonesimulator/Runner.app
xcodebuild build-for-testing -project driver/Control.xcodeproj -scheme Control -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' -derivedDataPath driver-build -parallel-testing-enabled NO IPHONEOS_DEPLOYMENT_TARGET=26.0
xcodebuild test-without-building -project driver/Control.xcodeproj -scheme Control -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' -derivedDataPath driver-build -parallel-testing-enabled NO -collect-test-diagnostics never -resultBundlePath input-reproduction.xcresult
xcrun xcresulttool get test-results summary --path input-reproduction.xcresult
xcrun xcresulttool export attachments --path input-reproduction.xcresult --output-path input-reproduction-images
```

Copy `reference/ios` to `driver` when reconstructing. Android's disposable manifest
registers `dev.natively.bodymenu.DestructiveReferenceActivity` exported for the driver.
The reference uses official Compose Expressive Popup/Group/Item and nested Popup,
not Natively; UIKit uses public UIAction/UIMenu/UIButton. The Android reference is
in the same disposable APK, but imports no Natively presenter/configuration.
Themes are local to the reference/fixture, not system settings. Public adb taps and
XCTest input exercise production native hosts; parser/lifecycle tests are separately
labelled deterministic coverage. Old excluded driver/build failures remain intact.
