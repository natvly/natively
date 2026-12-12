# Reproducing the independent native comparisons

These are disposable native reference apps, not a Natively API implementation.
Run only on simulators/emulators. Retained raw artifacts are local-only, as listed
in README.md. Tests wait for native state/frame completion; no artificial timing
is intended as a product contract.

## UIKit

The complete project is under `sources/ios`. Xcode 27.1 was used with iOS 26.4,
iOS 27.0 and iPadOS 27.0 simulators. Replace the simulator identifier below with
an available simulator. Keep derived products outside the repository.

```sh
xcodebuild test \
  -project sources/ios/Control.xcodeproj \
  -scheme Control \
  -destination 'platform=iOS Simulator,id=SIMULATOR_ID' \
  -derivedDataPath /tmp/search-entry-control-derived \
  CODE_SIGNING_ALLOWED=NO \
  PROBE_MODES=icon,stacked,ordered
```

Other executed mode sets: `custom,icon-dark,stacked-dark`; iOS 26.4 corrected
custom-trigger run: `custom`; iPad: `centered,stacked-dark-large`.
Use the exact mode parsing in AppDelegate.swift when adding a targeted run.
The shared scheme forwards PROBE_MODES to XCTest. UI tests launch the fixed
`com.natively.uikitcontrol` application, tap native entries, type `report`,
select Annual report and verify dismissal. They do not assert keyboard submission.
Disable Simulator hardware-keyboard connection to capture the software keyboard;
restore its previous setting afterward. README records the iOS 27 screenshot gap.
Screenshots and hierarchy attachments are retained by XCTest.

## Android

`sources/android` contains an independent FragmentActivity and instrumentation
source, plus the relevant manifest/theme excerpts from the executed app. The
executed build was a disposable generated acceptance project; it is not required
as a dependency of these sources. To reproduce, use an isolated Android application
with namespace/applicationId `com.natively.acceptance.searchacceptance`, Java/Kotlin
17, and a compatible installed SDK (execution here: API 37). Dependencies used:

```kotlin
implementation("com.google.android.material:material:1.14.0")
implementation("androidx.activity:activity:1.10.1")
implementation("androidx.fragment:fragment:1.9.1")
implementation("androidx.transition:transition:1.5.1")
androidTestImplementation("androidx.test:runner:1.6.2")
androidTestImplementation("junit:junit:4.13.2")
```

Place SearchOptionsActivity.kt in the application source set and
SearchOptionsProbeTest.kt in androidTest. Merge the supplied registration/theme
excerpts, set AndroidJUnitRunner as testInstrumentationRunner, and run:

```sh
./gradlew :app:connectedDebugAndroidTest \
  -Pandroid.testInstrumentationRunnerArguments.class=com.natively.android.SearchOptionsProbeTest
```

With multiple devices, select the emulator through ANDROID_SERIAL. The three
modes run by default; instrumentation argument `mode` can select field/icon/custom.
Use native night-mode changes for light/dark, with font scale 1.0 for the matched
phone set. This execution used the Fold cover viewport, 1080 x 2424 px, density
390 (approximately 443 dp wide), and host Metal graphics, not software CPU graphics.
Record and restore prior night-mode/font-scale values.

The test dispatches pointer input at laid-out coordinates and text via adb input.
It waits for SHOWN, visible IME and a committed rendered frame before capture.
Keyevent Enter is supplementary submission evidence, not a software-key Search tap.
Screenshot files are written to the application's external files directory.

The current source fixes reference-only Enter DOWN/UP double counting. The earlier
failed reference evidence remains in excerpts/earlier-android-reference.txt.

## Comparison packaging

The JPG sheets retain the actual platform captures with labels; no generated UI
mockups. Motion uses independently trimmed 1x native recordings, with the shorter
Android clip holding its final frame. It is not a synchronized latency comparison.
The manifest records exact source filenames, offsets, durations and crop. See the
README for application-content differences, failed probes and acceptance limits.
