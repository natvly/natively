# natively_native_model

Platform-neutral descriptions of native views, properties, event registrations, and accessibility attributes for Natively.

## Ownership

Per `ARCHITECTURE.md`, `docs/NODE_MODEL.md`, and `docs/MODULE_BOUNDARIES.md`, `natively_native_model` owns:

- Native logical node identity (`NativeNodeId`)
- Platform-neutral view descriptors and types
- Platform-neutral property models and mutations
- Event registration models
- Accessibility descriptor models
- Desired logical native tree representation

## Non-responsibilities

`natively_native_model` does NOT own:

- Host view creation or UIKit/Android Views calls
- Swift, Kotlin, Java, or JNI code
- Element lifecycle or Widget reconciliation (owned by `natively_framework` / `natively_engine`)
- Binary wire encoding or FFI transports (owned by `natively_ffi`)
- Layout algorithms (owned by `natively_layout`)

## Allowed Dependencies

- `natively_foundation`
- `natively_geometry`
- `meta`

## Forbidden Dependencies

- `natively_framework`
- `natively_layout`
- `natively_widgets`
- `natively_engine`
- `natively_runtime`
- `natively_ffi`
- `natively_plugins`
- `natively_cli`
- `dart:ffi`
- `dart:ui`
