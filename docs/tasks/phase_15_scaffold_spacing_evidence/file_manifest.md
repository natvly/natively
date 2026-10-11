# Bottom-spacing correction and keyboard-motion proposal — file manifest

Branch: `phase/15-theme-adaptive-design`. No staging, commits or pushes.

At task entry the shared demo already used bare Text, and the focused review and
Phase 15E preflight were untracked. Their prior work is preserved; this task adds
the explicit bottom SafeArea toggle/diagnostics, approved acceptance/revision
record, and conditional measured-D geometry respectively. The Phase 15D
checkpoint and all historical evidence remain unchanged.

The only production framework file changed is the existing private bar composition.
No native host, engine/runtime, ABI, navigation, dependency or SDK-floor file changed.
ADR-0036 is Proposed; no motion or Phase 15E production code is included.

## Approved production correction

- [packages/natively_widgets/lib/src/scaffold.dart](../../../packages/natively_widgets/lib/src/scaffold.dart)

## Focused deterministic tests and pinned oracle

- [packages/natively_widgets/test/scaffold_body_extension_test.dart](../../../packages/natively_widgets/test/scaffold_body_extension_test.dart)
- [packages/natively_widgets/test/scaffold_floating_action_test.dart](../../../packages/natively_widgets/test/scaffold_floating_action_test.dart)
- [packages/natively_widgets/test/scaffold_test.dart](../../../packages/natively_widgets/test/scaffold_test.dart)
- [tool/flutter_scaffold_oracle/bottom_spacing_test.dart.template](../../../tool/flutter_scaffold_oracle/bottom_spacing_test.dart.template)
- [tool/flutter_scaffold_oracle/fixtures/bottom_spacing.json](../../../tool/flutter_scaffold_oracle/fixtures/bottom_spacing.json)
- [tool/flutter_scaffold_oracle/generate.dart](../../../tool/flutter_scaffold_oracle/generate.dart)

## Shared public demo and real input/native inspection

- [example/counter/android/app/src/androidTest/kotlin/com/natively/android/CounterAcceptanceTest.kt](../../../example/counter/android/app/src/androidTest/kotlin/com/natively/android/CounterAcceptanceTest.kt)
- [example/counter/ios/RunnerTests/RunnerTests.swift](../../../example/counter/ios/RunnerTests/RunnerTests.swift)
- [example/counter/lib/scaffold_demo.dart](../../../example/counter/lib/scaffold_demo.dart)
- [tool/ios_navigation_control/ControlTests.swift](../../../tool/ios_navigation_control/ControlTests.swift)

## Accepted contract references and conditional proposals

- [docs/API_FIDELITY.md](../../../docs/API_FIDELITY.md)
- [docs/LAYOUT.md](../../../docs/LAYOUT.md)
- [docs/SUPPORTED_SURFACE.md](../../../docs/SUPPORTED_SURFACE.md)
- [docs/adr/0035-layout-local-descendant-configuration.md](../../../docs/adr/0035-layout-local-descendant-configuration.md)
- [docs/adr/0036-ios-keyboard-following-geometry.md](../../../docs/adr/0036-ios-keyboard-following-geometry.md)
- [docs/tasks/phase_15_scaffold_bottom_spacing_keyboard_motion_review.md](../../../docs/tasks/phase_15_scaffold_bottom_spacing_keyboard_motion_review.md)
- [docs/tasks/phase_15b_scaffold_preimplementation.md](../../../docs/tasks/phase_15b_scaffold_preimplementation.md)
- [docs/tasks/phase_15c_floating_action_preimplementation.md](../../../docs/tasks/phase_15c_floating_action_preimplementation.md)
- [docs/tasks/phase_15d_body_extension_preimplementation.md](../../../docs/tasks/phase_15d_body_extension_preimplementation.md)
- [docs/tasks/phase_15e_bottom_body_extension_preimplementation.md](../../../docs/tasks/phase_15e_bottom_body_extension_preimplementation.md)

## Retained focused evidence

Every evidence file is listed below, including logs ignored by the repository's
`*.log` rule. No ignore rule or staging action is changed. `SHA256SUMS` covers
the authored files above and all evidence except itself and its generating
checksum-validation log. Raw logs retain their own generated whitespace.

- [README.md](README.md)
- [android/bottom-spacing.json](android/bottom-spacing.json)
- [android/explicit-safe-hidden.png](android/explicit-safe-hidden.png)
- [android/full-keyboard.png](android/full-keyboard.png)
- [android/public-runtime-test.log](android/public-runtime-test.log)
- [checks/analysis.log](checks/analysis.log)
- [checks/architecture.log](checks/architecture.log)
- [checks/format.log](checks/format.log)
- [checks/hygiene.log](checks/hygiene.log)
- [checks/oracle-type-check.log](checks/oracle-type-check.log)
- [dart-tests.log](dart-tests.log)
- [flutter/bare-hidden.png](flutter/bare-hidden.png)
- [flutter/comparison_main.dart.txt](flutter/comparison_main.dart.txt)
- [flutter/explicit-safe-hidden.png](flutter/explicit-safe-hidden.png)
- [flutter/explicit-safe-keyboard.png](flutter/explicit-safe-keyboard.png)
- [flutter/public-runtime.log](flutter/public-runtime.log)
- [flutter/ui-test.log](flutter/ui-test.log)
- [ios/bare-hidden.png](ios/bare-hidden.png)
- [ios/bottom-spacing.json](ios/bottom-spacing.json)
- [ios/explicit-safe-hidden.png](ios/explicit-safe-hidden.png)
- [ios/full-keyboard.png](ios/full-keyboard.png)
- [ios/mounted-test.log](ios/mounted-test.log)
- [ios/ui-test.log](ios/ui-test.log)
- [file_manifest.md](file_manifest.md)
- [documentation check](checks/documentation.log)
- [whitespace check](checks/whitespace.log)
- [checksum validation](checks/checksum-validation.log)
- [SHA256SUMS](SHA256SUMS)

External temporary build products, APKs/result bundles and SDK/comparison projects
are excluded. Full result paths/device evidence are recorded in [README](README.md).
Earlier harness failures are disclosed there and are not passing acceptance.
