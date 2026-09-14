# ADR-0012: Native Text Measurement and Foundational Styling Architecture

**Status:** Accepted

## Context

Natively renders real platform controls (`UILabel` on iOS, `TextView` on Android) while retaining deterministic Dart-owned structural layout (`ADR-0001`).

Prior to Phase 6, text leaf layout relied on explicit tight constraints or testing fakes. Real applications require text controls to determine their intrinsic dimensions according to platform font rendering, shaping, kerning, line-breaking, and typography rules.

However, text measurement introduces critical architectural risks:
1. **Asynchronous Layout Trap**: Exposing an asynchronous intrinsic measurement contract (`Future<Size>`) forces the framework to mount guessed geometry, wait for native measurement, relayout, and visibly move UI elements (layout thrashing / visual pop-in).
2. **Excessive Boundary Crossings**: Making one synchronous FFI call per text node on every layout pass introduces an unacceptable cross-boundary overhead, violating the permanent hot-path rule (`PERF-003`, `PERF-006`, `PERF-011`).
3. **Style Drift**: If text measurement and native control rendering use independent font/style resolution pipelines, text may be measured with one font/size and rendered with another (causing clipping, overflow, or trailing whitespace).
4. **Invalidation Thrashing**: If non-metric properties (such as text color) invalidate measurement caches, trivial UI updates trigger expensive remeasurement and structural relayout.

## Decision

### 1. Synchronous Layout Semantics with Leaf Native Delegation
Natively structural layout observes **synchronous, deterministic** measurement semantics:
```text
layout requires text size
        ↓
measurement resolved
        ↓
layout continues / finalises
```
Native hosts never own structural layout, parent positioning, flex allocation, or subtree geometry. Native text measurement is strictly a **leaf capability** providing intrinsic information only.

### 2. Cache-First Architecture
Measurement queries are evaluated against an in-memory `MeasurementCache` in Dart:
- **Cache Hit**: Resolves immediately in pure Dart with **zero** native/FFI crossings.
- **Cache Miss**: Handled through a typed, batch-oriented native transport.

### 3. Native Measurement Request & Wire Protocol
Measurement requests cross the C ABI via a contiguous Little-Endian binary protocol (`NATM` / `NATR`):
- Header framing: 16 bytes (`Magic 0x4D54414E`, Version 1, RequestCount, PayloadByteLength).
- Symmetrical C ABI entry points:
  ```c
  int32_t natively_ios_measure_text(const uint8_t* request_bytes, uint64_t request_len,
                                    uint8_t* response_bytes, uint64_t response_capacity,
                                    uint64_t* out_response_len);
  int32_t natively_android_measure_text(const uint8_t* request_bytes, uint64_t request_len,
                                        uint8_t* response_bytes, uint64_t response_capacity,
                                        uint64_t* out_response_len);
  ```
- Unconstrained dimensions are represented explicitly as `-1.0` (avoiding non-canonical infinity representations).
- All length fields and string byte counts are length-bounded and validated.

### 4. Controlled Two-Pass Measurement Resolution
When uncached text measurements are encountered during layout flushing:
1. **Pass 1 (Discovery & Collection)**: Layout identifies uncached `MeasurementRequest`s and records them in the pending batch.
2. **Batch Native Dispatch**: The pending batch is packed into a single binary buffer and dispatched across the FFI boundary in **exactly one** native host crossing.
3. **Cache Population**: Results are written into the `MeasurementCache`.
4. **Pass 2 (Deterministic Layout)**: Affected layout nodes execute layout with guaranteed cache hits.

For isolated single-node layout (e.g. testing or ad-hoc queries), the service also supports synchronous single-item FFI resolution.

### 5. Threading and Reentrancy
- Host measurement occurs strictly on the platform UI thread (`main` thread).
- Native measurement is a pure query: it must not mutate live platform views, attach to view hierarchies, dispatch events, or re-enter the framework.

### 6. Separation of Measurement Identity from Render State
`TextStyle` properties are strictly partitioned:
- **Measurement-Affecting**: `fontSize`, `fontWeight`, `fontStyle`, `fontFamily`. Any change invalidates the measurement cache key and triggers layout invalidation.
- **Render-Only**: `color`. Any change retains the cached measurement, avoids structural relayout, preserves `LayoutNode` geometry, preserves `NativeNodeId` and native view identity, and emits a single native property mutation.

### 7. Unified Platform Style Resolution
Measurement and control configuration share the identical platform style resolution helper:
- iOS: `NativelyTextStyleResolver` resolves `UIFont` for both `boundingRect` and `UILabel.font`.
- Android: `NativelyTextStyleResolver` resolves `Typeface` and pixel text size for both `StaticLayout` and `TextView`.

### 8. Unit Conversion & Density
- Natively layout operates in logical units.
- iOS maps logical units 1:1 to points.
- Android converts logical units to physical pixels via density scaling (`px = logical * density`, `logical = px / density`) using ceiling arithmetic to prevent truncation.

### 9. Cache Lifecycle & Reset
- The cache is owned by `natively_layout` and scoped to the active application runtime session.
- On hot restart or `reset()`, the measurement cache is cleanly discarded.
- The cache key includes an `environmentVersion` seam to allow future Phase 9 environment invalidations (text scale factor, locale, dynamic font updates) without architectural replacement.

## Consequences

### Positive
- Zero visual pop-in or asynchronous layout jitter.
- Exact native text metrics matching real platform typography.
- Cache hits require 0 FFI calls.
- N uncached text nodes resolve in 1 batched FFI call.
- Color updates generate minimal native property mutations with zero relayout.
- Clean separation between pure Dart layout algorithms and platform-specific measurement.

### Costs
- Native hosts must implement binary decoders for the measurement protocol.
- Layout engine coordinates two-pass resolution for batch misses.
- Native host test suites must verify font resolution and text measurement across platforms.

## Alternatives Considered

1. **Yoga with C++ Text Measurement**: Rejected by ADR-0001.
2. **Asynchronous Post-Mount Measurement (`Future<Size>`)**: Rejected due to layout jumping, flickering, and breaking Flutter-like synchronous layout invariants.
3. **One Synchronous FFI Call Per Text**: Rejected due to unacceptable boundary crossing overhead on large text trees.
4. **Character-Width Heuristics (`length * charWidth`)**: Rejected as fragile, inaccurate, and incompatible with native typography.

## Reversal Conditions

Reversal requires a new ADR demonstrating that Dart-owned text measurement caching cannot satisfy correctness or performance goals on supported platforms.
