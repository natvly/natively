# Phase 6 post-review repair acceptance — 2026-09-14

All requested local verification and native acceptance paths pass. **Recommend returning Phase 6 to COMPLETE for the tested functional scope.** The roadmap retains IN PROGRESS so this recommendation remains reviewable; this is not a new approval requirement. Public APIs remain experimental and PERF-006 remains OPEN for representative native performance profiling.

## Scope and source findings

Reviewed every initially modified tracked file, the four deleted Xcode distribution files, the repair report, and the untracked `natively_phase6_repair/` delivery notes/patch (historical repair artifact, preserved). Required architecture/domain specifications and relevant accepted ADRs were inspected. Flutter Zero gate: PASSED WITH ACCEPTED LIMITATIONS. No architecture, dependency, ABI, threading or reconciliation contract was replaced.

Additional corrections made during acceptance:

- Restored four required Xcode workspace/shared-scheme files deleted outside the repair manifest. Fresh generation initially failed copying `project.xcworkspace/contents.xcworkspacedata`; the source distribution is now complete, including the RunnerTests shared scheme. The repaired PBX source references were preserved.
- Fixed `Text` geometry invalidation: measurement-affecting updates still remeasure, but notify native geometry only after the resulting size actually changes. The first real iOS test failed with materialized count 3 instead of 1. A Dart regression reproduced the issue before the source fix; both now pass without changing the XCTest assertion.
- Updated exact Counter initial mutation fixtures to require explicit fontSize=14, fontStyle=0 and fontWeight=400. Their previous expected lists omitted the repaired defaults. Strict single-property subsequent updates, one-node materialization and identity assertions remain.
- Added independent real-platform wrapping comparisons against `UILabel.sizeThatFits` and `TextView.measure`, transport-level nonzero result-status rejection, LRU replacement/capacity tests, and generated Xcode source/scheme assertions.
- Fixed formatting and the batch-index map constructor lint; map literal insertion ordering preserves deduplication semantics. Corrected a missing `dart:ffi` extension import in the newly added test.
- Corrected stale supported-surface batching/timing claims. Historical pre-repair synthetic timings are explicitly not repaired native performance evidence.

Existing abstractions inspected:
- `TextMetricsIdentity`, `MeasurementRequest`, `MeasurementCache`, `CachedIntrinsicMeasurementService`, `IntrinsicLeafLayoutNode`, `LayoutOwner`.
- `Text`, `TextStyle`, `NativeControlElement`, `NativeControlRootElement`, existing incremental materialization and Counter fixtures.
- `FfiMeasurementTransport`, bindings and measurement wire encoder/decoder.
- Both native measurement hosts/style resolvers, live view property application, Counter native acceptance and CLI CreateCommand.

Reason a new abstraction is necessary:
- No new production abstraction was necessary. Existing owners were retained. A test-only bindings double injects an independently constructed failed native result using the existing bindings interface.

Owning modules: widget adapter (`natively_widgets`) for native-geometry invalidation; layout for cache identity/LRU; FFI for result-status transport; native hosts for typography; CLI/canonical Counter platform projects for source distribution. No architecture change.

## Repair invariant checklist

| Invariant | Evidence/result |
|---|---|
| Canonical effective metric identity | `TextStyle`, `Text`, intrinsic leaf updates and MeasurementRequest equality/hash use TextMetricsIdentity; PASS |
| Implicit/explicit equivalent defaults share identity | Cache regression compares equality/hash/metric identity for unspecified versus explicit 14/normal/normal; PASS |
| Render/measurement defaults agree | Exact native property assertions plus real UILabel 14-point and TextView 14×density assertions; PASS |
| True LRU | Hits and replacements promote entries; eviction and non-positive capacity regressions; PASS |
| Duplicate batch misses cross only once | Tracking delegate asserts one call containing only unique requests and fanout results; PASS |
| Colour-only update skips measurement/layout | Existing Scenario A checks no additional measurement, clean layout, stable geometry/ID, and only colour property change; PASS |
| UIKit wrapping agrees | Two strings (including Unicode/emoji), widths 55 and 120, real NATM query compared with UILabel fitting; PASS |
| Android typography agrees | Shared resolver/density and matching SIMPLE break/no hyphenation; real TextView fitting comparison at widths 55/120; PASS on API 36 |
| Nonzero per-result status fails loudly | Transport regression supplies overall status 0 and result status -13, requires NativelyHostException; PASS |
| No arbitrary recursive batching claim | ADR and supported-surface explicitly limit one crossing to independently formed measureBatch calls; PASS |

Structural layout remains Dart-owned. Parent positioning stays separate. Unchanged tight geometry produces one-node materialization; metric updates with changed geometry continue through existing layout invalidation regressions.

## Commands and results

Full command invocations, inspection commands, edits, asynchronous session results and their tool output are retained in [command transcript](/private/tmp/natively-phase6-evidence/command-transcript.md). No reasoning or unrelated conversation content is included. The table below identifies every verification/build attempt, including failures. Default working directory is the repository root.

Environment: Dart 3.13.2 macos_arm64; Apple Swift 6.2.4; Xcode 26.3 (17C529). Simulator: iPhone 17, iOS 26.0 (23A343), UDID 84FF9AB6-3787-4641-848F-36BE25F25433. Android: emulator-5554, Pixel_9_Pro AVD, API 36.

Canonical Dart commands used `env PATH="/private/tmp/natively-repair-evidence/dart-sdk/bin:$PATH"`. The CLI was the checkout's absolute `bin/natively` entrypoint. Generated build commands unset FLUTTER_ROOT and used the verified existing runtime home `/var/folders/x4/4pgtj8zd6_595_nccwcd4h_00000gn/T/natively-distribution.CHiVLp/runtime home`; no cold runtime reprovisioning is claimed.

All logs below are in `/private/tmp/natively-phase6-evidence/`.

| Command/attempt | Result | Log |
|---|---|---|
| `./tool/verify.sh`, initial sandboxed | Failed before checks: Dart telemetry cache permissions | verify-initial.log |
| `./tool/verify.sh`, initial with cache access | Formatting failed in two repaired tests | verify-initial-unsandboxed.log |
| `dart run tool/format.dart` | Exit 0 | format.log |
| `./tool/verify.sh`, second | Formatting failed while external cache edits arrived; other edits were paused | verify-second.log |
| `swift test --package-path native/ios` | 21 tests, 0 failures | swift-tests.log |
| `./gradlew testDebugUnitTest` in example/counter/android | 35 tests, 0 failures | android-unit-initial.log |
| Counter `xcodebuild test`, initial | Failed: materialized count 3 instead of 1 | ios-initial.log; counter-initial.xcresult |
| Counter `./gradlew connectedDebugAndroidTest`, initial | 1 test passed | android-connected-initial.log |
| `natively create .../fresh_app`, initial | Failed: deleted Xcode workspace source | create-initial.log |
| `dart test packages/natively_widgets/test/native_controls_test.dart` | New regression failed before source fix | tight-geometry-before.log |
| `dart test packages/natively_widgets/test/native_controls_test.dart test/layout/text_measurement_regression_test.dart` | Passed after source fix | tight-geometry-after.log |
| Counter `xcodebuild test`, repaired | 2 tests, 0 failures/skips | ios-repaired.log; counter-repaired.xcresult |
| Counter `./gradlew connectedDebugAndroidTest`, final | 2 tests, 0 failures/errors/skips | android-connected-final.log |
| `natively runtime info` | Default cache not provisioned; selected existing verified cache next | runtime-info.log |
| `dart run tool/format.dart` | Exit 0 | format-final.log |
| `dart test packages/natively_ffi/test/measurement_wire_test.dart` | New test initially failed to compile: missing dart:ffi import; fixed | ffi-status-test.log |
| `natively create .../fresh_app`, restored distribution | Passed | create-final.log |
| `natively runtime verify`, existing runtime home | Pinned runtime integrity verified | runtime-verify.log |
| `./tool/verify.sh`, third | Analyzer found test import and map constructor lint; fixed | verify-third.log |
| `natively pub get` in fresh_app | Passed, project-local dependencies | fresh-pub-get.log |
| `./tool/verify.sh`, fourth | Exact Counter fixtures omitted repaired font properties; strengthened expectations | verify-fourth.log |
| `dart run tool/format.dart` | Passed | format-complete.log |
| `./tool/verify.sh`, final | ALL CHECKS PASSED, 65.27s; all 10 package suites, root/invariant, conformance, analysis, formatting, architecture and hygiene | verify-final.log |
| `natively create .../final_app` | Completely new final snapshot created | create-final-snapshot.log |
| `natively pub get` in final_app | Passed, all Natively packages project-local | final-app-pub-get.log |
| `natively build ios --debug --simulator` in final_app | Built Runner.app, Xcode build 17.8s | generated-ios-build.log |
| `natively build apk --debug` in final_app | Built debug APK, Gradle 26.3s | generated-android-build.log |
| Generated `xcodebuild test` | 2 tests, 0 failures/skips | generated-ios-xctest.log; generated-ios.xcresult |
| `./gradlew testDebugUnitTest connectedDebugAndroidTest` in final_app/android | 35 unit + 2 connected tests passed | generated-android-tests.log |
| `git diff --check` | Passed | command transcript |
| Source snapshot comparison | 92 generated production files match checkout byte-for-byte | source-snapshot-verification.json |
| `xcrun xcresulttool get test-results summary --path ...` | First sandbox read lacked report-cache permissions; with access, failure and both successful bundles extracted | counter-xctest-summary.json; generated-xctest-summary.json |

Both Counter and generated XCTest used:

```sh
xcodebuild test -workspace <app>/ios/Runner.xcworkspace -scheme Runner \
  -destination 'platform=iOS Simulator,id=84FF9AB6-3787-4641-848F-36BE25F25433' \
  -resultBundlePath <evidence-result-bundle>
```

Exact expanded paths and all invocation flags are in the command transcript. No failed attempt is counted as acceptance evidence.

## Native and fresh-app evidence

Fresh app: `/private/tmp/natively-phase6-evidence/final_app`.

- iOS artifact: `build/ios/iphonesimulator/Runner.app`.
- Android artifact: `build/app/outputs/flutter-apk/app-debug.apk`.
- Generated PBX source phases include both required Swift files. `generated-ios-xctest.log` records actual SwiftCompile steps for NativelyMeasurementHost.swift and NativelyTextStyleResolver.swift from the app's `natively_sdk` at lines 2666 and 2690.
- Generated Android sourceSets points to `../../natively_sdk/native/android/src/main/kotlin`. Actual compiled `NativelyMeasurementHost.class` and `NativelyTextStyleResolver.class` exist under `build/app/tmp/kotlin-classes/debug/com/natively/android/`.
- Counter and generated XCTest summaries each report 2 passed, 0 failed, 0 skipped. The original UIKit event/retained-object test and new wrapping test both execute.
- Counter and generated Android XML summaries each report 35 unit tests (7 measurement, 12 host, 12 wire, 4 density), plus 2 connected tests, zero failures/errors/skips. Raw XML copied into `counter-android-xml/` and `generated-android-xml/` beside JSON summaries.
- The 21 Swift package tests run on macOS/CoreText and stub views. They are not substituted for the separately passed UIKit simulator tests.

## Warnings and limits

- PERF-006 remains OPEN. No physical-device, release/AOT native measurement profile or blanket one-crossing recursive layout guarantee is established. Synthetic timings are historical diagnostics only; colour mutations still cross the mutation boundary even though they do not cross measurement.
- Phase 7 owns safe independent-child batching. Phase 9 owns live text scale, environment, locale and direction propagation. Android currently uses density rather than SP/scaledDensity. Older Android API fallback typography was source-reviewed, not tested on a second emulator API.
- Public line limits, wrapping controls, letter spacing, line height, rich/editable text and broader Flutter Text compatibility remain unadmitted. Font substitution is platform-dependent. These acceptance cases do not claim exhaustive typography across every font/script/width.
- Existing Counter uses the fixed 200×120 viewport and test-only two-slot fixture. General Flex, scrolling, navigation and environment sizing are not established here.
- Xcode reports always-run build script phases. Gradle reports deprecated Android builtInKotlin/newDsl/plugin integration and Gradle 10 incompatibility warnings. Existing tooling remains buildable; no dependency or architecture migration was introduced for warning suppression.
- Fresh builds are debug simulator/APK builds. Signed physical iOS distribution, store release, remote CI and interactive hot reload/restart were not run in this task. Runtime lifecycle regression suites did pass.
- Evidence lives locally under `/private/tmp`; retain/copy it before temporary-directory cleanup. The untracked repair delivery archive was preserved.

Flutter API verified: no new Flutter-compatible public signature or claim was introduced; existing conformance suite passed.
Flutter baseline: Flutter 3.47.2 / Dart 3.13.2; runtime embedded Dart 3.14.0-95.1.beta, pinned Flutter Zero 851a7be53b09c99a7ca52a5f32e5b627592ba1de, engine identity 4d75e2f08def56953383c330651a2101544b8836.
Intentional deviations: existing experimental native typography, admitted narrow TextStyle, display-density policy and Natively-specific Button/test fixture.

The updated Phase 6 exit checklist is in `docs/ROADMAP.md`. All requested functional acceptance items are checked; representative physical-device profiling remains explicitly unchecked and tracked by PERF-006.
