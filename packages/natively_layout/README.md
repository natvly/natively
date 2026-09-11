# natively_layout

Structural layout engine for Natively: BoxConstraints, layout tree algorithms, parent data, and intrinsic measurement contracts.

## Ownership

Per `ARCHITECTURE.md`, `docs/LAYOUT.md`, and `docs/MODULE_BOUNDARIES.md`, `natively_layout` owns:

- Constraints models (`BoxConstraints`)
- Layout node tree and invalidation (`LayoutNode`)
- Parent data contracts (`BoxParentData`, `FlexParentData`, `StackParentData`)
- Pure structural layout algorithms (Flex/Row/Column, Stack, Padding, Align, SizedBox)
- Intrinsic measurement service interfaces
- Geometry output (`Size`, `Offset`, `Rect`)

## Non-responsibilities

`natively_layout` does NOT own:

- FFI transports or C ABI bindings (owned by `natively_ffi`)
- Engine reconciliation or diffing (owned by `natively_engine`)
- Public widget definitions (owned by `natively_widgets`)
- Host platform views or host measurement execution (owned by native hosts)
- Yoga or third-party Flexbox engines (ADR-0001: layout lives in Dart, no Yoga)

## Allowed Dependencies

- `natively_foundation`
- `natively_geometry`
- `meta`

## Forbidden Dependencies

- `natively_framework`
- `natively_native_model`
- `natively_widgets`
- `natively_engine`
- `natively_runtime`
- `natively_ffi`
- `natively_plugins`
- `natively_cli`
- `dart:ffi`
- `dart:ui`
