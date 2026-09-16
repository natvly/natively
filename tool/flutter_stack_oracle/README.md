# Flutter Stack Oracle Generator

Tool for regenerating Natively Phase 8 Stack conformance fixtures against an explicit, reproducible Flutter behavioural reference.

## Phase 8 Stack oracle baseline

The repository-wide compatibility baseline remains Flutter `3.47.2` / Dart `3.13.2` as documented in `docs/COMPATIBILITY_BASELINE.md`.

Phase 8 Stack fixtures intentionally use this separately pinned oracle profile:

- Flutter `3.44.8`
- Dart `3.12.2`
- framework revision `058e0af2c2b57e369d905a03ac9748b0ebf543c6`
- engine revision `0cd610717bde95fd88343c64f81c11ba4e5c0010`

The generator accepts only that exact SDK and revision pair. This is a Stack-oracle choice, not a downgrade of Natively's canonical development or CI toolchain.

## Usage

```bash
python3 tool/flutter_stack_oracle/generate.py \
  --flutter /path/to/flutter_3_44_8/bin/flutter
```

For the current local installation this can be:

```bash
python3 tool/flutter_stack_oracle/generate.py \
  --flutter /Users/binemmanuel/development/flutter/bin/flutter
```

The generator creates a disposable Flutter project, runs the Stack oracle against a temporary copy of `tool/conformance/fixtures/`, validates the recorded SDK provenance, and only then replaces the `category == "stack"` fixture files. A Flutter test or provenance-validation failure therefore leaves the repository fixture set untouched. Non-Stack fixtures are never rewritten.

Review the resulting Stack fixture diff before committing it.

## Fixture field semantics

For a positioned fixed child:

- `left`, `top`, `right`, `bottom`, `width`, and `height` describe Flutter `StackParentData`.
- `child_width` and `child_height` describe the fixed leaf's own preferred/intrinsic size.

This distinction is required because a single edge such as `left` positions a child but does **not** bound that child's width in Flutter. Only `left + right` or an explicit positioned `width` makes the horizontal constraint tight. The same rule applies vertically.

Invalid public `Positioned` constructor combinations are tested in `packages/natively_widgets/test/stack_widget_test.dart`; they are not RenderStack oracle fixtures because the Flutter render object accepts raw parent data independently of the widget constructor assertions.
