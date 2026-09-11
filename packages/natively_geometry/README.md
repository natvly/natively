# natively_geometry

Geometry primitives, vectors, rectangles, insets, and scalar math for Natively.

## Ownership

Per `ARCHITECTURE.md` and `docs/MODULE_BOUNDARIES.md`, `natively_geometry` owns:

- Scalar geometry primitives (`Size`, `Offset`, `Rect`)
- Inset models (`EdgeInsets`)
- Alignment representations (`Alignment`)
- Geometric math and transformations

## Non-responsibilities

`natively_geometry` does NOT own:

- Structural layout algorithms (owned by `natively_layout`)
- Constraints (owned by `natively_layout`)
- Widget or Element lifecycles
- Transport or FFI serialization
- Platform-native conversions

## Allowed Dependencies

- `natively_foundation`
- `meta`

## Forbidden Dependencies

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
