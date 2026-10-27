# Combined subtitle/alignment commit review — 2026-10-27

**Verdict: ready for a scoped experimental-feature commit with the explicitly
accepted native limitation. No additional blocking implementation finding was
identified in this review. Nothing staged or committed.** This is not unqualified
visual acceptance, a fix for UIKit's transition legibility, or completion of the
six-area AppBar task/Phase 15.

## Decision and exact limitation

The owner directs Natively to retain native defaults and document the observed
iOS 26.4 limitation, with **no hard-edge workaround**. Recorded in
[ADR-0042](../../../adr/0042-native-appbar-large-titles.md#owner-decision--preserve-native-defaults-with-documented-transition-limitation-2026-10-27).

On iOS 26.4 (23E244), the retained light-mode colored/block root-backdrop fixture
can show white/pale navigation title/subtitle text against a white destination
during push and interactive pop. The reduced independent UIKit app also fails
with plain subtitles and without subtitles; copying appearances/opaque scroll
background did not establish a remedy. Default dark and matched iOS 27.0
(24A434) samples remained readable. This is bounded runtime/configuration evidence,
not proof of the internal cause or every iOS 26 version being affected. The
native defect remains unfixed. The hard-edge experiment changes scroll-under
appearance and is not the selected policy. No production workaround is retained.

[Exact configurations, source, transition sheets, primary-source assessment and
limits](subtitle-navigation-remedy-followup.md). The Apple feedback draft is
unsubmitted. This review re-inspected the retained 26.4/27.0 default transition
sheets and Android before/after theme sheet; input assertions alone are not visual
acceptance.

## Implementation review findings

| Boundary inspected | Finding |
| --- | --- |
| Public projection | Plain Text/admitted component wrappers retain partial optional typography, color and direction. No ordinary Text defaults or arbitrary toolbar subtree admission added. Existing leading/actions owners remain. |
| Capabilities | Mounted content capability 1 is independent from Android intrinsic capability 3, button mapping, typography and icon capabilities. OS availability is a separate query. Missing host support is not inferred from iOS version. |
| Intrinsic/cache path | Existing cache-first synchronous service extended. Subtitle presence/text/direction/optional metrics and both alignments participate in identity. Color stays mounted-only. No scheduler or publication gate. |
| v15 framing | Existing kind-3 prefix plus bounded length-delimited extension; every nested button is explicitly v14 kind-1, not length-inferred. Nested capabilities required only when buttons exist; v12–v14 compatibility retained. Golden/malformed/stale/atomic checks exist. |
| Android configuration/fitting | Mounted and detached fitting reuse the themed AppBar/button factory; native content-only metrics feed Dart structural constraints. Inset, collapsing and unsupported public leadingWidth contracts remain unchanged. |
| Android retained theme/style correction | Existing refresh path reapplies native subtitle text appearance/ColorStateList before standard return. CTL same-character styled replacement/clear uses its public setter to invalidate the character-only cache. No parallel theme owner or hardcoded palette. Two independent regressions fail before correction. |
| UIKit | Existing managed compact/expanded attributed subtitle projection and clear path; omitted fields use native defaults. Numeric/availability checks prevent pre-26 API calls; no prompt/titleView/concatenation or navigation-owner change. |
| Identity and interaction | Retained page/control paths and current callbacks covered by recorded native/application flows. Android theme reconstruction of CTL is distinct from retaining toolbar/control identity. No new overflow/grouping/navigation policy. |

No essential source dependency on the excluded owner example or Xcode project
change was identified. Separate acceptance fixtures carry their own content.
This was a current-working-tree source/evidence review, **not** a staged-tree or
isolated clean-checkout build. Before any later commit, verify its exact selected
snapshot and include the untracked implementation/test files below; passing
working-tree tests do not establish packaging completeness automatically.

## Proposed packaging inventory — not staged

All paths below are repository-relative. Review actual diffs again when staging.

| Group | Include in a coherent scoped snapshot |
| --- | --- |
| Dart API/projection | `packages/natively_widgets/lib/src/app_bar.dart`; `packages/natively/lib/natively.dart`; `packages/natively_widgets/test/icon_button_app_bar_test.dart`. |
| Measurement/cache | `packages/natively_layout/lib/src/intrinsic_measurement.dart`, `test/static_app_bar_cache_test.dart`; `packages/natively/lib/src/ffi_measurement_service.dart`, `test/ffi_measurement_service_test.dart`, `test/bootstrap_test.dart`. |
| Transport/wire | `packages/natively_ffi/lib/src/transport/bindings.dart`, `ffi_measurement_transport.dart`; `lib/src/wire/measurement_encoder.dart`, `measurement_decoder.dart`; `test/static_app_bar_measurement_test.dart`, `configured_button_measurement_wire_test.dart`. |
| Android production | `native/android/src/main/cpp/natively_android_jni.cpp`; Kotlin `NativelyAndroidHost.kt`, `NativelyAppBar.kt`, `NativelyMeasurementHost.kt`. |
| Android tests/fixture | Modified `examples/counter/android/app/src/test/kotlin/com/natively/android/{NativelyAndroidHostTest,StaticAppBarMeasurementTest}.kt`; **untracked** `examples/counter/android/app/src/androidTest/kotlin/com/natively/android/SubtitleThemeAcceptanceTest.kt` and `examples/counter/lib/subtitle_theme_acceptance.dart`. |
| iOS production/tests | `native/ios/Sources/NativelyIos/{NativelyIosHost,NativelyMeasurementHost}.swift`; modified `native/ios/Tests/NativelyIosTests/NativelyIosTests.swift`; **untracked** `AppBarSubtitleTests.swift` in that test directory. |
| Contract and evidence | Relevant `FFI_ABI`, `API_FIDELITY`, `SUPPORTED_SURFACE`, ADR-0042/index, task-record changes; the joint audit report and this compact evidence folder, including sources, exact-name-whitelisted excerpts and contact sheets. Retain investigation evidence as evidence, not production code. |

Separately accepted compatibility-policy changes in `AGENTS.md`,
`docs/COMPATIBILITY.md`, `docs/PLATFORM_CAPABILITIES.md` and ADR-0006 are a
normative prerequisite/context, not an additional subtitle mechanism. They can
be a separate documentation commit before the implementation. Keep the
separately **Proposed** `docs/adr/0044-adaptive-native-appbar-search.md` and its
index/task/audit references clearly classified as planning; no search approval,
production capability or lifecycle belongs in this slice. Mixed documentation
requires selective hunks if that proposal is packaged separately.

**Exclude and preserve:** owner `examples/counter/lib/icon_button.dart` and
`examples/counter/ios/Runner.xcodeproj/project.pbxproj`; raw local movies,
xcresults, full logs, generated/cache files and any unrelated concurrent edits.
The evidence explicitly labels `/tmp/...` raw-artifact links as local, outside Git.
No raw movie is present in the joint evidence folder; its retained assets are
small sources, log excerpts and inspected contact sheets, not build products.

## Validation: reused versus fresh

No production code changed in this continuation, so unrelated passing suites and
device runs were not repeated. Existing evidence, including its recorded source
state/build mode and limitations, is reused:

| Reused check | Recorded result |
| --- | --- |
| Dart package suites | widgets 1,032; ffi 124; layout 302; natively 111 passed. Focused measurement-service 6 and golden-wire 6 passed. |
| Native Android initial slice | 261 tests, 13 suites, zero failures/errors/skips. |
| Full native iOS initial slice | 163 tests, one skip, zero failures on each of 26.4 and 27.0. |
| Android theme correction | 13 focused native tests pass; two new independent regressions fail before correction. Complete Dart/capability/JNI/v15/mounted application: two tests pass (41.583 s), API-37 Fold/debug. |
| iOS retained content/transition follow-up | 159 Dart AppBar tests; two native subtitle tests/runtime; retained Dart update/remove/restore and push/cancel/complete flows on both. Native visual limitation remains. |
| Bounded UIKit remedy check | 26.4: eight configurations, one input test passed (133.864 s); 27.0: five configurations, one passed (87.350 s). Three transitions/configuration. These pass navigation destinations, not failing-frame legibility. |

[Initial suites/analysis and limits](subtitle-alignment.md),
[Android theme regression and complete-path results](subtitle-theme-followup.md),
[iOS transition evidence](subtitle-navigation-followup.md),
[bounded native-remedy results](subtitle-navigation-remedy-followup.md).
Initial scoped analysis has no errors/warnings and six existing alias infos;
root analysis is not clean (recorded generated findings). No fully green
repository or clean isolated snapshot is claimed.

Fresh checks in this continuation:

- Pinned Dart `test test/tool --reporter expanded`: **34 passed**.
- `git diff --check`: passed; the new review report also has no trailing whitespace.
- Local Markdown link targets in the changed reports/specifications: present.
- All 11 retained native-remedy manifest entries match their byte counts and
  SHA-256 hashes. The evidence folder contains no raw movies or build products.
- Baseline hash comparison: only the nine intended existing documentation files
  changed, plus this new report. Every production/test source and retained probe,
  excerpt and image remains byte-for-byte unchanged during this continuation.
- Protected example SHA-256 remains
  `e197e5b48e99f3fac7abea1a0d1597612a6333cec5655ee3339a354fe4a193a0`;
  protected Xcode project remains
  `3a52ef51eadd37f7061aa5ef45c3cf4c692346dda24f7761f5a6f23d99a09eb8`.
- Index remains empty; no staging, commit, push or device operation occurred.

These are documentation/tool/restoration checks, not fresh device acceptance.

## Remaining acceptance and decisions

- Accepted **unfixed** 26.4 native transition limitation, precisely bounded above;
  no hard-edge policy. No claim of identical transition appearance or blanket
  iOS 26 failure. Apple feedback remains unsubmitted.
- Actual iOS 16–25 execution is unavailable; simulated availability-branch
  coverage is not runtime evidence. Content/style no-op remains documented.
- Fresh subtitle/alignment generated-project, comprehensive accessibility and
  broader live large-text acceptance remain open. Existing native text-scale
  comparisons do not establish all application accessibility behavior.
- Adaptive search remains separately Proposed. Existing action/overflow evidence
  is reused, not exhaustive open-menu/crowded/search coexistence acceptance.
- Whole-AppBar and Phase 15 acceptance remain open. These limits are not newly
  implemented fallbacks and are not erased by a commit-readiness verdict.

## Ownership and existing abstractions

Existing abstractions inspected:
- AppBar Element/plain-label projection and shared hosted-button paths.
- NativeMeasurementService/cache, configured context, FFI/dev mutation semantics
  and existing kind-3 detached native fitting.
- Android NativelyAppBar configuration/theme refresh, MaterialToolbar and CTL.
- UIKit UINavigationItem compact/expanded subtitles and existing navigation owner.
- Existing native unit tests, fixture application/instrumentation and compact
  independent UIKit/MDC evidence.

Reason a new abstraction is necessary: **none**. This review adds documentation
only; the reviewed implementation extends existing owners.

Ownership analysis:
- Dart owns explicit content/styles, compatible identity, constraints and
  structural placement.
- Natively owns capability validation, faithful configuration/transport,
  cache identity and native intrinsic queries through approved owners.
- Native platform owns natural title/subtitle fitting, appearance, placement,
  interaction, scroll-under and navigation transitions/cancellation.
- Platform requirement being satisfied: use the managed native title/subtitle
  facilities, keeping explicit intent and current native defaults distinct.
- Why existing ownership is insufficient: no new insufficiency established.
  Independent UIKit reproduces the 26.4 limitation; that does not justify a new
  coordinator or forcing different native defaults.

Flutter API verified: reused complete AppBar/Scaffold audit, including the 34
AppBar constructor entries, not a new audit from memory. Flutter baseline:
pinned 3.47.2. Intentional deviations: experimental shared subtitle and Android
compact/expanded alignment extensions, explicit iOS alignment no-op and pre-26
subtitle content/style no-op. No claim of full Flutter compatibility.
