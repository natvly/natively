# Task Specification: Natively CLI Expansion

## Title

Natively CLI Developer and Runtime-Management Command Expansion

## Goal

Extend the Natively CLI surface (`natively_cli`) beyond the initial bootstrap/distribution commands (`create`, `run`, `build`) with a structured, testable command hierarchy. The expanded CLI provides Natively-owned development, diagnostic, and runtime-management commands (`doctor`, `devices`, `clean`, `test`, `runtime`, `version`, and utility commands `format`, `analyze`, `pub`) without leaking Flutter Zero as part of the public developer contract or exposing a generic passthrough command.

## Owning module

`packages/natively_cli`

## Required reading

- `AGENTS.md`
- `ARCHITECTURE.md`
- `docs/MODULE_BOUNDARIES.md`
- `docs/adr/0009-pinned-runtime-provisioning-and-cache-architecture.md`

## Existing abstractions to inspect

- `packages/natively_cli/bin/natively.dart`: Entry point.
- `packages/natively_cli/lib/src/cache/runtime_cache.dart`: Pinned cache and installation management.
- `packages/natively_cli/lib/src/manifest/runtime_manifest.dart`: Authoritative runtime manifest.
- `packages/natively_cli/lib/src/commands/create.dart`: Application scaffolding.
- `packages/natively_cli/lib/src/commands/run.dart`: Application launching.
- `packages/natively_cli/lib/src/commands/build.dart`: Platform artifact compilation.

Existing abstractions inspected:
- `RuntimeCache` (owns cache layout, atomic download, verification)
- `RuntimeManifest` (owns pinned revisions and toolchain metadata)
- `CreateCommand`, `RunCommand`, `BuildCommand` (existing command runners)

Reason a new abstraction is necessary:
- A structured command runner architecture (`NativelyCommand`, `CommandDispatcher`) is necessary to avoid an unmaintainable monolithic switch statement in `bin/natively.dart`, provide uniform `--help` parsing, structured exit codes, and testable command execution without invoking real operating system processes in unit tests.

## Semantic requirements

1. **`natively doctor`**:
   - Evaluates Natively CLI version, managed runtime availability, runtime integrity, Dart/runtime compatibility, Xcode/iOS simulator tooling on macOS, Android SDK, JDK, and Gradle.
   - Outputs status using `[✓] ready`, `[!] warning`, and `[✗] blocking issue` markers.
   - Provides concrete remediation instructions for blocking issues.
   - Returns exit code 0 if all ready (warnings allowed), 1 if blocking issues exist.

2. **`natively devices`**:
   - Discovers iOS simulators/devices and Android emulators/devices.
   - Normalizes platform device discovery into a Natively-owned `NativelyDevice` model (id, name, platform, category, status).
   - Formats a clean tabular output. Does not expose internal engine paths or Flutter SDK internals.

3. **`natively clean`**:
   - Removes project-level build artifacts (`build/`, `.dart_tool/`, `ios/Pods`, `android/.gradle`, `android/app/build`).
   - Strictly preserves `~/.natively/runtimes/` (never touches runtime cache).

4. **`natively test`**:
   - Orchestrates Dart unit/widget tests for the project.
   - Clearly distinguishes Dart framework tests from native platform acceptance tests.

5. **`natively runtime`**:
   - Subcommand `info`: Displays active runtime ID, pinned revisions, cache directory, and verification status.
   - Subcommand `verify`: Validates integrity of installed managed runtime.
   - Subcommand `repair`: Safely re-provisions a corrupt or incomplete runtime using atomic staging.
   - Subcommand `list`: Enumerates installed runtimes in the cache, identifying the active one.
   - Subcommand `prune`: Deletes inactive runtimes, safeguarding the canonical active runtime.

6. **`natively version`**:
   - Prints Natively CLI version, framework version, pinned Flutter Zero revision, and engine revision.

7. **Utility commands (`format`, `analyze`, `pub`)**:
   - Provide standard project workflow helpers invoking underlying Dart toolchain.

8. **Architecture**:
   - Structured command pattern: `CommandRunner` and `NativelyCommand` hierarchy with mockable execution environment for testing.

## Non-goals

- No generic passthrough `natively flutter ...`.
- No interactive logging daemon (`natively logs` deferred to future phase).
- No global config management (`natively config` deferred).
- No new layout, framework, or rendering primitives.

## Public API changes

CLI surface expansion only. No changes to framework packages or runtime packages.

## Architecture changes

None. Aligns with ADR-0009 and `docs/MODULE_BOUNDARIES.md`.

## Edge cases

- Missing Android SDK or Java: Doctor must report non-fatal warning on macOS if iOS is ready, or blocking if building for Android.
- Missing Xcode on non-macOS: Ignored or noted as platform limitation.
- Empty runtime cache: `runtime list` reports no runtimes installed; `runtime verify` reports missing.
- Prune active runtime: Protected by default. `--force` is explicit noninteractive authorization to delete active and inactive runtimes; no additional prompt is implied.
- Paths with spaces: All commands respect project paths containing spaces.

## Required tests

### Unit
- Command registration and `--help` generation for all commands.
- Argument parsing and invalid argument error handling.
- `DoctorCommand` diagnostic evaluation with mock environment (ready, warning, error states).
- `DevicesCommand` output formatting and device model normalization.
- `CleanCommand` target directory removal without touching runtime cache.
- `RuntimeCommand` subcommands (`info`, `verify`, `repair`, `list`, `prune`).

### Integration
- CLI binary execution (`bin/natively`) testing `version`, `doctor`, `runtime info`, `devices`.

## Expected files to change

- `packages/natively_cli/lib/src/command_runner.dart` [NEW]
- `packages/natively_cli/lib/src/commands/doctor.dart` [NEW]
- `packages/natively_cli/lib/src/commands/devices.dart` [NEW]
- `packages/natively_cli/lib/src/commands/clean.dart` [NEW]
- `packages/natively_cli/lib/src/commands/test.dart` [NEW]
- `packages/natively_cli/lib/src/commands/runtime.dart` [NEW]
- `packages/natively_cli/lib/src/commands/version.dart` [NEW]
- `packages/natively_cli/lib/src/commands/format.dart` [NEW]
- `packages/natively_cli/lib/src/commands/analyze.dart` [NEW]
- `packages/natively_cli/lib/src/commands/pub.dart` [NEW]
- `packages/natively_cli/lib/natively_cli.dart` [MODIFY]
- `packages/natively_cli/bin/natively.dart` [MODIFY]
- `packages/natively_cli/test/command_runner_test.dart` [NEW]
- `packages/natively_cli/test/doctor_test.dart` [NEW]
- `packages/natively_cli/test/devices_test.dart` [NEW]
- `packages/natively_cli/test/clean_test.dart` [NEW]
- `packages/natively_cli/test/runtime_command_test.dart` [NEW]
- `docs/CLI.md` [NEW or MODIFY]

## Forbidden implementation shortcuts

- No generic passthrough to `flutter`.
- No executing unverified global Flutter toolchains.
- No deleting `~/.natively/runtimes/` in `clean`.
- No monolithic `switch` statement in `bin/natively.dart`.

## Definition of done

1. All required commands (`doctor`, `devices`, `clean`, `test`, `runtime`, `version`) and evaluated utilities implemented.
2. Structured command architecture with `--help` on all commands.
3. High test coverage with mockable environment.
4. All repository verification checks pass (`./tool/verify.sh`).
5. Native acceptance tests continue to pass.
