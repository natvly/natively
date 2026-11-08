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

### 4. Batch-Capable Measurement Transport
The measurement service exposes both single-request and batch-request operations.

- `measure(request)` preserves the synchronous leaf-layout contract for a request whose geometry is needed immediately.
- `measureBatch(requests)` resolves independently known uncached requests in one packed host crossing.
- `CachedIntrinsicMeasurementService.measureBatch` deduplicates identical misses before crossing the host boundary.

The current Phase 6 layout tree does **not** claim that arbitrary uncached text leaves discovered through generic recursive layout automatically coalesce into one host crossing. Child constraints can depend on earlier measured sizes, so a generic speculative discovery pass would risk incorrect constraints.

Any future multi-child layout algorithm that can prove several intrinsic requests are independent may use `measureBatch` directly. Phase 7 Flex must review whether and where such batching is safe before freezing its hot path.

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

### 9. Phase 6 Request-Surface Enforcement
The platform-neutral `MeasurementRequest` intentionally contains extension seams
for later typography/environment phases, but the Phase 6 production FFI path must
not silently accept semantics it does not implement on both hosts.

The Phase 6 production service therefore fails loudly for non-null/non-default:

- `lineHeight`
- `maxLines`
- `wrappingMode`
- `textScaleFactor != 1.0`
- `locale`
- arbitrary `properties`

`environmentVersion` remains a cache-invalidation seam and does not claim to
change native typography by itself.

`maxHeight` is not intrinsic text-measurement identity in Phase 6. Text shaping is
width-driven; Dart applies the surrounding height constraint after the native
intrinsic size is returned. Both native hosts therefore measure with unconstrained
height.

### 10. Cache Lifecycle & Reset
- The cache is owned by `natively_layout` and scoped to the active application runtime session.
- On hot restart or `reset()`, the measurement cache is cleanly discarded.
- The cache key includes an `environmentVersion` seam to allow future Phase 9 environment invalidations (text scale factor, locale, dynamic font updates) without architectural replacement.

## Consequences

### Positive
- Zero visual pop-in or asynchronous layout jitter.
- Exact native text metrics matching real platform typography.
- Cache hits require 0 FFI calls.
- Independently known uncached requests can resolve in one batched FFI call; identical misses within a batch are deduplicated.
- Color updates generate minimal native property mutations with zero relayout.
- Clean separation between pure Dart layout algorithms and platform-specific measurement.

### Costs
- Native hosts must implement binary decoders for the measurement protocol.
- Multi-child layout algorithms must explicitly batch only requests whose constraints are independently known.
- Native host test suites must verify font resolution and text measurement across platforms.

## Alternatives Considered

1. **Yoga with C++ Text Measurement**: Rejected by ADR-0001.
2. **Asynchronous Post-Mount Measurement (`Future<Size>`)**: Rejected due to layout jumping, flickering, and breaking Flutter-like synchronous layout invariants.
3. **Unconditional One-Call-Per-Leaf Design**: Rejected. Cache hits stay in Dart, the transport is batch-capable, and future multi-child algorithms must batch independent misses where correctness permits.
4. **Character-Width Heuristics (`length * charWidth`)**: Rejected as fragile, inaccurate, and incompatible with native typography.

## Reversal Conditions

Reversal requires a new ADR demonstrating that Dart-owned text measurement caching cannot satisfy correctness or performance goals on supported platforms.

## Accepted bounded paragraph-line amendment — 7 November 2026

The owner approved proposal T and its refined display mapping in
[framework contract](../tasks/trailing_text_layout_2026-11-07/README.md).
`TextWithTrailing` is an experimental Natively extension, not WidgetSpan parity.
It admits untruncated plain Text plus a passive trailing widget and finite
nonnegative gap (default zero). Ordinary Text remains unchanged. Its body uses
the existing passive, nonselectable read-only native text-view owner, retained
across all wrapping/typography updates. Rendering and measurement use identically
configured UITextView/TextView; UILabel metrics must not be borrowed from TextKit.

The existing intrinsic cache owns optional paragraph metrics. Dart owns constrained
size/positions, using native first/final baseline, final occupied interval and
line box. No Dart shaping, glyph estimate or text replay is admitted. A bounded
internal baseline query forwards retained native baselines through transparent
proxies and the first baseline-bearing Row child, including child offsets.
This does not admit Flex baseline alignment or a public RenderBox baseline API.

Internal representation: optional capability `paragraph_metrics_version=1`,
NATM/NATR v24 kind5, existing 16-byte envelope. Request embeds the canonical v2
text record plus alignment/direction; success is 84 bytes with paragraph size,
first baseline, final left/right/top/bottom/baseline and direction. Exact field
types/order/validation are frozen in the approved contract linked above. Ordinary
v1/v2 queries and mutation ABI remain unchanged. Missing capability rejects only
the opt-in composition. Acceptance requires independent display/measurement
agreement, bidi/newlines, narrow/large fitting, retained identity and wire failures.

The request key composes the existing text key with alignment, direction and native
metric identity. Paint and measurement resolve typography from the same inherited
context, including locally overridden text scale; a root environment value must
not replace that local value. No second renderer, editor, transport or
text-measurement algorithm is introduced. Ordinary SelectableText behavior is
unchanged.

