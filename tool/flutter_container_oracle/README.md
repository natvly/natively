# Flutter Container Oracle Generator

Tool for generating Natively Phase 9 Container and BoxDecoration conformance fixtures against an explicit, reproducible Flutter behavioural reference.

## Phase 9 Container oracle baseline

The repository-wide compatibility baseline remains Flutter `3.47.2` / Dart `3.13.2` as documented in `docs/COMPATIBILITY_BASELINE.md`.

Phase 9 Container fixtures use this pinned oracle profile:

- Flutter `3.44.8`
- Dart `3.12.2`
- framework revision `058e0af2c2b57e369d905a03ac9748b0ebf543c6`
- engine revision `0cd610717bde95fd88343c64f81c11ba4e5c0010`

The generator accepts only that exact SDK and revision pair.

### Independent Upstream Verification

The Phase 9 Flutter implementation between `3.44.8` and `3.47.2` was independently verified on 2026-09-16:
- Upstream files for `Container`, `BoxDecoration`, `Decoration`, `Border`, `BorderSide`, `BorderRadius`, `Radius`, `BoxShadow`, `DecorationImage`, clipping, `BoxFit`, and proxy render objects are byte-for-byte identical.
- Relevant `Clip` widgets and `Transform`'s executable implementation are unchanged.
- One known difference in `gradient.dart`: Flutter 3.47.2 added `Gradient.fromColor()` as part of the `ShapeDecoration` color↔gradient interpolation fix (commit `b79192e735bb13bfcb20f982689e9792d5c485cf`), where Flutter's commit explicitly states `BoxDecoration` is unaffected. `ShapeDecoration` is not part of the admitted Phase 9 surface.

Equivalence is strictly limited to the Phase 9 surface verified here and is not broadened to unverified APIs.

## Usage

```bash
dart run tool/flutter_container_oracle/generate.dart \
  --flutter /path/to/flutter/bin/flutter
```

The generator creates a disposable Flutter project, runs the Container oracle against a temporary copy of `tool/conformance/fixtures/`, validates the recorded SDK provenance, and only then replaces the `category == "container"` fixture files. Non-container fixtures are never rewritten.
