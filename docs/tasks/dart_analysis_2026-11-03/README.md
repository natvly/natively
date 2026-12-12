# Task Dart analysis repair — 3 November 2026

## Repository review addendum — 7 November 2026

The results below describe the original 3 November repair checkpoint. Its
protected Counter hashes are historical: subsequent owner application edits mean
the original `audit.json` is not a current whole-workspace preservation check.
The repository review uses separately captured current fingerprints and a scoped
audit; it does not update those historical owner hashes to manufacture a pass.

Review found that the two composition manifests observed by this repair were
stale, uncommitted versions. Their pending edits removed committed provenance and
contained obsolete hashes. The committed manifests are preserved, and
`provenance.json` records both observed and preserved digests. Only their expected
digests in the maintained audit are corrected. Historical result logs remain
unchanged. The [repository review](../repository_review_2026-11-07/README.md)
separates fresh validation from the original results and records the complete
file disposition. Current hosted progress setup is documented
[separately](../native_circular_progress_2026-11-03/maintained-hosted-tests.md).

This repair owns documentation fixtures and evidence tooling. It changes no
framework contract, public API, native ownership, example application or Xcode
source. No architecture change, device creation/operation, Python, temporary-file
cleanup, staging, commit or push is part of it.

## Fresh diagnostic counts and classification

The first fresh `dart analyze docs/tasks --format machine` reported **116** issues:
90 progress, 11 menu, 15 elsewhere. That used the current PATH SDK, Dart 3.13.5
bundled with Flutter 3.47.6. While the baseline was being saved, the coordinated
menu task converted its proposal to Markdown; the retained
[machine output](evidence/analysis-before.txt) consequently contains **105** issues
(90 progress and 15 elsewhere). These are separate observations, not two different
claims about one capture. The [provenance inventory](provenance.json) records both.

| Affected original path, relative to `docs/tasks/` | Classification | Initial issues | Repair |
| --- | --- | ---: | --- |
| `native_circular_progress_2026-11-03/reference/flutter_progress_oracle_test.dart` | Executable Flutter oracle, also retained historical source | 90 | Byte-identical archive at `.dart.txt`; maintained test in its own `oracle/test/` package; six newly visible const lints fixed there. |
| `app_bar_native_menu_2026-11-03/proposed-api.dart` | Unimplemented API proposal | 11 | Menu task owns the conversion to [fenced Markdown](../app_bar_native_menu_2026-11-03/proposed-api.md) and its links. This repair did not edit that directory. |
| `app_bar_avatar_2026-11-03/oracle/test/composition_test.dart` | Executable Flutter oracle | 2 | Add the two required const annotations; preserve original source in `oracle/reference/`. |
| `stage_3_appbar_evidence/android_leading_2026-11-02/application/main.dart` | Historical reproduction source | 2 | Preserve bytes at `.dart.txt`, update links and reproduction references. |
| `stage_3_appbar_evidence/android_leading_2026-11-02/overflow/application/main.dart` | Historical reproduction source | 2 | Same. |
| `stage_3_appbar_evidence/image_scroll_2026-10-26/fixture.dart` | Historical reproduction source | 1 | Same. |
| `stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/results-lifecycle/ordinary-column-publication-reproduction.dart` | Historical reproduction source | 2 | Same; historical filename remains unchanged except for `.txt`. |
| `stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/search-corrections-2026-10-31/sources/followup_keyboard_policy_acceptance.dart` | Historical reproduction source | 2 | Same. |
| Same directory: `followup_search_entry_acceptance.dart` | Historical reproduction source | 2 | Same. |
| Same directory: `search_corrections_acceptance.dart` | Historical reproduction source | 2 | Same. |

The composition Flutter oracle is also verified because its package configuration
is repaired alongside the avatar package. Existing diagnostic-free Dart tools,
tests and fixtures under this directory remain in the analysis scope.

## Integration and provenance

Each Flutter oracle has a separate pubspec, lockfile and analysis options. Flutter
dependencies stay outside the Natively workspace packages. Local options inherit
repository rules and explicitly include their tests. `lints` is an existing
repository development dependency, now declared in the standalone oracle packages
so the inherited lint include resolves. No error suppression or new root analyzer
exclusion is used. Package contexts, rather than a blanket documentation exclusion,
provide the toolchain boundary.

The [oracle runner](../../../tool/evidence/task_oracles.dart) reuses `sdkDocument`
and the evidence command/error handling. It refuses a different SDK before pub,
analysis or tests, requires locked dependency resolution, and runs all three
packages through Flutter. Flutter widget tests use the host test shell and create
no simulator or emulator.

Historical `.dart.txt` files are reproduction inputs, not maintained Dart analysis
units. For native reproduction, copy their contents to the `.dart` destination in
the original instructions (for example a generated application's `lib/main.dart`).
The [source check](../../../tool/evidence/task_sources.dart) also compiles all seven
directly with the workspace package configuration without editing their bytes.
This establishes compiler runnability against current source, not fresh native
behavioral acceptance. Native input, layout, accessibility and visual evidence
remains historical; none was regenerated.

`provenance.json` is the explicit supplementary migration manifest:

- `relocations` maps original historical paths to their byte-preserved archives.
- `oracle_originals` resolves historical oracle pubspec/lock/source entries to
  their original-byte copies while maintained files keep their executable paths.
- `historical_manifests` hashes the unchanged existing manifests. Their original
  entries remain checkpoint evidence; resolve affected paths through this manifest.
- `documents_before` and `documents_after` disclose reproduction/link-only edits.
  Recorded historical document checksums are not relabelled as current checksums.
- `protected` records Counter sources and Xcode files before repair, including
  existing local changes. The audit verifies these exact bytes remain intact.

The [historical checksum extraction](historical-source-checksums.sha256) uses
expected hashes from the original avatar/composition source manifests, the three
search source rows in the original `SHA256SUMS`, and the progress packaging
registration. It remaps paths only. The progress artifact manifest's original
`31acc029…` source hash already differed before this repair: the committed
[registration](../native_circular_progress_commit_2026-11-03/registration.json)
records the formatting-only packaging hash `2ad57c63…`, which is the preserved
archive. No old manifest is overwritten or presented as regenerated.

The complete original manifests may refer to other subsequently changed production
files or removed earlier tooling. Validation here covers affected recorded entries,
all relocated bytes, unchanged manifest bytes, and protected source bytes; it does
not assert every historical manifest describes the current workspace.

## Commands and fresh validation

Run from the repository root; substitute another checkout only if it has the exact
SDK versions/revisions below. The SDK was reused in place; no temporary SDK was
deleted or moved.

```sh
/tmp/avatar-flutter3472/bin/dart analyze docs/tasks tool/evidence/task_oracles.dart tool/evidence/task_sources.dart
/tmp/avatar-flutter3472/bin/dart format --output=none --set-exit-if-changed tool/evidence/task_oracles.dart tool/evidence/task_sources.dart docs/tasks/native_circular_progress_2026-11-03/oracle/test docs/tasks/app_bar_avatar_2026-11-03/oracle/test docs/tasks/app_bar_composition_2026-11-03/oracle/test
/tmp/avatar-flutter3472/bin/dart tool/evidence/task_oracles.dart --flutter /tmp/avatar-flutter3472/bin/flutter
/tmp/avatar-flutter3472/bin/dart tool/evidence/task_sources.dart
/tmp/avatar-flutter3472/bin/dart tool/evidence/audit.dart docs/tasks/dart_analysis_2026-11-03/audit.json docs/tasks/dart_analysis_2026-11-03/evidence/audit-result.json
/tmp/avatar-flutter3472/bin/dart tool/evidence/analysis_test.dart
shasum -a 256 -c docs/tasks/dart_analysis_2026-11-03/repair-checksums.sha256
git diff --check -- docs/tasks tool/evidence/task_oracles.dart tool/evidence/task_sources.dart
git diff --check
```

Inside **each** of the progress, avatar and composition `oracle/` directories the
runner executes these exact Flutter commands:

```sh
/tmp/avatar-flutter3472/bin/flutter pub get --enforce-lockfile
/tmp/avatar-flutter3472/bin/flutter analyze --no-pub --fatal-infos
/tmp/avatar-flutter3472/bin/flutter test --no-pub --reporter expanded
```

Fresh results are retained under [evidence](evidence/): scoped Dart analysis and
formatting, three clean Flutter analyses, **7 passing Flutter tests** (2 progress,
3 avatar, 2 composition), seven compiled historical reproductions, link/hash audit,
and the evidence audit's 21-check regression suite. The final audit passes 115
checks and 150 local links. The scoped whitespace check passes. The full working-tree
`git diff --check` reports existing trailing whitespace in protected
`examples/counter/lib/icon_button.dart:111`; it is intentionally untouched. Assertions and test names are preserved;
oracle source changes are const annotations only. The first Flutter analysis
attempt is retained separately: it exposed six genuine const lints in the newly
resolved progress source; the final run supersedes it.

`repair-checksums.sha256` records the fresh repair documents, configuration,
maintained sources and result logs. It supplements the preserved historical
manifests; it does not replace their recorded evidence.

The SDK guard's negative check uses the installed Flutter 3.47.6 executable and
must exit 1 with `Wrong task oracle SDK`, before any package command:

```sh
/tmp/avatar-flutter3472/bin/dart tool/evidence/task_oracles.dart --flutter /Users/binemmanuel/development/flutter/bin/flutter
```

Remaining diagnostics in the repaired scopes: **0**. This is not full-workspace
analysis; `tmp/` cleanup and unrelated current framework/menu work remain outside
this repair. No full-workspace cleanliness or Phase 15 acceptance is claimed.

## Required task report

Existing abstractions inspected:
- Standalone avatar/composition/navigation oracle packages and pinned baseline.
- `tool/evidence/oracle.dart`, `common.dart`, `audit.dart` and checksum fixtures.
- Existing `.dart.txt` historical reproduction convention and progress packaging
  registration exceptions.

Reason a new abstraction is necessary:
- The progress oracle needs its own Flutter dependency context; it cannot inherit
  Natively's standalone Dart workspace. No new framework abstraction is introduced.
  The two small task runners reuse existing evidence infrastructure.

Root cause / goal: missing oracle package integration and executable-looking
historical/proposed source, plus genuine const lints in maintained tests.
Owning module: documentation fixtures and evidence tooling.
Invariants: preserved test assertions, original evidence bytes/provenance, no Flutter
dependencies in framework packages, no protected source edits.
Architecture change: none.
Unsupported edge cases: historical native scenarios were not rerun on devices.
Follow-up work: none for this scoped repair; menu implementation, native acceptance
and temporary cleanup belong to their existing tasks.

Flutter API verified: existing executable oracle assertions only; no public API
added or admission changed.
Flutter baseline: **3.47.2 / Dart 3.13.2**, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, engine
`a804b261645ef8c13eb3d5c44a5c2fb0340c5539`.
Intentional deviations: none introduced by this repair.
