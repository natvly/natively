# Toolchain and Version Architecture

This document defines Natively's toolchain versioning architecture, canonical development environments, and version contract separation.

## The Three Version Contracts

Natively maintains three distinct version contracts that must remain conceptually separate. Changes to one contract must not silently alter the others.

```text
+-------------------------------------------------------------------------+
| 1. REPOSITORY / DEVELOPMENT / CI SDK                                    |
|    Dart: 3.13.2 (exact stable release)                                  |
|    Owns: repo formatting, static analysis, validators, root tests,     |
|          conformance harness tooling, package compilation.              |
+-------------------------------------------------------------------------+

+-------------------------------------------------------------------------+
| 2. FLUTTER COMPATIBILITY ORACLE                                         |
|    Flutter: 3.47.2                                                      |
|    Dart:    3.13.2                                                      |
|    Owns: observable geometry, layout invariants, error expectations,    |
|          and public API fidelity when claiming Flutter compatibility.   |
|    Spec: docs/COMPATIBILITY_BASELINE.md                                 |
+-------------------------------------------------------------------------+

+-------------------------------------------------------------------------+
| 3. FLUTTER ZERO RUNTIME SUBSTRATE                                       |
|    Remote:   https://github.com/knopp/flutter_zero.git                  |
|    Revision: 851a7be53b09c99a7ca52a5f32e5b627592ba1de                  |
|    Tooling:  3.48.0-0.4.pre (master)                                    |
|    Engine:   4d75e2f08def56953383c330651a2101544b8836                  |
|    Dart SDK: 3.14.0-95.1.beta                                           |
|    Owns: runtime adapter substrate, AOT runtime, thread pump, hot       |
|          reload/restart platform integration during execution.          |
|    Spec: spikes/flutter_zero/RESULTS.md                                 |
+-------------------------------------------------------------------------+
```

### Contract Separation Invariants

1. **Repository tooling does NOT depend on Flutter Zero's Dart SDK**:
   Flutter Zero bundles a pre-release beta Dart SDK (`3.14.0-95.1.beta`). Natively's repository tooling, static analysis, linter rules, code formatting, and package constraints must never depend on or track this pre-release beta SDK.

2. **Compatibility oracle is distinct from runtime substrate**:
   When Natively validates layout or lifecycle behaviour against Flutter, it evaluates against the pinned compatibility oracle (`Flutter 3.47.2` / `Dart 3.13.2`). The Flutter Zero substrate is an execution target, not an oracle for layout semantics.

3. **Canonical CI is pinned**:
   CI must never use floating channels such as `stable`, `latest`, `beta`, or `dev`. A floating channel permits third-party toolchain releases to alter formatting, analysis, or resolution without repository changes.

---

## SDK Version Policy

### Canonical Verification SDK: Dart 3.13.2

`Dart 3.13.2` is Natively's canonical repository development and CI verification SDK.

- It is an exact stable release.
- It matches the Dart SDK version of the Flutter 3.47.2 compatibility baseline.
- It is the authoritative version for `dart format`, `dart analyze`, hygiene validation, and canonical CI gate checks.
- Canonical formatting operates on Natively-owned code (`packages`, `test`, `tool`) via `dart run tool/format.dart` and strictly isolates the Phase -1 Flutter Zero runtime spike (`spikes/flutter_zero/spike_app/**`), matching the analyser exclusion.

### Minimum Supported SDK: `^3.12.0` (Provisional)

All workspace packages and the root workspace declare:

```yaml
environment:
  sdk: ^3.12.0
```

- **Intent**: `^3.12.0` represents Natively's provisional minimum supported Dart language/SDK range (`>=3.12.0 <4.0.0`).
- **Distinction**: The SDK constraint defines the supported ecosystem compatibility range for downstream consumers. The canonical SDK (`3.13.2`) defines the exact reproducible development and verification environment.
- **Verification**: In CI, the canonical `validate` job executes under `Dart 3.13.2`. A secondary minimum-SDK compatibility job tests the lower bound (`Dart 3.12.0`) to ensure packages resolve and analyse cleanly without claiming untested compatibility.

---

## Contributor Environment Setup

Contributors should use the canonical Dart SDK (`3.13.2`) for local development:

```bash
# Check local Dart version
dart --version

# Run local verification pipeline
./tool/verify.sh
```

If using an environment with Dart `>=3.12.0 <4.0.0` (such as local `3.12.2`), code will resolve and compile, but canonical CI will enforce formatting and static analysis against `3.13.2`.

### Windows / PowerShell

Use an installed standalone Dart `3.13.2` SDK for canonical repository
verification. A Flutter-bundled Dart SDK is only suitable when its exact
version is also `3.13.2`; a nearby stable version, such as `3.13.0`, is not
the canonical toolchain.

From the repository root, verify the executable selected by `PATH` before
resolving dependencies or formatting code:

```powershell
dart --version
# Expected: Dart SDK version: 3.13.2

dart pub get
dart run tool/verify.dart
```

If `dart --version` does not report `3.13.2`, correct `PATH` or invoke the
intended SDK explicitly before treating local verification results as
canonical. The minimum SDK range can be used for a smoke check, but it does
not replace the canonical quality gate.

## CLI development commands

`natively format`, `analyze`, `pub` and `test` use `NATIVELY_DART` when set,
otherwise the Dart executable running the CLI. They validate a stable SDK within
`>=3.12.0 <4.0.0`; beta/runtime SDKs are rejected. Canonical repository verification
still requires exactly 3.13.2. This compatibility check does not claim that every
accepted SDK version is the canonical formatter.

Managed run/build uses the separately pinned embedded runtime SDK. Runtime
verification checks its executable version, engine content identity, cache stamps,
required artifacts and actual Git revision. See `docs/CLI.md` for cache environment
precedence and the difference between completeness checks and cryptographic checks.
