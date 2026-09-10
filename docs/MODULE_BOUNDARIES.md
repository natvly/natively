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

natively_cli
    -> public package metadata/tooling APIs
```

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

Native hosts MUST NOT depend on:

- Dart Widget types
- Element lifecycle internals
- Flutter-like layout semantics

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
| Plugin registration contract | plugins |
| CLI commands | cli |

## Boundary tests

CI should eventually include a dependency-boundary test that scans package imports and rejects forbidden edges.

Architecture should not rely on human memory alone.
