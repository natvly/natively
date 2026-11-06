# Reproduction and evidence boundaries

Run from the existing checkout/branch. Preserve the shared dirty tree; do not reset,
stage, switch branches, create devices or use another task's automation endpoint.
Device IDs below identify the **existing authorized** targets for these recorded
runs; check present owner authorization/occupancy before replaying input. Do not let
tooling create or clone a device. All xcodebuild runs used parallel testing NO.

## Native and Dart checks

From native/ios:

```sh
xcodebuild test -scheme NativelyIos \
  -destination 'id=21D1D23A-4F67-45D6-8002-4522F9BC3403' \
  -parallel-testing-enabled NO \
  -derivedDataPath /tmp/natively-menu-r1-native \
  -only-testing:NativelyIosTests/NavigationPageTests \
  -only-testing:NativelyIosTests/NativeMenuTests \
  -only-testing:NativelyIosTests/ConfiguredButtonFittingTests \
  -only-testing:NativelyIosTests/AppBarSubtreeTests \
  -only-testing:NativelyIosTests/NativelyIosTests/testMenuAnchorBackgroundOwnershipRetainsIconAvatarAndOrdinaryGroups
```

The27.0 recorded destination is394B2939-328F-412D-9199-74C45E9164E6; selected
methods are the new navigation lifecycle method, native-menu, configured-fitting
and background methods. Before correction used the same deterministic test with
the saved pre-R1 native hosts, before production edits. Do not roll back a shared
working tree merely to reproduce historical red evidence. The exact two-file
native increment and before/after excerpts are retained.

From packages/natively_widgets:

```sh
dart test test/app_bar_native_menu_test.dart
dart analyze lib/src/native_menu.dart
dart format --output=none --set-exit-if-changed lib/src/native_menu.dart test/app_bar_native_menu_test.dart
```

These use the repository toolchain; the separate pinned Flutter compatibility
oracle/audit provenance remains in the original implementation report.

## Normal application versus diagnostic runs

Existing disposable generated fixture:
`/tmp/natively-menu-geometry-20261104/application`, bundle
`dev.natively.menuacceptance`; production SDK copy is uninstrumented at completion.
`sources/application.dart.txt` is the normal task-owned Dart source. The normal
Natively CLI generator/build registration and existing dependencies are used:

```sh
/Users/binemmanuel/Projects/natively\ \(antigravity\)/bin/natively build ios --simulator
/Users/binemmanuel/Projects/natively\ \(antigravity\)/bin/natively build ios --release --no-codesign
/Users/binemmanuel/Projects/natively\ \(antigravity\)/bin/natively run -d emulator-5554
```

The physical release was signed afterward in **this disposable generated project**
with its existing team/profile, installed only on the explicitly authorized XS,
and exercised with a uniquely named task XCTest driver. No production signing or
owner Xcode files changed. Debug startup failed separately and remains unclassified.
Do not infer physical-device permission from this recipe for future sessions.

Task driver source is `sources/rapid-input-current.swift.txt`. It contains distinct
normal short-cycle, triple-contact and coordinate-contact methods; use the method
corresponding to the run in README, not all methods indiscriminately. Physical
release and final untraced26.4 selected only testRapidApplication,
testSelectionControllerAndOwnerRemoval and testAccessibilityElementAudit. `.elementDetection`
is not a VoiceOver audit. Diagnostic26.4 selected testRapidTripleContacts;
coordinate27.0 selected testRapidCoordinateContacts plus selection/element audit.
Driver project/build products remain disposable under the raw root. XCTest runs
used the existing destination, no cloning, no automatic new devices.

`sources/trace-application.rb` adds only event logging to a disposable generated
SDK, never repository production code. It records button input, requesting/configured/
displayed/willEnd/completed and Dart callbacks/commands. The logging films are
qualified separately from uninstrumented application acceptance. Independent UIKit
source imports no Natively code; its request is deferred one main turn, preserving
UIKit presentation/animation ownership. Tests/recordings are actual native execution.

Raw record excerpts filter by run start, because the append-only diagnostic files
contain earlier failed attempts. Retained full logs/xcresults under
`/tmp/natively-menu-rapid-20261104` are hashed in raw-log-manifest.json. Raw results
can contain local device metadata; they are not copied wholesale into the repository.
26.4 films were cropped from full-width1320x2868 recordings: corrected icon and
reference start7s, avatar32s; each9s, top120px removed, height1000 scaled660x500,
24fps. Contact sheets sample the same actual recordings. No frame interpolation or
paint synthesis.27.0 coordinate-run film was not obtained; use its xcresult frames.

## Android application input and restoration

`sources/android-input.rb` uses only emulator-5554 adb input, own activity native
View hierarchy and screenshots. It does not register, kill or borrow UiAutomation.
Normal pointer taps and D-pad20/Enter66/Back4 exercise real native components.
Menu coordinates must be read from the current hierarchy/window; native placement
is platform-owned. Do not reuse old coordinates after RTL/text/theme changes.

`sources/snapshot-fixture.dart.txt` is a bounded real-application variant of the
normal source: displays the existing avatar pair, and its onOpen setState disables
the checkbox. Thus native content can remain an enabled-looking snapshot while
current authority is disabled. Native row input leaves calls0; reopening displays
disabled native decoration. The normal baseline source was restored afterward.
This variant needs a normal fresh compile/run, not reliance on the inconclusive
open-snapshot hot-reload attempt. No native behavior or production code differs.

TalkBack settings were read before the separately approved temporary change,
service/focus/input attempted, and then restored: enabled_accessibility_services
absent/null, accessibility_enabled0, touch_exploration_enabled0. Only own settings
change was restored. The unrelated registered UiAutomation session remained running.
Do not replay accessibility setting changes without current authorization.

## Provenance and verification

- `artifact-manifest.json`: retained report/source/evidence SHA256 and byte counts.
- `source-manifest.json`: current owning source hashes/line pointers, not an index export.
- `evidence/raw-log-manifest.json`: paths/hashes of raw logs and aggregate xcresult content digests,
  including invalid fixtures and inconclusive runs; no successful rerun erases them.
  Each tree digest hashes sorted relative-file paths plus NUL plus file SHA256 plus
  newline, concatenated as UTF-8. File count and total bytes are recorded separately.
- `evidence/protected-files.json`: starting/current Counter Dart and Xcode hashes.
- Original implementation measured-cost evidence is reused unchanged. R1 changes
  no Android dependency or build setting; no new performance measurement is inferred.
