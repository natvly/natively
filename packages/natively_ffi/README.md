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

## Components

- **Wire Protocol (`src/wire/protocol.dart`)**:
  - Little-endian binary protocol header (`NATV`, 16-byte header). The current
    version is `nativelyWireAbiVersion` in this file; bootstrap requires an exact
    host match. Feature capability versions are negotiated separately.
  - Fixed-width opcodes (`NativeOpcode`) and typed property tags (`NativeValueTag`).
  - Canonical host error codes (`NativeHostErrorCode`).
- **Binary Encoder (`src/wire/encoder.dart`)**:
  - Encodes `MutationBatch` into a contiguous `Uint8List` byte buffer with deterministic byte order.
- **Binary Decoder (`src/wire/decoder.dart`)**:
  - Strictly validated parser for fuzz-safe decoding and cross-language verification.
- **C ABI Bindings (`src/transport/bindings.dart`)**:
  - Typed `dart:ffi` bindings to native host C entry points (`natively_ios_*`).
- **FFI Mutation Consumer (`src/transport/ffi_consumer.dart`)**:
  - Implements `MutationConsumer`. Encodes batch once and commits contiguous pointer to native host in 1 FFI call.
- **FFI Event Bridge (`src/transport/ffi_event_bridge.dart`)**:
  - Registers `NativeCallable` callback with host and bridges native interaction events to Dart callbacks.

## Testing
```bash
dart test packages/natively_ffi/test/
```
