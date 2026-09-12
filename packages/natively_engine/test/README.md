# natively_engine

Reconciliation, lifecycle scheduling, native-state diffing, and mutation batch generation pipeline for Natively.

## Ownership

Per `ARCHITECTURE.md`, `docs/RECONCILIATION.md`, and `docs/MODULE_BOUNDARIES.md`, `natively_engine` owns:

- Framework lifecycle execution loop
- Dirty-element scheduling and build queues
- Element tree reconciliation against widget configurations
- Layout invocation and invalidation coordination
- Native-state diffing between current and next logical native states
- `MutationBatch` production (ADR-0003: single mutation pipeline)

## Status

Activated and implemented in Phase 3. Provides `ProductionDirtyQueue` (implementing `ElementScheduler`), `NativeDiffer` (deterministic mutation ordering per `docs/MUTATION_ORDERING.md`), `NativelyEngine` execution and flush coordination, and reentrancy/commit failure protection.

`MutationConsumer.consume(batch)` is an atomic commit contract: on failure, observable host state must remain unchanged so the engine can safely retain its previous committed snapshot and retry. A non-empty batch is never considered committed unless a consumer successfully accepts it.

## Non-responsibilities

`natively_engine` does NOT own:

- FFI binary wire encoding or transports (owned by `natively_ffi`)
- Platform-native UI views or hosts (owned by native hosts)
- UIKit- or Android-specific semantics
- Concrete widget definitions (owned by `natively_widgets`)
- Runtime substrate adapter hooks (owned by `natively_runtime`)

## Allowed Dependencies

- `natively_foundation`
- `natively_framework`
- `natively_layout`
- `natively_native_model`

## Forbidden Dependencies

- `natively_widgets`
- `natively_ffi`
- `natively_runtime`
- `natively_plugins`
- `natively_cli`
- `dart:ffi`
- `dart:ui`
