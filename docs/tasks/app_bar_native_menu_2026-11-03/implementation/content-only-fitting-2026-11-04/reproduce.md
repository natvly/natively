# Reproduction and evidence boundaries

Run from the existing current checkout; do not reset its concurrent edits. The
incremental patch in `sources/fitting-change.patch.txt` is compared with the
task's starting file, rather than Git HEAD, which already contained menu work.
The source manifest identifies the exact retained sources and artifacts.

Only the already approved simulators were used:

- iOS 26.4: `21D1D23A-4F67-45D6-8002-4522F9BC3403`
- iOS 27.0: `394B2939-328F-412D-9199-74C45E9164E6`

Use one destination explicitly and disable parallel testing to avoid clones.
Confirm availability in this chat before operating a shared target again.

```sh
cd native/ios
xcodebuild test -scheme NativelyIos \
  -destination 'id=21D1D23A-4F67-45D6-8002-4522F9BC3403' \
  -parallel-testing-enabled NO \
  -derivedDataPath /tmp/menu-fitting-native \
  -only-testing:NativelyIosTests/ConfiguredButtonFittingTests \
  -only-testing:NativelyIosTests/AppBarSubtreeTests \
  -only-testing:NativelyIosTests/NativeMenuTests \
  -only-testing:NativelyIosTests/NavigationPageTests \
  -only-testing:NativelyIosTests/AdaptiveIconTests \
  -only-testing:NativelyIosTests/NativelyIosTests/testMenuAnchorBackgroundOwnershipRetainsIconAvatarAndOrdinaryGroups
```

The real Dart application is a disposable normal generated project at
`/tmp/natively-menu-geometry-20261104/application`, entry `lib/main.dart`, bundle
`dev.natively.menuacceptance`. It uses the production native host without debug
patches. The checked-in fixture source is `sources/application-main.dart.txt`.
Create a separate generated project using `bin/natively create`, replace only
that generated project's main entry, register `assets/` in its `natively` asset
section and supply `assets/avatar.jpg`. The recorded image was copied read-only
from the owner's asset; its hash is recorded rather than duplicating it in the
repository. Another image exercises live composition but is not the pixel oracle.
Refresh the generated SDK from this checkout before comparing native builds.
The archived generated-project pubspec records its SDK path overrides.

```sh
cd /tmp/natively-menu-geometry-20261104/application
dart format lib/main.dart
dart analyze lib/main.dart
'/Users/binemmanuel/Projects/natively (antigravity)/bin/natively' build ios --simulator --debug
xcrun simctl install 21D1D23A-4F67-45D6-8002-4522F9BC3403 build/ios/iphonesimulator/Runner.app
```

The managed build selected verified cached runtime
`0.1.0-c61ae743ad8c7cf5ebd3152dd62442708f9987c7-f98b486b54eb4fa6237be0c29842fd0ef5c76412`.
It is a debug simulator build, not release startup or size evidence.

The separate XCUITest driver lives at
`/tmp/natively-menu-geometry-20261104/control/Control.xcodeproj`. Its retained
test, project, scheme and placeholder app sources are supplied under `sources/`.
Tests explicitly launch the bundle above; the placeholder app is not the
application under test. The independent UIKit reference is another disposable
project at `/tmp/natively-menu-fitting-followup-20261104/reference/Control.xcodeproj`,
with its own AppDelegate and tests. It imports no Natively source. Never run both
drivers concurrently on the same simulator.

```sh
xcodebuild test \
  -project /tmp/natively-menu-geometry-20261104/control/Control.xcodeproj \
  -scheme Control \
  -destination 'platform=iOS Simulator,id=21D1D23A-4F67-45D6-8002-4522F9BC3403' \
  -parallel-testing-enabled NO \
  -only-testing:ControlTests/ControlTests/testMatchedApplication \
  -only-testing:ControlTests/ControlTests/testRetainedContentAndController \
  -only-testing:ControlTests/ControlTests/testDirectionalAndLargeTextActivation
```

Native references use `testNativeReference`, `testMatchedDirectMotion` and
`testNativeExplicitColors`, plus `testRTLActivation`, from their separate project. The first covers themes
and semantic prominence; the second has matching application row labels/states;
the last isolates explicit factory base-color behavior. These are independent
native evidence, not implemented Natively API examples.

Raw logs, xcresults, original screenshots, full films and failed attempts remain
under `/tmp/natively-menu-fitting-followup-20261104/`. `evidence/validation.txt`
retains compact outcomes. `evidence/visual-provenance.json` maps contact-sheet rows to
original attachments. Contact sheets crop the same toolbar region; film trims
are described in the report. Pixel measurements use original 3× screenshots,
not the downscaled contact sheets. The Swift paint helper is retained. UIKit
accessibility frames are recorded separately and do not establish painted bounds.

The complete menu slice is not accepted by reproducing these fitting checks.
See the report's remaining-runtime/accessibility/integration boundaries.

`source-manifest.json` hashes the owning production/test sources and protected files at final inspection. `artifact-manifest.json` hashes the curated sources, films, images and logs. `evidence/raw-log-manifest.json` identifies retained passing and failed raw logs by hash. Raw temporary results are local evidence and may be removed by the operating system. Native direction/fitting patches are incremental against saved pre-correction files; no clean-tree or full-slice completion claim is implied.
