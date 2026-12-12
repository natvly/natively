# Generated acceptance runner corrections — 2026-10-21

Scope: current AppBar/IconButton acceptance integration. These are local runs
through the generated-app runners, not a GitHub Actions result or Phase 15
completion. No framework implementation or icon mapping was changed.

Generated app: `/tmp/natively_ci_review_20261021`, bundle/application ID
`com.example.nativelycireview20261021`. Targets: iPhone 18 Pro Max simulator
`394B2939-328F-412D-9199-74C45E9164E6` (iOS 27.0), and Pixel 9 Pro Fold
`emulator-5554` (API 37).

## Corrections and evidence

- iOS drivers now receive the built app's CFBundleIdentifier through the Control
  test scheme. Macro expansion is explicitly associated with Control. The driver
  builds before the observer starts, preserving the observer's interaction window.
  The three paired AppBar selections pass: six XCTest results, no failures/skips.
  See `ios-direction-outcomes.json`, `ios-public-outcomes.json`, their individual
  XCTest summary JSON files and driver/runner logs.
- The direction observer previously searched the native view registry for a
  controller-owned UINavigationBar. It now follows the heading's responder chain
  to the navigation controller, as the public observer already does. The original
  RTL assertion is retained. The generated direction pair failed before this
  correction and passed afterward.
- Android application flows run in separate instrumentation selections, each with
  its own report. Public flow and environment flow each pass one test. The main
  selection passes 14 tests, including the updated night-aware edge-to-edge check.
  See the three JUnit XML files and Android outcome JSON files. The environment
  pass was retained from the first isolated run; it was not rerun unnecessarily.
- Feedback failure reproduced through both Gradle and direct instrumentation.
  Native diagnostics showed `animations=false` despite an absent persisted
  animator-duration setting; the press state and callback still worked. Setting
  animator scale to 1 on the same APK produced visible changes for all four
  profiles, and the public flow passed directly (23.804 s) and through Gradle.
  CI had `disable-animations: true`; it now leaves animations enabled. The public
  test checks `ValueAnimator.areAnimatorsEnabled()` after Activity startup and
  fails explicitly if the prerequisite is absent. A negative run with scale 0
  verifies this failure (1.424 s); it is expected failure evidence, not acceptance.
  No pixel assertion, callback assertion or native rendering code was weakened.
  See `android-feedback-diagnostic.log`, disabled/enabled logs, the disabled trace,
  `android-public-gradle.log`, and `android-disabled-prerequisite.log`.

Android's documented animation switch is described in the official
[ValueAnimator reference](https://developer.android.com/reference/android/animation/ValueAnimator#areAnimatorsEnabled()).
The device's initially absent `animator_duration_scale` setting was restored
after validation. Temporary diagnostic logging existed only in the generated
test copy and was removed before the Gradle acceptance pass.

The focused Dart selection/classification suites pass 26 tests; analysis of the
modified Dart runner/selection files is clean. Shell syntax validation passes.
Full `.xcresult` bundles remain in `/tmp/natively-ci-review-ios-direction-v3`
and `/tmp/natively-ci-review-ios-public`; the small result summaries and logs are
preserved here so the conclusions do not depend solely on temporary bundles.

## Ownership and remaining scope

Existing abstractions inspected: the Dart fixture selectors and runners,
Control's existing XCUITest scheme/drivers, the controller-based public AppBar
observer, and CounterAcceptanceTest's native feedback captures.
Reason a new abstraction is necessary: none; existing tooling was corrected.

Tooling owns app selection, process isolation and test prerequisites. UIKit owns
the managed navigation bar. Android owns ripple rendering and animation policy.
No runtime ownership boundary, public API or compatibility promise changed.

The 15 deferred iOS tests and 12 deferred Android tests remain explicitly
deferred. Hosted CI, older iOS/API 36 coverage, owner acceptance and the other
documented phase gates are not established by these local runs. SF Symbols /
Material Icons mapping has not started.
