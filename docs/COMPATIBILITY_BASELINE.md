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

Phase 8 Stack and Phase 9 Container are explicit, narrowly scoped exceptions. Their behavioural oracle profile is pinned independently to:

```text
Flutter:   3.44.8
Dart:      3.12.2
Framework: 058e0af2c2b57e369d905a03ac9748b0ebf543c6
Engine:    0cd610717bde95fd88343c64f81c11ba4e5c0010
```

The Phase 8 Stack and Phase 9 Container oracles intentionally use Flutter 3.44.8 even though the repository-wide baseline is Flutter 3.47.2.

This was independently verified on 2026-09-16 for the Phase 9 surface:
- The core Phase 9 upstream Flutter implementation files for `Container`, `BoxDecoration`, `Decoration`, borders (`Border`, `BorderSide`), border radius (`BorderRadius`, `Radius`), `BoxShadow`, `DecorationImage`, clipping, `BoxFit`, and proxy render objects are byte-for-byte identical between Flutter `3.44.8` and `3.47.2`.
- Relevant `Clip` widgets (`ClipRect`, `ClipRRect`, `ClipOval`, `ClipPath`) are unchanged between these releases.
- `Transform`'s executable implementation is unchanged.
- One known difference exists in `gradient.dart`: Flutter 3.47.2 added `Gradient.fromColor()` as part of the `ShapeDecoration` color↔gradient interpolation fix (`flutter/flutter` commit `b79192e735bb13bfcb20f982689e9792d5c485cf`). Flutter's upstream commit explicitly notes that `BoxDecoration` is unaffected. `ShapeDecoration` interpolation is not part of the admitted Phase 9 surface.
- For Phase 8 Stack, `packages/flutter/lib/src/rendering/stack.dart` was previously verified byte-for-byte identical between Flutter `3.44.8` and `3.47.2` (Git blob `4a50397da76a5b1a01ded80b249432f846e99220`).

No behavioural divergence exists between these two Flutter versions for the admitted Phase 8 and Phase 9 surfaces. This equivalence claim is strictly limited to the Phase 9 behaviours actually verified and must not be broadened to unverified or future surfaces.

This profile does not change Natively's canonical development/CI SDK and must not be applied retroactively to historical fixtures. The conformance harness selects the required oracle profile by fixture category and validates the exact framework/engine revisions for Stack and Container fixtures.

## Tooling and Local Provenance Note

`tool/flutter_flex_oracle/` continues to enforce the repository Flutter 3.47.2 / Dart 3.13.2 baseline. `tool/flutter_stack_oracle/` and `tool/flutter_container_oracle/` enforce the Phase 8/9 profile above. Each generator must refuse an SDK that does not exactly match its own documented oracle profile.


## Compatibility claim

Preferred wording:

> Natively's supported Flutter-like layout APIs conform to the documented Natively fixture set and each fixture category's explicitly pinned behavioural oracle profile.

Avoid:

> Natively is fully Flutter compatible.
