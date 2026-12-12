# Contributing to Natively

## Before contributing

Read `AGENTS.md`, `ARCHITECTURE.md`, and the specification for the area you are changing.

## Change categories

### Behavioural change

Requires:

- specification alignment
- tests
- conformance update if public semantics change

### Architecture change

Requires an ADR.

### Public API addition

Requires:

- semantic specification
- supported-surface entry
- tests
- documentation
- compatibility classification

### Native boundary change

Requires:

- ABI review
- memory ownership review
- threading review
- Dart test
- native host test

## Pull request expectations

A pull request should state:

- problem
- root cause
- owning module
- affected invariants
- approach
- tests
- unsupported edge cases
- whether an ADR is required
- whether public API changed

## Style

Prefer simple, explicit code.

Avoid:

- speculative abstractions
- broad utility classes
- hidden global state
- dynamic maps for strongly typed internal protocols
- comments that overclaim compatibility
- platform branching in shared layout algorithms

## Public API

Public API is expensive.

If a type does not need to be public, keep it internal.

If an API is experimental, mark it clearly.

## Bugs

Regression tests are required for framework bugs when the bug can be reproduced deterministically.

## Breaking changes

Until Natively reaches a stable release, breaking changes are allowed when they materially improve architecture or semantics.

They must still be documented.


## Runtime feasibility gate

The Flutter Zero feasibility spike (`spikes/flutter_zero/`) has passed with accepted limitations. See `spikes/flutter_zero/RESULTS.md`.

## Toolchain & Dart Version

Natively separates its toolchain into three distinct contracts (see `docs/TOOLCHAIN.md`):

- **Canonical Repository / CI SDK**: `Dart 3.13.2`. Contributors should use this exact version for local formatting, analysis, and verification.
- **Minimum Supported SDK**: `^3.12.0` (provisional lower bound). All package `pubspec.yaml` files declare compatibility with this range.
- **Flutter Compatibility Oracle**: `Flutter 3.47.2` / `Dart 3.13.2` (`docs/COMPATIBILITY_BASELINE.md`).
- **Flutter Zero Runtime Substrate**: Bundles `Dart 3.15.0-37.0.dev` at the runtime pin in `docs/TOOLCHAIN.md` (the original gate evidence in `spikes/flutter_zero/RESULTS.md` used `3.14.0-95.1.beta`). Repository tooling does not depend on this pre-release SDK.

## Contributor Workflow

Every contribution must pass local verification before opening a pull request.

### 1. Setup & Dependency Resolution

Resolve dependencies across the entire monorepo workspace:

```bash
dart pub get
```

### 2. Code Formatting

Natively enforces canonical Dart formatting across all Natively-owned code (`packages`, `test`, `tool`), isolating formatting from the Phase -1 runtime spike:

```bash
# Check formatting without modifying files (used by CI):
dart run tool/format.dart --check

# Automatically apply formatting:
dart run tool/format.dart
```

### 3. Static Analysis & Linting

Strict static analysis is enforced with zero infos or warnings tolerated:

```bash
dart analyze --fatal-infos
```

### 4. Module Boundary & Architecture Validation

Enforces package boundaries per `docs/MODULE_BOUNDARIES.md`:

```bash
dart run tool/verify_architecture.dart
```

### 5. Repository Hygiene & Integrity Validation

Enforces repository integrity, package metadata, gate passing, and phase boundaries:

```bash
dart run tool/verify_hygiene.dart
```

### 6. Automated Testing

Execute the test suites:

```bash
# Run root architecture & hygiene tests:
dart test

# Run Flutter conformance schema tests:
dart test tool/conformance

# Run all package tests:
for pkg in packages/*; do
  if [ -d "$pkg/test" ]; then
    dart test "$pkg"
  fi
done
```

### 7. Unified Local Verification

Run the entire pipeline in one command:

```bash
dart run tool/verify.dart
# or
./tool/verify.sh
```

## Licence status

Unless explicitly stated otherwise, contributions intentionally submitted for inclusion in Natively are licensed under Apache-2.0 as described in section 5 of [LICENSE](LICENSE). Preserve existing third-party notices and identify the source and licence of any third-party material you submit.
