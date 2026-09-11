# natively_cli

Command-line tooling, project creation, and build orchestration for Natively.

## Ownership

Per `ARCHITECTURE.md` and `docs/MODULE_BOUNDARIES.md`, `natively_cli` owns:

- CLI commands (`natively run`, `natively build`, etc.)
- Tooling entry points
- Project scaffolding templates
- Substrate orchestration (wrapping Flutter Zero / Flutter tooling where practical)

## Non-responsibilities

`natively_cli` does NOT own:

- Framework semantics or Widget definitions
- Layout algorithms
- Internal state reconciliation
- Direct FFI bindings

## Allowed Dependencies

- `natively_foundation`
- `meta`

## Forbidden Dependencies

- `natively_geometry`
- `natively_framework`
- `natively_layout`
- `natively_native_model`
- `natively_widgets`
- `natively_engine`
- `natively_runtime`
- `natively_ffi`
- `natively_plugins`
- `dart:ffi`
- `dart:ui`
