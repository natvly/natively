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

## Runtime provisioning progress

`natively runtime repair` streams managed-runtime provisioning instead of hiding
long-running subprocess output. Interactive terminals receive coloured stage
output and live transfer updates when the underlying tool reports percentages
or transfer rates.

Useful flags:

- `--verbose` shows all runtime provisioning subprocess output.
- `--no-color` disables ANSI colours.
- Setting the standard `NO_COLOR` environment variable also disables colours.

Captured/non-interactive output remains line-oriented so CI logs are readable.
