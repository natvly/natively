# Relocation validation — 7 November 2026

The four approved framework contracts now have responsibility-specific task folders.
[Chat integration](../chat_example_2026-11-07/FRAMEWORK_WORK.md) retains the reference,
responsive presentation choice, remaining checklist and combined acceptance.

- 100 moved files retain their pre-move SHA-256 bytes; no source remains at a former
  path. The [ledger](RELOCATION.json) records both locations and original hashes.
- Active local Markdown links resolve. Historical combined documents, source fixture
  comments, logs, JSON/capture manifests and historical checksum files are unchanged.
  Old paths in those records resolve through the ledger; they are not current commands.
- The shared UIKit/Android harness is stored once under this task's probes/shared.
  Stretch and text outputs live with their respective responsibility. The independent
  keyboard probe and scheduling regression live with the keyboard responsibility.
- The Android test source adapter points to the relocated tests. Its original bytes
  remain separately as android-tests.historical.gradle in the native-control-sizing
  task. Current commands use android-tests.gradle.
- The three protected Counter files still match the existing protected-before
  manifest. This does not make a claim about unrelated concurrent edits elsewhere.

Run from the repository root:

```sh
dart docs/tasks/app_bar_supplementary_content_2026-11-07/verify_relocation.dart
shasum -a 256 -c docs/tasks/chat_example_2026-11-07/evidence/protected-before.sha256
```

The integrity check verifies the relocation snapshot. A deliberate later edit to a
moved production test must be recorded as new work rather than silently changing its
historical relocation hash. The archived proposal/checksum bytes are immutable.

## Authorized implementation continued

Fresh: 16 AppBar/subtree and keyboard scheduling regressions pass after relocation,
including capability gating, Android no-op, update/clearing and retained subtree
identity. [Output](evidence/implementation/header-keyboard-regressions.log).
The fresh Chat iOS simulator build includes the AppBar/keyboard implementation;
its [build log](../chat_example_2026-11-07/evidence/remaining/implementation/ios-framework-build.log)
remains Chat integration evidence. A build is not visual or keyboard-motion acceptance.
B/T production implementation and combined H/B/T/K screen acceptance remain open.

Earlier independent native and pinned-Flutter probe results are reused unchanged,
not relabeled as fresh integrated passes. [Approval](APPROVALS.md) is preserved;
this organizational correction introduces no approval gate.
