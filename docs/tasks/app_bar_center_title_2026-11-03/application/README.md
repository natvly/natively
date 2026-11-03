# Disposable application and native regressions

These sources are evidence fixtures, not a second production path. The application
uses the public AppBar API through the ordinary generated host. Counter and its
Xcode/native test targets were not edited. The retained Dart snapshot is `.dart.txt`
so repository-wide Dart tooling does not mistake a disposable application for a
package. Copy it to `lib/main.dart` in an isolated generated application.

The executed generated project was `/tmp/center_title_acceptance`, package
`center_title_acceptance`, organization `dev.natively`, application ID
`dev.natively.centertitleacceptance`. It was generated with the existing repository
CLI and bundled a current SDK snapshot. Run CLI build commands **from that
application directory**, using the absolute repository CLI path. Build platforms
serially because both builds update the same SDK asset bundle. The fixture
imports `package:natively/natively.dart` through the generated application's
existing dependency setup. No new dependency was added to Natively.

## Android

Copy `CenterSnapshotReceiver.kt` into the disposable application's debug Kotlin
source directory. Register only in its debug manifest:

```xml
<receiver android:name=".CenterSnapshotReceiver" android:exported="true" />
```

The receiver records public View geometry/identity into application-local JSON;
it does not modify native configuration or interaction. Keep it out of a release
application. After building/installing the disposable debug app on an approved,
already-running emulator, launch it in its initial state. Run:

```sh
CENTER_TITLE_ANDROID_DEVICE=emulator-5554 node /absolute/task/application/android-input.mjs
```

Restart just this disposable application before the separate search flow:

```sh
CENTER_TITLE_ANDROID_DEVICE=emulator-5554 node /absolute/task/application/android-search-input.mjs
```

Inputs use observed control bounds and native tap/text/back/swipe events. They
never set collapse offsets or call a search-dismissal API. Search results use
SafeArea so the test button is hittable below native system chrome. Android query
retention on native close is preserved; the second typed query appends to it.

For the task-local production regression, copy `../tests/CenterTitleNativeTest.kt`
into the generated app's `src/test/kotlin/com/natively/android/`, together with
existing `StaticAppBarMeasurementTest`, `AppBarSubtreeTest` and `AppBarSearchTest`
sources from Counter's native test directory. Copying sources does not change
Counter. The generated test target uses JUnit4.13.2, Robolectric4.14.1, resources
and native graphics with public MDC1.14.0. Its main source set includes the current
native host. Run its existing Gradle wrapper with JDK17:

```sh
./gradlew :app:testDebugUnitTest \
  --tests com.natively.android.StaticAppBarMeasurementTest \
  --tests com.natively.android.AppBarSubtreeTest \
  --tests com.natively.android.AppBarSearchTest \
  --tests com.natively.android.CenterTitleNativeTest --console=plain
```

This is a local JVM test, not instrumentation or a managed-device test. The
separate independent public-native fitting reference is under `../reference/android`.
Neither Gradle test creates a device. This task-local new native regression is
not silently wired into Counter's existing CI target.

## iOS

The existing XcodeBuildMCP tool was unavailable. The authorized fallback used
`xcodebuild`, `simctl` screenshot/export and XCTest on existing simulators, with
`-parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1`
and an explicit existing destination ID. No automatic cloning/device creation.

Copy `CenterTitleObserver.swift` only into the disposable generated application's
RunnerTests source. It observes ordinary native bar/item/search/titleView identity
and settled geometry while an external input driver operates the application.
Build for testing, then run only `RunnerTests/testCenterTitleNativeOwnership`.
The observer exits after the fixture's Finish assessment button is tapped.

`CenterTitleInputTests.swift` is an external disposable XCUITest driver; its
`XCUIApplication` bundle ID selects the acceptance application. Run it alongside
the app-hosted observer on the **same existing** simulator. It supplies real taps,
keyboard input, native close and swipes; it does not force scroll positions or
search dismissal. On iOS26.4 the native circular search close control is visually
icon-only (the final accessibility log names it `close`, not Cancel/Close search).
Its tap is grounded in the captured field frame and adjacent rendered control.
The log records the available native controls.

The observer compares settled geometry only within the same representation,
height/direction and search state. It waits for titleView attachment before
comparison; active search may natively hide heading labels. Repeated null records
are deduplicated, so clearing also has explicit Dart mutation assertions and
separate input screenshots.

Native host unit tests were independently executed from `native/ios` with scheme
`NativelyIos`, explicit existing iOS27.0 destination and only subtitle, subtree
and search tests. They do not claim to validate a newer alignment API.

## Visual artifacts

`MakeEvidence.swift` uses AppKit to crop/scale original native screenshots into
the comparison sheets; the iOS active-search row shows the search field above the keyboard,
and other rows show the top chrome. It never changes application content.
Invoke with the implementation evidence directory. `sips --resampleWidth 1360`
reduces the derived sheet; originals remain beside it. Native frame records are
stored separately and are authoritative for geometric assertions.

`validate-records.mjs` asserts the saved native records independently of a running
application. Invoke it with the implementation evidence directory; it checks
plain native midpoint placement, composed dimensions/descendant offsets and
clearing, retained collapse state, active editor/query identity and UIKit no-op
frames. It does not generate expected native geometry using Natively code.
