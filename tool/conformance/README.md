# tool/conformance

Flutter Conformance Harness and Fixture Framework for Natively.

## Purpose

For APIs where Natively claims Flutter-compatible semantics, observable behaviour is verified using externally recorded conformance fixtures.

Per `docs/COMPATIBILITY_BASELINE.md`, the authoritative compatibility oracle is pinned to:

- **Flutter:** `3.47.2`
- **Dart:** `3.13.2`

## Fixture Structure

Every fixture JSON file under `fixtures/` records:

- `id`: unique scenario identifier
- `category`: subsystem (e.g. `layout_box`, `flex`, `padding`)
- `description`: human-readable explanation of the test invariant
- `oracle`: metadata recording `flutter_version`, `dart_version`, `fixture_schema_version`, and `generation_date`
- `input`: declarative parameters and constraint inputs
- `expected_result`: observable geometric results (`width`, `height`, `offset_x`, `offset_y`) or failure states (`is_error`, `error_type`)

See `fixtures/schema_v1_template.json` for a canonical template.

## Rules

1. **No unpinned fixtures:** Never generate fixtures against floating `latest` or `stable` SDKs. The oracle version must be pinned and explicit.
2. **No code copying:** Fixtures record *observable behaviour* (sizes, offsets, assertions), never Flutter internal implementation code.
3. **No manual tampering:** Fixture files must not be hand-edited to make failing tests pass. Diffs must be reviewed when baselines update.
4. **Phase boundary:** Fixtures for concrete widgets and layout will be introduced in subsequent phases (Phase 2+). Phase 0 establishes the schema, validation, and testing infrastructure.
