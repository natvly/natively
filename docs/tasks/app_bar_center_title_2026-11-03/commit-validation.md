# Local commit validation — 4 November 2026

The reviewed experimental compact `AppBar.centerTitle` slice is committed
separately from concurrent work. The implementation contract and bounded
acceptance remain in [the implementation report](implementation.md).

## Selected scope

- `natively_widgets` AppBar constructor/property documentation and existing
  compact-alignment resolution, plus its seven focused regression tests.
- Only the centerTitle row/hunk in `docs/API_FIDELITY.md`; the concurrent
  standalone SearchBar audit remains unstaged.
- The centerTitle additions to supported surface, existing capability
  documentation and the owner-approved ADR-0042 amendment.
- This task's assessment/audit, focused application and native-reference source
  fixtures, reproducible commands, compact native screenshots, geometry, result
  logs and provenance. Generated applications, build directories, compiled
  kernels, APKs, xcresults, caches and unrelated work are excluded.

The existing `test/app_bar_center_title_test.dart` location is automatically
discovered by the package's Dart test runner. The archived `.dart.txt` application
is explicitly compiled below; the Flutter oracle is registered by its separate
pinned-SDK reproduction in the assessment evidence index. The task-local native
test remains explicitly opt-in through [its documented target setup](application/README.md),
preserving Counter's native test and Xcode targets. No production source
registration, dependency, capability, protocol or synchronization change is needed.

## Fresh staged-source checks

Validation runs in a disposable export of the Git index, not the shared working
tree. [Validation metadata](evidence/commit/validation.json) records the tested
parent and source/configuration fingerprint. The final staged source and
dependency files are compared byte-for-byte with that export after adding this
report and its logs; documentation/evidence additions do not substitute unstaged
menu sources into the tested snapshot.

| Fresh check | Result |
| --- | --- |
| AppBar centerTitle, icon-button, envelope, search, composition and subtree suites | [229 passed](evidence/commit/widgets.log) |
| Static AppBar layout/cache | [7 passed](evidence/commit/layout.log) |
| Static AppBar, subtree and passive-action measurement/wire | [15 passed](evidence/commit/wire.log) |
| Locked offline workspace dependencies | Resolved without changing the lockfile or manifests |
| Scoped formatting | [Four files unchanged](evidence/commit/format.log): production property, focused test and both archived Dart fixtures |
| Scoped analysis | [Production/focused test](evidence/commit/analysis.log) and [application fixture](evidence/commit/fixture-analysis.log): no issues |
| Archived application registration | [Kernel compilation passed](evidence/commit/fixture-compile.log); output retained only outside the repository |
| Saved native records | Independent geometry, clearing, identity and search assertions passed |
| Evidence inventory | Artifact/owning-source/fixture hashes and task-local Markdown link targets checked |
| Git inventory and whitespace | Only reviewed slice staged; staged whitespace passes |

Run from the staged export's root with the existing Dart SDK (fresh checks used
Dart 3.13.5; the public API oracle baseline remains Flutter 3.47.2 / Dart 3.13.2):

```sh
dart pub get --offline --enforce-lockfile
dart test --reporter expanded \
  packages/natively_widgets/test/app_bar_center_title_test.dart \
  packages/natively_widgets/test/icon_button_app_bar_test.dart \
  packages/natively_widgets/test/app_bar_envelope_test.dart \
  packages/natively_widgets/test/app_bar_search_test.dart \
  packages/natively_widgets/test/app_bar_composition_test.dart \
  packages/natively_widgets/test/app_bar_subtree_test.dart
dart test --reporter expanded packages/natively_layout/test/static_app_bar_cache_test.dart
dart test --reporter expanded \
  packages/natively_ffi/test/static_app_bar_measurement_test.dart \
  packages/natively_ffi/test/app_bar_subtree_measurement_test.dart \
  packages/natively_ffi/test/passive_app_bar_wire_test.dart
dart format --output=none --set-exit-if-changed \
  packages/natively_widgets/lib/src/app_bar.dart \
  packages/natively_widgets/test/app_bar_center_title_test.dart \
  docs/tasks/app_bar_center_title_2026-11-03/application/main.dart.txt \
  docs/tasks/app_bar_center_title_2026-11-03/reference/flutter_center_title_test.dart.txt
dart analyze --fatal-infos \
  packages/natively_widgets/lib/src/app_bar.dart \
  packages/natively_widgets/test/app_bar_center_title_test.dart
dart compile kernel --packages=.dart_tool/package_config.json \
  docs/tasks/app_bar_center_title_2026-11-03/application/main.dart.txt \
  -o /tmp/center-title-application.dill
node docs/tasks/app_bar_center_title_2026-11-03/application/verify-evidence.mjs
node docs/tasks/app_bar_center_title_2026-11-03/application/validate-records.mjs \
  docs/tasks/app_bar_center_title_2026-11-03/evidence/implementation
```

For application analysis, copy the archived file to the temporary export's
`packages/natively/test/center_title_application_fixture.dart` and run
`dart analyze --fatal-infos` on that file. This supplies the owning package's
dependency context; neither copy nor compiled output is staged. An initial copy
under the workspace root produced a dependency-context lint because that root
does not depend on `natively`; the corrected package context passes. No device is involved.
Before committing, `git diff --cached --check` and the exact staged inventory
are checked in the owning repository. The validation metadata records the
source/configuration fingerprint independently of later evidence-only additions.

## Reused evidence and limits

All native application/reference and pinned Flutter oracle results in the
[3 November evidence index](evidence/implementation/README.md) are **reused**.
No new native application, native integration, simulator, emulator or physical
device execution was performed for this commit. The reviewed generated SDK
snapshot predates later concurrent menu changes; recorded native results do not
validate those changes. Historical source manifests describe their recorded
snapshots, not the final commit's complete source tree.

Three recorded logs had only trailing horizontal whitespace normalized for the
commit. [Normalization provenance](evidence/commit/normalized-logs.json) retains
their original and retained hashes. Test statements/results are unchanged; the
implementation artifact manifest hashes the retained bytes.

Null preserves native defaults; Android compact overrides take precedence;
true/false request native center/logical start. Expanded alignment stays
independent. Clearing uses existing removal and preserves compatible State and
native identity. iOS true/false remain documented no-ops. Android centers within
the retained Toolbar, composed content may shift to fit, and integrated search
may leave no visible title space. No compensating offsets or newer UIKit mapping
are introduced. This remains bounded experimental acceptance, not broader
AppBar, menu or Phase 15 completion.

The [pre-commit preservation check](evidence/commit/preservation.json) compares Counter/Xcode and unrelated files with
the start of this commit task. Concurrent changes are preserved, not restored.
Only the centerTitle inventory is staged. All menu, example, Xcode, tooling and
other concurrent edits remain outside this commit. No push or cross-chat
communication is authorized or performed.
