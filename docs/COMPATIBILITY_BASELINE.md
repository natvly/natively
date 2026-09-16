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

The default repository compatibility baseline remains singular and explicit: Flutter 3.47.2 / Dart 3.13.2. Historical and existing layout/Flex fixtures keep that provenance.

Phase 8 Stack is an explicit, narrowly scoped exception. Its behavioural oracle profile is pinned independently to:

```text
Flutter:   3.44.8
Dart:      3.12.2
Framework: 058e0af2c2b57e369d905a03ac9748b0ebf543c6
Engine:    0cd610717bde95fd88343c64f81c11ba4e5c0010
```

The Phase 8 Stack oracle intentionally uses Flutter 3.44.8 even though the repository-wide baseline is Flutter 3.47.2. This is acceptable for the currently supported Phase 8 surface because the relevant Flutter implementation was verified on 2026-09-16: `packages/flutter/lib/src/rendering/stack.dart` is byte-for-byte identical at the Flutter `3.44.8` and `3.47.2` tags, with both resolving to Git blob `4a50397da76a5b1a01ded80b249432f846e99220`. The executable `Positioned` definition is also unchanged between those releases, and the executable `Stack` widget definition is unchanged apart from documentation-only differences. No known behavioural divergence therefore exists between these two Flutter versions for the Stack/Positioned semantics covered by Phase 8.

This equivalence is deliberately narrow. It must not be assumed for unrelated Flutter APIs or future Natively phases. If the supported Stack surface expands, or if a future Flutter baseline is adopted, the relevant upstream implementation must be compared again before reusing this oracle profile.

This Stack profile does not change Natively's canonical development/CI SDK and must not be applied retroactively to non-Stack or historical fixtures. The conformance harness selects the required oracle profile by fixture category and validates the exact framework/engine revisions for Stack fixtures.

## Tooling and Local Provenance Note

`tool/flutter_flex_oracle/` continues to enforce the repository Flutter 3.47.2 / Dart 3.13.2 baseline. `tool/flutter_stack_oracle/` separately enforces the Phase 8 Stack profile above. Each generator must refuse an SDK that does not exactly match its own documented oracle profile.


## Compatibility claim

Preferred wording:

> Natively's supported Flutter-like layout APIs conform to the documented Natively fixture set and each fixture category's explicitly pinned behavioural oracle profile.

Avoid:

> Natively is fully Flutter compatible.
