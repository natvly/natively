> Repository tooling update (2026-11-03): executable replacements are in `tool/evidence/`. See [tooling instructions](../../../tool/evidence/README.md) and the complete old-to-new command inventory. Historical measurements remain unchanged. Capture recipes require explicit targets and fresh output paths.

# Bottom-navigation keyboard policy correction — changed-file manifest

Acceptance completion snapshot, 2026-10-11; `phase/15-theme-adaptive-design`; HEAD
`4c1bd71a77f4fc4eaf2feadda4fd818e56b0150f`. Approved experimental correction **COMPLETE**.
At that snapshot nothing was staged or committed. See [evidence index](README.md).

## Authored source and documentation

The combined approved correction spans two production files, four Dart test files,
three native acceptance/inspection files, two normative amendments, the task
record, API-fidelity/supported-surface completion and three historical cross-references.
This continuation changes only native test observations/expectations and completion
documentation; production code, public APIs, ABI, hosts and dependencies are preserved.

- [docs/LAYOUT.md](../../LAYOUT.md)
- [docs/adr/0035-layout-local-descendant-configuration.md](../../adr/0035-layout-local-descendant-configuration.md)
- [packages/natively_layout/lib/src/multi_child_layout_node.dart](../../../packages/natively_layout/lib/src/multi_child_layout_node.dart)
- [packages/natively_widgets/lib/src/scaffold.dart](../../../packages/natively_widgets/lib/src/scaffold.dart)
- [packages/natively_widgets/test/scaffold_test.dart](../../../packages/natively_widgets/test/scaffold_test.dart)
- [packages/natively_widgets/test/scaffold_body_extension_test.dart](../../../packages/natively_widgets/test/scaffold_body_extension_test.dart)
- [packages/natively_widgets/test/scaffold_floating_action_test.dart](../../../packages/natively_widgets/test/scaffold_floating_action_test.dart)
- [packages/natively_widgets/test/scaffold_visibility_test.dart](../../../packages/natively_widgets/test/scaffold_visibility_test.dart)
- [example/counter/android/app/src/androidTest/kotlin/com/natively/android/CounterAcceptanceTest.kt](../../../example/counter/android/app/src/androidTest/kotlin/com/natively/android/CounterAcceptanceTest.kt)
- [example/counter/ios/RunnerTests/RunnerTests.swift](../../../example/counter/ios/RunnerTests/RunnerTests.swift)
- [tool/ios_navigation_control/ControlTests.swift](../../../tool/ios_navigation_control/ControlTests.swift)
- [docs/tasks/phase_15_scaffold_bottom_bar_keyboard_policy_preimplementation.md](../phase_15_scaffold_bottom_bar_keyboard_policy_preimplementation.md)
- [docs/API_FIDELITY.md](../../API_FIDELITY.md)
- [docs/SUPPORTED_SURFACE.md](../../SUPPORTED_SURFACE.md)
- [docs/tasks/phase_15b_scaffold_preimplementation.md](../phase_15b_scaffold_preimplementation.md)
- [docs/tasks/phase_15c_floating_action_preimplementation.md](../phase_15c_floating_action_preimplementation.md)
- [docs/tasks/phase_15d_body_extension_preimplementation.md](../phase_15d_body_extension_preimplementation.md)

The required Android flow passed before the additional eight-state comparison.
The latter expands the existing spacing inspection rather than rerunning completed
acceptance. Older root/floating/sheet expectations now use measured bar height,
local anchoring and max(K,D); those programmes were not rerun.

## Retained evidence

All frozen evidence, including logs ignored by the existing `*.log` rule, is
listed below. No ignore rules were changed. Historical deterministic/iOS/oracle
evidence is preserved. SHA256SUMS excludes itself, its verification output and
the live recovery emulator log; its frozen snapshot is included.

- [README.md](README.md)
- [android/final-identification.json](android/final-identification.json)
- [android/health.json](android/health.json)
- [android/install.log](android/install.log)
- [android/public-build.log](android/public-build.log)
- [android/resumed/acceptance-logcat.log](android/resumed/acceptance-logcat.log)
- [android/resumed/acceptance-observations.json](android/resumed/acceptance-observations.json)
- [android/resumed/acceptance-viewport-corrected-logcat.log](android/resumed/acceptance-viewport-corrected-logcat.log)
- [android/resumed/accepted-lastanr.txt](android/resumed/accepted-lastanr.txt)
- [android/resumed/comparison-bare-resize-hidden.png](android/resumed/comparison-bare-resize-hidden.png)
- [android/resumed/comparison-dart-bar-media.log](android/resumed/comparison-dart-bar-media.log)
- [android/resumed/comparison-emulator-crash.json](android/resumed/comparison-emulator-crash.json)
- [android/resumed/comparison-final-instrumentation.log](android/resumed/comparison-final-instrumentation.log)
- [android/resumed/comparison-final-lastanr.txt](android/resumed/comparison-final-lastanr.txt)
- [android/resumed/comparison-final-logcat.log](android/resumed/comparison-final-logcat.log)
- [android/resumed/comparison-final-result.json](android/resumed/comparison-final-result.json)
- [android/resumed/comparison-install.txt](android/resumed/comparison-install.txt)
- [android/resumed/comparison-instrumentation.log](android/resumed/comparison-instrumentation.log)
- [android/resumed/comparison-native-measurements.json](android/resumed/comparison-native-measurements.json)
- [android/resumed/comparison-recovered-instrumentation.log](android/resumed/comparison-recovered-instrumentation.log)
- [android/resumed/comparison-recovered-logcat.log](android/resumed/comparison-recovered-logcat.log)
- [android/resumed/comparison-recovered-result.json](android/resumed/comparison-recovered-result.json)
- [android/resumed/comparison-recovery-install.json](android/resumed/comparison-recovery-install.json)
- [android/resumed/comparison-result.json](android/resumed/comparison-result.json)
- [android/resumed/comparison-safe-noresize-keyboard.png](android/resumed/comparison-safe-noresize-keyboard.png)
- [android/resumed/comparison-test-build.log](android/resumed/comparison-test-build.log)
- [android/resumed/control-boot-logcat.log](android/resumed/control-boot-logcat.log)
- [android/resumed/control-boot-properties.txt](android/resumed/control-boot-properties.txt)
- [android/resumed/control-boot.json](android/resumed/control-boot.json)
- [android/resumed/control-config.ini](android/resumed/control-config.ini)
- [android/resumed/control-create-compatible.log](android/resumed/control-create-compatible.log)
- [android/resumed/control-create.log](android/resumed/control-create.log)
- [android/resumed/control-emulator.log](android/resumed/control-emulator.log)
- [android/resumed/control-health.json](android/resumed/control-health.json)
- [android/resumed/control-launch.json](android/resumed/control-launch.json)
- [android/resumed/control-ready-health.json](android/resumed/control-ready-health.json)
- [android/resumed/control-recovery-emulator.log.snapshot.txt](android/resumed/control-recovery-emulator.log.snapshot.txt)
- [android/resumed/control-recovery-health.json](android/resumed/control-recovery-health.json)
- [android/resumed/control-recovery-launch.json](android/resumed/control-recovery-launch.json)
- [android/resumed/control-services.json](android/resumed/control-services.json)
- [android/resumed/existing-control-health.json](android/resumed/existing-control-health.json)
- [android/resumed/instrumentation-result.json](android/resumed/instrumentation-result.json)
- [android/resumed/instrumentation-viewport-corrected-result.json](android/resumed/instrumentation-viewport-corrected-result.json)
- [android/resumed/instrumentation-viewport-corrected.log](android/resumed/instrumentation-viewport-corrected.log)
- [android/resumed/instrumentation.log](android/resumed/instrumentation.log)
- [android/resumed/post-test-activity.txt](android/resumed/post-test-activity.txt)
- [android/resumed/post-test-capture.json](android/resumed/post-test-capture.json)
- [android/resumed/post-test-display.txt](android/resumed/post-test-display.txt)
- [android/resumed/post-test-lastanr.txt](android/resumed/post-test-lastanr.txt)
- [android/resumed/post-test-root-keyboard.png](android/resumed/post-test-root-keyboard.png)
- [android/resumed/post-test-ui.xml](android/resumed/post-test-ui.xml)
- [android/resumed/post-test-window.txt](android/resumed/post-test-window.txt)
- [android/resumed/root-keyboard.png](android/resumed/root-keyboard.png)
- [android/resumed/sheet-diagnostic-activity-top.txt](android/resumed/sheet-diagnostic-activity-top.txt)
- [android/resumed/sheet-diagnostic-before.xml](android/resumed/sheet-diagnostic-before.xml)
- [android/resumed/sheet-diagnostic-input.json](android/resumed/sheet-diagnostic-input.json)
- [android/resumed/sheet-diagnostic-launch.txt](android/resumed/sheet-diagnostic-launch.txt)
- [android/resumed/sheet-diagnostic-screen.png](android/resumed/sheet-diagnostic-screen.png)
- [android/resumed/sheet-diagnostic-touch.txt](android/resumed/sheet-diagnostic-touch.txt)
- [android/resumed/sheet-diagnostic-visible.xml](android/resumed/sheet-diagnostic-visible.xml)
- [android/resumed/sheet-diagnostic-window.txt](android/resumed/sheet-diagnostic-window.txt)
- [android/resumed/sheet-keyboard.png](android/resumed/sheet-keyboard.png)
- [android/resumed/test-viewport-build.log](android/resumed/test-viewport-build.log)
- [android/resumed/test-viewport-install.txt](android/resumed/test-viewport-install.txt)
- [android/test-build.log](android/test-build.log)
- [checks/analysis.log](checks/analysis.log)
- [checks/architecture.log](checks/architecture.log)
- `dart run tool/evidence/measurements.dart scaffold EVIDENCE_DIR OUTPUT.json`
- `dart run tool/evidence/audit.dart AUDIT.json OUTPUT.json`
- [checks/completion-documentation.json](checks/completion-documentation.json)
- [checks/completion-preservation.json](checks/completion-preservation.json)
- [checks/documentation.log](checks/documentation.log)
- [checks/format.log](checks/format.log)
- [checks/hygiene.log](checks/hygiene.log)
- [checks/preservation.json](checks/preservation.json)
- [checks/public-comparison.json](checks/public-comparison.json)
- [checks/resumed-analysis.log](checks/resumed-analysis.log)
- [checks/resumed-architecture.log](checks/resumed-architecture.log)
- [checks/resumed-format.log](checks/resumed-format.log)
- [checks/resumed-hygiene.log](checks/resumed-hygiene.log)
- [checks/resumed-swift-parse.log](checks/resumed-swift-parse.log)
- [dart-tests.log](dart-tests.log)
- [file_manifest.md](file_manifest.md)
- [ios/extension-native-observations.json](ios/extension-native-observations.json)
- [ios/extension-root-default.png](ios/extension-root-default.png)
- [ios/extension-root-extended.png](ios/extension-root-extended.png)
- [ios/extension-root-hidden.png](ios/extension-root-hidden.png)
- [ios/extension-root-keyboard.png](ios/extension-root-keyboard.png)
- [ios/extension-root-resize-false-keyboard.png](ios/extension-root-resize-false-keyboard.png)
- [ios/extension-root-restored.png](ios/extension-root-restored.png)
- [ios/extension-root-safe-bar-keyboard.png](ios/extension-root-safe-bar-keyboard.png)
- [ios/extension-root-safe.png](ios/extension-root-safe.png)
- [ios/extension-root-tall-keyboard.png](ios/extension-root-tall-keyboard.png)
- [ios/extension-sheet-extended.png](ios/extension-sheet-extended.png)
- [ios/extension-sheet-hidden.png](ios/extension-sheet-hidden.png)
- [ios/extension-sheet-keyboard.png](ios/extension-sheet-keyboard.png)
- [ios/extension-sheet-restored.png](ios/extension-sheet-restored.png)
- [ios/mounted-attachments-manifest.json](ios/mounted-attachments-manifest.json)
- [ios/mounted-build.log](ios/mounted-build.log)
- [ios/public-build.log](ios/public-build.log)
- [ios/public-mounted.log](ios/public-mounted.log)
- [ios/public-ui.log](ios/public-ui.log)
- [ios/ui-attachments-manifest.json](ios/ui-attachments-manifest.json)
- [ios/ui-driver-build.log](ios/ui-driver-build.log)
- [pinned_flutter/bottom-keyboard-policy.json](pinned_flutter/bottom-keyboard-policy.json)
- [pinned_flutter/oracle.log](pinned_flutter/oracle.log)
- [pinned_flutter/oracle_test.dart.txt](pinned_flutter/oracle_test.dart.txt)
- [pinned_flutter/public_runtime/android-adapter-create.log](pinned_flutter/public_runtime/android-adapter-create.log)
- [pinned_flutter/public_runtime/android-build.log](pinned_flutter/public_runtime/android-build.log)
- [pinned_flutter/public_runtime/bare-noresize-hidden.xml](pinned_flutter/public_runtime/bare-noresize-hidden.xml)
- [pinned_flutter/public_runtime/bare-noresize-keyboard.xml](pinned_flutter/public_runtime/bare-noresize-keyboard.xml)
- [pinned_flutter/public_runtime/bare-resize-hidden.png](pinned_flutter/public_runtime/bare-resize-hidden.png)
- [pinned_flutter/public_runtime/bare-resize-hidden.xml](pinned_flutter/public_runtime/bare-resize-hidden.xml)
- [pinned_flutter/public_runtime/bare-resize-keyboard.xml](pinned_flutter/public_runtime/bare-resize-keyboard.xml)
- [pinned_flutter/public_runtime/comparison-driver.log](pinned_flutter/public_runtime/comparison-driver.log)
- `dart run tool/evidence/android.dart scaffold EMULATOR OUTPUT`
- [pinned_flutter/public_runtime/comparison_main.dart.txt](pinned_flutter/public_runtime/comparison_main.dart.txt)
- [pinned_flutter/public_runtime/interactions.json](pinned_flutter/public_runtime/interactions.json)
- [pinned_flutter/public_runtime/measurements.json](pinned_flutter/public_runtime/measurements.json)
- [pinned_flutter/public_runtime/partial-keyboard-observation.log](pinned_flutter/public_runtime/partial-keyboard-observation.log)
- [pinned_flutter/public_runtime/public-runtime.log](pinned_flutter/public_runtime/public-runtime.log)
- [pinned_flutter/public_runtime/reference.json](pinned_flutter/public_runtime/reference.json)
- [pinned_flutter/public_runtime/safe-noresize-hidden.xml](pinned_flutter/public_runtime/safe-noresize-hidden.xml)
- [pinned_flutter/public_runtime/safe-noresize-keyboard.png](pinned_flutter/public_runtime/safe-noresize-keyboard.png)
- [pinned_flutter/public_runtime/safe-noresize-keyboard.xml](pinned_flutter/public_runtime/safe-noresize-keyboard.xml)
- [pinned_flutter/public_runtime/safe-resize-hidden.xml](pinned_flutter/public_runtime/safe-resize-hidden.xml)
- [pinned_flutter/public_runtime/safe-resize-keyboard.xml](pinned_flutter/public_runtime/safe-resize-keyboard.xml)
- [visibility-tests.log](visibility-tests.log)
- [SHA256SUMS](SHA256SUMS)

## Preserved and excluded work

The prior Proposed/BLOCKED ADR-0036, motion/spacing review, iOS motion
investigation/evidence and unapproved Phase 15E record are outside this manifest.
Their 19 task-entry hashes and earlier retained evidence are checked in
[completion preservation](checks/completion-preservation.json). Existing AVDs/data,
historical acceptance, generated APK/build/cache metadata and external result
bundles are preserved. Neither a new stage nor keyboard motion is implemented.

## Authorised local checkpoint addendum — 2026-10-11

The owner authorised the local checkpoint after experimental acceptance. The
source list above remains exact. Review repaired only the fixture-path literal
in `scaffold_test.dart` and the completed task's stale status header; no production
behaviour changed. This index and README now distinguish acceptance history from
the local checkpoint. The full Android and eight-state Flutter results remain
included, with raw artifacts unchanged. Two review artifacts are added:

- [checks/checkpoint-entry-sha256.txt](checks/checkpoint-entry-sha256.txt)
- [checks/checkpoint-review.json](checks/checkpoint-review.json)

The first commit contains the nine reviewed implementation/test files and the
pinned JSON fixture required by the corrected Dart test. The second contains
the remaining accepted documentation/evidence, this addendum and current hashes.
Only exact listed paths are staged, including frozen logs ignored by `*.log`.
The live emulator log and checksum-verification output remain excluded.
ADR-0036, its investigation/evidence and the revised Phase 15E proposal stay
uncommitted; the checkpoint does not approve keyboard animation or Phase 15E.
