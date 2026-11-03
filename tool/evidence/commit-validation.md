# Tooling migration — local commit packaging

This packages the reviewed migration separately from concurrent progress-indicator
work. No production framework, protected example or Xcode project changes belong
to this commit. Phase 15 remains open. Validation operates a disposable export of
the Git index, with no devices, generated application builds or accepted-fixture
refreshes.

## Scope and provenance

- The 40-entry inventory includes 38 recovered original sources and two lost
  untracked composition sources. Original hashes remain historical provenance.
- The composition source inventory is preserved from `c72366e`; the artifact
  inventory retains `commit-validation.md` and every committed entry. Only the
  evidence README/source-manifest hashes change for migration annotations.
  Corrected manifest content is staged directly; existing working overlays are
  preserved. Their stale pre-commit inventory changes are excluded.
- Only the tooling-language policy is staged from AGENTS.md. The separate
  simulator/emulator-creation policy remains outside this commit.
- Ignored compact verification logs are explicitly included. Raw movies, SDKs,
  native build trees, personal files, heap dumps and broad planning are excluded.
- Packaging also corrects documentation-only command arguments: navigation gets
  one log-directory argument; entry traversal gets its actual profile/arguments;
  timing takes a log directory; white-row output is CSV; capture recipe generation
  must be followed by execution. These do not change checking semantics.

## Fresh staged-snapshot validation

The first exported index tree was
`edfda36d44f219023f55286779f69310d7646c10`. The final export repeats the focused
checks after adding this record, compact logs and regenerated manifests; executable
sources and test inputs are unchanged. The export contains committed framework
sources, not concurrent progress-indicator edits. Dependency resolution is offline.

| Check in the exported snapshot | Result / retained log |
|---|---|
| `dart run tool/evidence/self_test.dart` | 21 checks; [log](verification/staged-self.log) |
| `dart run tool/evidence/analysis_test.dart` | 21 checks; [log](verification/staged-analysis.log) |
| `dart run tool/evidence/verification_test.dart` | 8 checks; [log](verification/staged-verification.log) |
| `dart run tool/evidence/protocol_test.dart` | 14 checks; injected cleanup failure is expected; [log](verification/staged-protocol.log) |
| `dart run tool/evidence/native_paths_test.dart` | 12 fake-native checks, no devices; [log](verification/staged-native-paths.log) |
| `dart run tool/evidence/recipe_test.dart` | 4 checks; [log](verification/staged-recipes.log) |
| `dart run tool/evidence/contrast_test.dart` | 6 regions / 7 pairs; [log](verification/staged-contrast.log) |
| `dart run tool/evidence/android_support_test.dart` | 5 checks; [log](verification/staged-android-support.log); full 120-second fake-process timeout evidence reused from [earlier log](verification/android-support.log) |
| `dart test test/tool/android_acceptance_selection_test.dart` | 12 tests; [log](verification/staged-android-selection.log) |
| Tooling analysis and formatting | No issues / 33 files unchanged; [analysis](verification/staged-analyzer.log), [format](verification/staged-format.log) |
| Both Swift helpers and generated Android shell syntax | Pass; [commands and results](verification/staged-native-checks.log) |

Packaging checks independently enumerate all 40 replacements / 38 tracked source
deletions; parse every replacement command; check newly added documentation links,
all retained tooling-evidence links and all composition artifact hashes; reject
executable Python files/commands; and verify the staged scope and protected hashes.
The retained source/artifact checksums are checked from the final exported index.
`git diff --cached --check` passes. Original-source hashes were verified directly
against the 38 pre-removal Git blobs before staging.

The checksum list describes committed/staged bytes. Use a clean checkout or index
export: preserved AGENTS/composition working overlays intentionally differ. See
[the evidence README](verification/README.md) for the export command. Three trailing
spaces in two earlier logs, and trailing whitespace/empty EOF lines in fresh excerpts, are stripped
only for packaging; original digests for changed earlier logs are recorded in
`manifest.json`. No assertions, failures or substantive output lines are removed.

## Reused execution and remaining limits

The [verification report](verification.md) and [compact evidence](verification/README.md)
record the fresh pre-packaging runs of both exact pinned Flutter SDKs (46 Flex,
35 Stack candidates) and independent accepted-fixture/provenance comparisons.
Those oracle results and actual iOS 26.4 / Android API 37 input/capture execution
are reused; no device suite is rerun for packaging. API 24's encoder failure was
correctly rejected. The composition commit's Swift reproduction is also reused.

Missing historical manifests/executed sources and some external media prevent
exact historical replay. The two lost scripts' exact source parity is unknown.
Physical-device paths have simulated-command coverage only. This commit certifies
replacement checking capability with required inputs, not fully reproduced
historical checks or renewed feature/accessibility acceptance.
