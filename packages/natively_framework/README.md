# natively_framework

Declarative framework layer for Natively: Widget, Element, State, BuildContext, and lifecycle contracts.

## Ownership

Per `ARCHITECTURE.md` and `docs/MODULE_BOUNDARIES.md`, `natively_framework` owns:

- Declarative configuration base types (`Widget`, `StatelessWidget`, `StatefulWidget`)
- Persistent lifecycle nodes (`Element`, `State`)
- Scope context (`BuildContext`)
- Key-based identity and element reconciliation matching contracts
- Inherited dependency mechanics
- Dirty-element scheduling interfaces

## Non-responsibilities

`natively_framework` does NOT own:

- Layout algorithms or BoxConstraints (owned by `natively_layout`)
- Native view types or properties (owned by `natively_native_model`)
- Concrete rendering or platform views (owned by native hosts)
- FFI bindings or transports (owned by `natively_ffi`)
- Runtime substrate integration (owned by `natively_runtime`)

## Allowed Dependencies

- `natively_foundation`
- `meta`

## Forbidden Dependencies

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
