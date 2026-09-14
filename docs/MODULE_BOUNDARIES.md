# Module Boundaries

## Purpose

This document defines module ownership and allowed dependency direction.

Breaking these rules requires an ADR.

## Dependency graph

```text
natively_foundation

natively_geometry
    -> foundation

natively_framework
    -> foundation

natively_layout
    -> foundation
    -> geometry

natively_native_model
    -> foundation
    -> geometry

natively_widgets
    -> foundation
    -> framework
    -> layout
    -> native_model

natively_engine
    -> foundation
    -> framework
    -> layout
    -> native_model

natively_ffi
    -> foundation
    -> native_model

natively_plugins
    -> foundation
    -> framework
    -> native_model

natively_runtime
    -> foundation
    -> engine

natively_cli
    -> public package metadata/tooling APIs

natively (composition root, ADR-0008)
    -> foundation
    -> geometry
    -> framework
    -> layout
    -> native_model
    -> widgets
    -> engine
    -> runtime
    -> ffi
```

## Consumers of `natively_runtime`

`natively_runtime` is a top-level integration package:

- Framework, layout, native-model, engine, FFI, and plugin packages MUST NOT depend on it.
- Application/bootstrap composition code may depend on `natively_runtime` to initialise the runtime adapter.
- `natively_cli` may interact with runtime tooling only through explicitly documented tooling APIs and must not become a runtime dependency sink.
- Runtime coordinates native reset through an abstract bootstrap/lifecycle contract supplied at composition time; it must not import UIKit, Android host code, JNI implementation, or FFI transport implementation directly.

## Forbidden dependency examples

`natively_layout` MUST NOT depend on:

- `natively_ffi`
- `natively_engine`
- `natively_widgets`
- platform host code

`natively_framework` MUST NOT depend on:

- layout algorithms
- native view types
- FFI

`natively_native_model` MUST NOT depend on:

- UIKit
- Android APIs
- Swift
- Kotlin
- JNI
- Element lifecycle

`natively_ffi` MUST NOT depend on:

- Row/Column semantics
- Element lifecycle
- widget classes

`natively_runtime` MUST NOT depend on:

- `natively_geometry`
- `natively_framework`
- `natively_layout`
- `natively_native_model`
- `natively_widgets`
- `natively_ffi`
- `natively_plugins`
- `natively_cli`
- platform host code

Pure framework and layout packages (`natively_foundation`, `natively_geometry`, `natively_framework`, `natively_layout`, `natively_native_model`, `natively_widgets`, `natively_engine`, `natively_ffi`, `natively_plugins`) MUST NOT depend on:

- `natively_runtime`

Native hosts MUST NOT depend on:

- Dart Widget types
- Element lifecycle internals
- Flutter-like layout semantics

## Third-party package boundaries

Third-party packages must depend only on explicitly public extension APIs.

The default dependency direction for third-party Dart packages is:

```text
third-party package
        |
        v
package:natively
```

Internal repository packages are not automatically public extension points merely because they have Dart package boundaries.

Unless an accepted ADR explicitly promotes a public contract, third-party packages MUST NOT depend directly on:

- `natively_engine`
- `natively_runtime`
- `natively_ffi`
- `natively_native_model`
- private native-host headers or implementation files
- Flutter Zero libraries or implementation details
- phase-specific acceptance or diagnostic symbols

`natively_plugins` owns future plugin registration contracts, but it is not yet an admitted public dependency for third-party packages.

A proposal that requires external access to an internal package must first define the public abstraction, compatibility rules, and ownership in an ADR.

See `docs/PACKAGE_ECOSYSTEM.md`.

## Public vs internal API

Each package should expose a minimal public barrel.

Internal files must live under `lib/src/`.

Example:

```text
packages/natively_layout/
  lib/
    natively_layout.dart
    src/
      constraints.dart
      layout_node.dart
      flex.dart
      stack.dart
```

Do not export internal helpers for test convenience.

Prefer test-only friend utilities in dedicated testing packages or test support files.

## No utility dumping ground

Do not create:

```text
common/
utils/
helpers/
misc/
```

as cross-cutting dependency sinks.

A helper belongs with the responsibility it serves.

## Ownership matrix

| Concern | Owner |
|---|---|
| Widget identity | framework |
| State lifecycle | framework |
| BoxConstraints | layout |
| Flex allocation | layout |
| Text measurement contract | layout |
| Actual UILabel measurement | iOS host |
| Actual TextView measurement | Android host |
| Native view descriptor | native_model |
| Native state diff | engine |
| Mutation wire encoding | ffi |
| UIButton creation | iOS host |
| Android Button creation | Android host |
| Runtime substrate isolation & RuntimeAdapter | runtime |
| Hot reload / restart lifecycle hooks | runtime |
| Plugin registration contract | plugins |
| Third-party Dart package dependency surface | `package:natively` |
| CLI commands | cli |
| Application entrypoint (`runApp`) & composition root | natively |

## Boundary tests

CI includes dependency-boundary validation that scans package dependencies and imports and rejects forbidden edges.

Architecture should not rely on human memory alone.
