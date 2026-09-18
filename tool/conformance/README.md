# tool/conformance

Flutter Conformance Harness and Fixture Framework for Natively.

## Purpose

For APIs where Natively claims Flutter-compatible semantics, observable behaviour is verified using externally recorded conformance fixtures.

Per `docs/COMPATIBILITY_BASELINE.md`, the repository-wide compatibility baseline is pinned to:

- **Flutter:** `3.47.2`
- **Dart:** `3.13.2`

Phase 8 Stack and Phase 9 Container fixtures use a separately pinned behavioural oracle profile: Flutter `3.44.8` / Dart `3.12.2`, framework revision `058e0af2c2b57e369d905a03ac9748b0ebf543c6`, engine revision `0cd610717bde95fd88343c64f81c11ba4e5c0010`. The conformance harness selects the expected profile by fixture category; this does not change the repository's canonical development/CI SDK.

## Fixture Structure

Every fixture JSON file under `fixtures/` records:

- `id`: unique scenario identifier
- `category`: subsystem (e.g. `layout_box`, `flex`, `padding`)
- `description`: human-readable explanation of the test invariant
- `oracle`: metadata recording `flutter_version`, `dart_version`, `fixture_schema_version`, and `generation_date`; category-specific generators may additionally record exact `framework_revision`, `engine_revision`, and `generator`
- `input`: declarative parameters and constraint inputs
- `expected_result`: observable geometric results (`width`, `height`, `offset_x`, `offset_y`) or failure states (`is_error`, `error_type`)

See `fixtures/schema_v1_template.json` for a canonical template.

## Rules

1. **No unpinned fixtures:** Never generate fixtures against floating `latest` or `stable` SDKs. The oracle profile for the fixture category must be pinned and explicit.
2. **No code copying:** Fixtures record *observable behaviour* (sizes, offsets, assertions), never Flutter internal implementation code.
3. **No manual tampering:** Fixture files must not be hand-edited to make failing tests pass. Diffs must be reviewed when baselines update.
4. **Phase boundary:** Fixtures for concrete widgets and layout will be introduced in subsequent phases (Phase 2+). Phase 0 establishes the schema, validation, and testing infrastructure.
