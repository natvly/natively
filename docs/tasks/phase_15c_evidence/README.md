# Phase 15C finite floating-slot acceptance

2026-10-10, `phase/15-theme-adaptive-design`. Approved scope and API audit:
[task record](../phase_15c_floating_action_preimplementation.md).

## Final passing evidence

- [Affected Dart checks](dart-affected.log): 74 total, including 17 new floating-slot
  checks. Exact suite files: widgets `scaffold_floating_action_test.dart`,
  `scaffold_test.dart`, `scaffold_visibility_test.dart`, `stack_widget_test.dart`,
  `stack_lifecycle_test.dart`; layout `stack_property_test.dart`.
- [Dart analysis](dart-analysis.log), [architecture](architecture.log) and
  [hygiene](hygiene.log): no issues/violations. Pinned Dart 3.13.2.
- [Pinned oracle fixtures](../../../tool/flutter_scaffold_oracle/fixtures/floating_action.json):
  four independently generated Flutter 3.47.2 no-IME cases. Framework/engine IDs,
  toolchain, UTC generation timestamp and retained disposable project recorded in
  the fixture. Generator and test template are adjacent; theme oracle unchanged.
- Android [one overall public-demo test](android-public-demo.log),
  [independent final geometry](android-geometry.log) and
  [actual full keyboard screenshot](android-root-keyboard.png).
  Target: second emulator `emulator-5556`, Pixel 9 Pro/API 36; density 3,
  window 1280×2856 physical pixels, actual IME 1008 pixels. Geometry log is
  filtered to final passing process 19369, excluding earlier failed attempts.
- Android [one affected host unit](android-retirement-unit.log) and
  [JUnit result](android-retirement-unit.xml): no-slot publication retirement,
  sibling-scope rejection, event cleanup and terminal replay. Existing canonical
  UnregisterEvent is admitted by the old-publication filter; no ABI addition.
- iOS [one genuine external UI flow](ios-public-demo.log) and
  [one concurrent mounted inspector](ios-mounted-inspection.log): both pass on
  iPhone 17 Pro/iOS 26.0, UUID A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B.
  Inspector [native observations](ios-native-observations.json) compare actual
  objects/rectangles; UI driver tests public controls with genuine inputs.
  Retained screenshots: [root keyboard](ios-root-keyboard.png),
  [resize off](ios-root-no-resize.png), [sheet keyboard](ios-sheet-keyboard.png),
  [sheet hidden](ios-sheet-hidden.png). The final external log includes each
  settled geometry checkpoint; inspector JSON also records intermediate animation
  samples, which must not be mistaken for settled layout assertions.

Android invocation: instrumentation class/method
`com.natively.android.CounterAcceptanceTest#scaffoldFloatingActionPublicDemo`.
Unit: `NativelyAndroidHostTest.noSlotPublicationRemovesOnlyOldChildAndReplaysTerminal`.
iOS: existing RunnerTests mounted inspection and ControlTests external driver
`testNativelyScaffoldFloatingAction()`. The Xcode only-testing method filter requires
parentheses; a run selecting zero tests is not acceptance. Final original result
bundles remain `/tmp/natively-15c-ios-resize-mounted.xcresult` and
`/tmp/natively-15c-ios-resize-ui.xcresult`; portable logs/screenshots are retained here.

## Failed attempts and fixture corrections

- [Android retirement failure](android-failed-retirement.log): real public-demo
  removal exposed existing Android INVALID_PUBLICATION (-23) rejection of the
  canonical UnregisterEvent. The six-line host filter correction uses the existing
  old-branch scope check and validation/commit owner. Final unit/native evidence
  above verifies removal and retained sibling/body identity.
- [Android second-focus failure](android-failed-second-focus.log): retirement
  succeeded, but Back hid the keyboard while leaving focus. Final fixture uses
  the demo's existing Hide keyboard control to unfocus before requesting focus.
- [iOS second-focus failure](ios-failed-second-focus.log): mounted inspection
  passed, but the external driver saw a keyboard accessibility element without
  actual software-keyboard obstruction. Final flow checks resize off/on during
  the already visible full keyboard instead. Independent overlap remains required;
  a merely existing keyboard element is not counted as evidence.
- Earlier iOS attempts failed driver timing/terminal-label checks or demanded
  per-frame focus during legitimate hide animation. Final driver sends the existing
  Increment terminal marker; the mounted inspector verifies it before runner
  teardown. Active editing focus/text/selection and object identity remain checked.
- Initial unit-fixture attempts used invalid event name `press`; corrected to
  canonical `onPressed`. Those failures are fixture errors, not causal red tests
  proving the production defect. Their temporary logs remain
  `/tmp/natively-15c-android-retirement-{red,green,verified}.log`.
- An initial Dart invocation included a nonexistent test path; the final affected
  run uses the existing Stack property suite and passes all 74 tests.

Failed attempts are not included in passing counts. Completed Stage 1 and 15B
platform programmes were preserved without rerun. No physical-device/all-version
claim or new API 37 ANR resolution. No Stage 3 or next Stage 2 work.

The visible app closes/reopens during acceptance were test/build runner lifecycle
operations. Android demo was relaunched normally after final acceptance and left
open without further instrumentation restarts; no separate repaint-flicker cause
is claimed from these logs.

[Changed-file manifest](changed_files.json) records reviewed authored files and
retained evidence. Generated build metadata is excluded; prior AGENTS convention
change is explicitly distinguished. No stage, commit, push, reset, discard or
unapproved deletion.
