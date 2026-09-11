# natively_ffi

Stable C ABI bindings, binary mutation encoding, and FFI transport for Natively.

## Ownership

Per `ARCHITECTURE.md`, `docs/FFI_ABI.md`, and `docs/MODULE_BOUNDARIES.md`, `natively_ffi` owns:

- C ABI bindings and declarations via `dart:ffi`
- Binary wire encoding and decoding of mutation batches
- Memory allocation and ownership lifecycle at the ABI boundary
- ABI version negotiation (`natively_abi_version`)
- FFI transport implementation

## Non-responsibilities

`natively_ffi` does NOT own:

- Widget or layout semantics (does not know what `Row` or `Text` means)
- Element lifecycle or State objects
- Native view rendering or UIKit/Android Views implementations
- Dart-owned layout algorithms (ADR-0001)

## Allowed Dependencies

- `natively_foundation`
- `natively_native_model`
- `ffi`
- `meta`

## Forbidden Dependencies

- `natively_geometry`
- `natively_framework`
- `natively_layout`
- `natively_widgets`
- `natively_engine`
- `natively_runtime`
- `natively_plugins`
- `natively_cli`
- `dart:ui`
