# natively_foundation

Foundation primitives, diagnostics, keys, and lifecycle assertions for Natively.

## Ownership

Per `ARCHITECTURE.md` and `docs/MODULE_BOUNDARIES.md`, `natively_foundation` owns:

- Keys (`Key`, `ValueKey`, etc.)
- Diagnostic and assertion mechanisms
- Error types and failure reporting contracts
- Stable IDs and identity tokens
- Small shared utility classes
- Framework lifecycle assertions

## Non-responsibilities

`natively_foundation` does NOT own:

- Layout or geometry algorithms
- FFI bindings or transports
- Widget or Element trees
- UIKit, Android Views, Swift, Kotlin, or JNI
- Native view types or descriptors

## Allowed Dependencies

None (leaf foundation package).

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
- `natively_cli`
- `dart:ffi`
- `dart:ui`
