# natively_plugins

Plugin registration contracts and host capability integration for Natively.

## Ownership

Per `ARCHITECTURE.md`, `docs/PLUGIN_SYSTEM.md`, and `docs/MODULE_BOUNDARIES.md`, `natively_plugins` owns:

- Plugin registration contracts
- Platform capability query contracts
- Plugin host bridge specifications

## Non-responsibilities

`natively_plugins` does NOT own:

- Structural layout algorithms (owned by `natively_layout`)
- Mutation diffing and engine pipelines (owned by `natively_engine`)
- FFI transport implementation (owned by `natively_ffi`)
- Concrete native platform views (owned by native hosts)

## Allowed Dependencies

- `natively_foundation`
- `natively_framework`
- `natively_native_model`
- `meta`

## Forbidden Dependencies

- `natively_geometry`
- `natively_layout`
- `natively_widgets`
- `natively_engine`
- `natively_runtime`
- `natively_ffi`
- `natively_cli`
- `dart:ffi`
- `dart:ui`
