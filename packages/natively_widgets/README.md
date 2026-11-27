# natively_widgets

Public widget catalogue and adapters connecting widgets to framework, layout, and native model concepts for Natively.

## Ownership

Per `ARCHITECTURE.md` and `docs/MODULE_BOUNDARIES.md`, `natively_widgets` owns:

- Implemented widget components, including `Row`, `Column`, `Padding`, `Text`, and `Button`
- Adapters bridging declarative widgets to layout nodes
- Adapters bridging declarative widgets to platform-neutral native descriptors

## Non-responsibilities

Application code imports `package:natively/natively.dart`, whose explicit export
list is narrower than this internal package barrel. A declaration here is not
automatically an admitted application API. Consult `docs/SUPPORTED_SURFACE.md`
for status and limitations, and `docs/DEVELOPER_GUIDE.md` for usage. These are
repository-root paths, not pages in the generated API reference.

`natively_widgets` does NOT own:

- Layout algorithms or constraint solver (owned by `natively_layout`)
- Native diffing, scheduling, or reconciliation loop (owned by `natively_engine`)
- FFI transport or C ABI serialization (owned by `natively_ffi`)
- Concrete native platform views (owned by native hosts)

## Allowed Dependencies

- `natively_foundation`
- `natively_framework`
- `natively_layout`
- `natively_native_model`

## Forbidden Dependencies

- `natively_engine`
- `natively_runtime`
- `natively_ffi`
- `natively_plugins`
- `natively_cli`
- `dart:ffi`
- `dart:ui`
