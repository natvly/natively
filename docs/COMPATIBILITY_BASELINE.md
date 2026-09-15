# Compatibility Baseline

## Current baseline

Natively's initial Flutter behavioural reference is pinned to:

```text
Flutter: 3.47.2
Dart:    3.13.2
```

This baseline was selected on 2026-09-10.

The Flutter 3.47 line was released in August 2026, and Flutter 3.47.2 is the current stable documentation/runtime baseline at the time this file was created.

## Why pin

Natively conformance results must be reproducible.

Tests must never use a floating target such as:

```text
latest Flutter
stable Flutter
whatever CI installs today
```

without recording the exact version.

## Oracle rule

Every Flutter conformance fixture must record:

```text
flutter_version
dart_version
fixture_schema_version
generation_date
```

Example:

```json
{
  "flutter_version": "3.47.2",
  "dart_version": "3.13.2",
  "fixture_schema_version": 1
}
```

## Updating the baseline

When a newer Flutter stable release is considered:

1. keep the old fixture set
2. generate a new candidate fixture set
3. diff observable behaviour
4. classify differences:
   - irrelevant
   - Flutter bug fix Natively should follow
   - behaviour Natively intentionally keeps
   - new unsupported semantic
5. document the decision
6. update this baseline only after review

Do not overwrite historical oracle results silently.

## Multiple baselines

Natively may eventually support conformance profiles across multiple Flutter versions, but the default development baseline must remain singular and explicit.

## Tooling and Local Provenance Note

The oracle generator in `tool/flutter_flex_oracle/` verifies and records conformance against the pinned Flutter 3.47.2 / Dart 3.13.2 baseline. When local developer workstations have different Flutter versions (e.g., Flutter 3.44.8), the oracle generator will refuse to regenerate fixtures until pointed to an exact Flutter 3.47.2 SDK via `--flutter <path>`. This guarantees fixtures in `tool/conformance/fixtures/` cannot accidentally absorb unpinned local versions.


## Compatibility claim

Preferred wording:

> Natively's supported Flutter-like layout APIs conform to the documented Natively fixture set generated against Flutter 3.47.2.

Avoid:

> Natively is fully Flutter compatible.
