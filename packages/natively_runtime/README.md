# natively_runtime

Runtime adapter isolating Flutter Zero substrate from Natively framework packages.

## Ownership

Per `ARCHITECTURE.md`, ADR-0005, and `docs/RUNTIME_LIFECYCLE.md`, `natively_runtime` owns:

- `RuntimeAdapter` abstraction
- Application bootstrap lifecycle
- Frame scheduling hook integrations
- Hot reload / reassemble notification bridge (`ext.flutter.reassemble`)
- Hot restart / reset notification bridge (`PlatformDispatcher.registerHotRestartListener`)
- Environment ingress contracts (viewport, density, insets snapshot handoff)
- VM service extension registration

## Non-responsibilities

`natively_runtime` does NOT own:

- Row/Column/Flex semantics (owned by `natively_layout`)
- Element compatibility or reconciliation rules (owned by `natively_framework` / `natively_engine`)
- State lifecycle semantics (owned by `natively_framework`)
- Native property meanings or diffing (owned by `natively_native_model` / `natively_engine`)
- Direct FFI transport execution (owned by `natively_ffi`)

## Allowed Dependencies

- `natively_foundation`
- `natively_engine`
- `meta`

## Forbidden Dependencies

- `natively_geometry`
- `natively_framework`
- `natively_layout`
- `natively_native_model`
- `natively_widgets`
- `natively_ffi`
- `natively_plugins`
- `natively_cli`
- `dart:ffi`
- `dart:ui` (except within isolated platform adapter bindings if ADR approved)

## Consumers of `natively_runtime`

`natively_runtime` is a top-level integration package:

- Framework, layout, native-model, engine, FFI, and plugin packages MUST NOT depend on it.
- Application/bootstrap composition code may depend on `natively_runtime` to initialise the runtime adapter.
- `natively_cli` may interact with runtime tooling only through explicitly documented tooling APIs and must not become a runtime dependency sink.
- Runtime coordinates native reset through an abstract bootstrap/lifecycle contract supplied at composition time; it must not import UIKit, Android host code, JNI implementation, or FFI transport implementation directly.
