# Reproduce the independent native references

> **Superseded in part (2026-11-01):** results here for the iOS appBar+field
> title-view entry describe a mapping that has since been retired; iOS now maps
> that combination to the separate-row field. See the ADR-0044 amendment
> "Retire the iOS inline search field". Other results are unaffected.


These are disposable native apps, not production Natively tests. Work in a new
scratch directory; do not replace Counter sources or register the probe in its
Xcode project. Sources are the exact final probe configurations used for this
review. Raw recordings/logs/xcresults named in motion-provenance.json are local
only; the compact derivatives are included here.

## UIKit

Copy sources/ios (including its Xcode project) to a writable scratch directory.
Use Xcode 27.1 with an installed iOS 26.4 or 27.0 simulator. Select a simulator
explicitly; never use a connected physical device. Example, from that directory:

```sh
xcodebuild test -project Control.xcodeproj -scheme Control \
  -destination 'platform=iOS Simulator,id=SIMULATOR_UUID' \
  -derivedDataPath /tmp/search-entry-review-derived \
  -resultBundlePath /tmp/search-entry-review-fresh.xcresult \
  PROBE_MODES=icon,custom,stacked-first,titlefield-entry,icon-dark,custom-dark,stacked-first-dark,titlefield-entry-dark
```

Use fresh output paths. The test reads PROBE_MODES through its scheme environment.
`titlefield` is the original controller-own-searchBar candidate; `titlefield-entry`
is the successful separate native entry. The former deliberately retains its
failing editing assertion. Do not interpret that as a production regression.
The driver exports named idle/editing/dismissed screenshots and hierarchies as
XCTest attachments. Keep software-keyboard connection enabled in Simulator;
actual onscreen keyboard visibility must be inspected, not inferred from input.
The retained 27.0 captures still have the documented keyboard visibility gap.

## Android

Use a disposable Android app with namespace/application ID
`com.natively.acceptance.searchacceptance`, a FragmentActivity-compatible AndroidX
configuration and **com.google.android.material:material:1.14.0**. The executed
project used Java/JVM 17, API 37, androidx.test runner, JUnit4 instrumentation and
UiAutomator. Preserve its existing generated build configuration; no repository
project or dependency path needs editing. Merge only the supplied activity
registration and theme excerpt into this disposable app. Put the activity in its
main Kotlin source set and SearchOptionsProbeTest in androidTest. Include matching
DayNight resources; do not leave a competing light-only NormalTheme definition.

```sh
./gradlew :app:assembleDebug :app:assembleDebugAndroidTest
adb -s emulator-5554 install -r PATH_TO_DEBUG_APK
adb -s emulator-5554 install -r PATH_TO_TEST_APK
adb -s emulator-5554 shell cmd uimode night no
adb -s emulator-5554 shell am instrument -w -e class \
  com.natively.android.SearchOptionsProbeTest \
  com.natively.acceptance.searchacceptance.test/androidx.test.runner.AndroidJUnitRunner
```

Repeat with `night yes`, preserving and restoring the prior setting. The driver
runs icon, custom leading trigger, separate row and inline field. It waits on
native SHOWN/HIDDEN, IME visibility and committed drawing; it does not use
arbitrary acceptance delays. Android Enter injection is supplementary submission
evidence, not a finger tap on the keyboard Search key. This reference does not
validate Natively Activity Back wiring for standalone SearchView.

The executed API 37 Pixel 9 Pro Fold used the cover display, 390 dpi and host Metal
GPU acceleration, not software graphics. Full-canvas recordings include black
Fold margins; packaging crops the centered 1080x2424 cover at x=498. Source clips
run at 1x independent input timing; the shorter Android panel holds its last frame.
No performance or synchronized-motion conclusion follows from the paired movies.

## Packaging and evidence scope

The retained helpers document capture/packaging, including local input paths.
Adapt those paths to your scratch run; they are not build dependencies. Stills
show Android above UIKit; movies show Android left and UIKit right. The same six
documents and report query are used. UIKit descriptions are application content.
No query-builder, publication, cleanup, retention, removal-handoff or accessibility
integration acceptance is claimed for these independent references. Those are the
bounded post-approval implementation checks in ADR-0044.
