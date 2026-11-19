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

### Application ownership amendment — 18 November 2026

The owner withdrew the experimental `TextWithTrailing` widget and its dedicated
layout primitive. Surrounding layout and the decision to place metadata inline
belong to the application. Chat composes its message and footer using the
existing multi-child layout extension points.

The existing passive plain `SelectableText` leaf supplies final-line geometry
through the existing `NativeParagraphLayoutNode` on hosts that advertise
paragraph metrics. The retained text view continues to own native glyph layout,
painting and accessibility. The intrinsic cache owns the requests, including the
same inherited scale and direction used for paint. Selectable and rich text and
hosts without kind5 continue to use the previous intrinsic measurement. A
composition that requires final-line geometry needs a capable host. This uses
the established widget, wire format, text renderer and interaction ownership.

## Accepted amendment — native Text line limits (8 November 2026)

Owner approval admits optional positive `Text.maxLines` on the plain and rich
constructors through the existing intrinsic measurement and label owners.
Null preserves unlimited native wrapping; clearing restores that default on the
retained control. Invalid zero/negative values reject. The existing measurement
request's maxLines field is the internal representation; the existing native
property mutation carries a positive integer or null. No new transport or leaf
kind is introduced.

UIKit UILabel.numberOfLines and Android TextView.maxLines own visible line
limits. Native TextKit/StaticLayout measurement uses the same limit. Parent
constraints remain authoritative. Overflow beyond the line allocation is clipped
by the native label, without admitting TextOverflow/ellipsis/fade/softWrap or
custom text shaping. Native glyph metrics are intentionally platform-specific;
full accessibility content remains independent of visible clipping. Defaults and
plain-Text button/AppBar projections remain unchanged unless a line limit is
explicitly configured. See the complete Text audit and
`../tasks/native_text_line_limits_2026-11-08/README.md` for the pinned baseline and
acceptance evidence. This amendment does not admit additional overflow APIs.

## Accepted amendment — resolved native paragraphs (8 November 2026)

The owner approved Section A of
[the consolidated Text contract](../tasks/native_text_line_limits_2026-11-08/TEXT_CONTRACT_DECISION.md).
That section is the exact bounded public and native-owner decision: inherited
DefaultTextStyle, TextStyle.inherit/overflow, explicit per-widget TextScaler or
deprecated scalar, softWrap, and explicit clip overflow. Other overflow enum
values remain outside the admitted production contract. Section B authorizes
independent native comparisons only; it does not authorize their production
painting mechanisms.

Ordinary Text/Text.rich use the existing passive, nonselectable UITextView owner
from initial mount on iOS and TextView on Android. They retain native identity
across compatible updates. This supersedes UILabel for ordinary Text, not native
button/title projections or icon labels. Native shaping and measurement remain
authoritative; Dart resolves inherited configuration, per-font scaled sizes,
constraints and cache identity. No editing/focus behavior is introduced.

Internal representation: extend the existing ParagraphMeasurementRequest and
NativeParagraphLayoutNode owners with optional resolved wrapping/overflow
options. The existing canonical v2 text record carries content, resolved font
sizes and attributed runs. NATM/NATR v25 kind6 adds int32 alignment, int32
direction, uint32 softWrap and uint32 overflow after that embedded record.
The response is the existing 28-byte size/baseline result in a 12-byte typed
record, under the existing 16-byte envelope. Capability
text_paragraph_options_version=1 admits it. Old v1/v2 and v24 kind5 records,
mutation ABI and transports remain unchanged. Full field validation, cache
identity and atomic rejection apply. Exact defaults/precedence, clearing,
single-line projection limits and runtime behavior are in the accepted section.

## Accepted amendment — bounded native paragraph paint (8 November 2026)

The owner approved Section C of the consolidated Text contract, including
capability version 2. Ordinary Text and Text.rich use one retained internal
NativeParagraph leaf on both platforms: a constrained allocation root and one
passive native text child. This supersedes Section A's whole-control mapping.
The root bounds layout, hit testing and accessibility; native glyph paint may
extend beyond it only for visible overflow and remains subject to ancestor clips.
Native text-only masks implement fade; native paragraph truncation implements
ellipsis, including the measured explicit-paragraph null-cap rule. No Dart text
shaping, string truncation, interaction replay or second renderer is admitted.

Dart owns inherited configuration, constraints and metric/cache identity.
Natively owns the allocation-to-paint relationship inside the native leaf.
UIKit/TextKit and Android TextView/StaticLayout own shaping, line metrics, glyph
painting and native accessibility. SelectableText, editing, TextWithTrailing and
single-line native button/title projections keep their existing owners.

Internal representation: NativeParagraph is a passive leaf type in the existing
mutation model, with existing text/font/direction/wrap/maxLines/overflow fields.
NATM/NATR v25 kind6 reuses its uint32 overflow field: clip0, fade1, ellipsis2,
visible3. text_paragraph_options_version=2 admits nonclip; clip remains compatible
with version1. Old request families, wire envelope and transport are unchanged.
Exact precedence, clearing, root/child identity, masks, null-cap behavior and
acceptance are specified in the approved Section C. Approval does not establish
acceptance: mounted rendering must agree with measurement on both platforms.

## Accepted amendment — synchronous native rejection details

Accepted on 2026-11-18 by the coordinating reviewer under the owner's delegated
approval. iOS and Android may provide optional diagnostic output from the
same synchronous measurement call that failed. Use the existing measurement
owner and preserve successful measures, failed statuses, and the NATM/NATR
payloads and their validation. The Dart caller owns the bounded diagnostic
buffer and verifies correlation before attaching the host's reason to the
reported error. No callback into Dart, last-error state, second measurement
exchange or change to native fitting ownership is admitted. Older hosts retain
the legacy call and the contextual numeric status.

[Approved buffer contract and rationale](../tasks/framework_error_reporting_2026-11-18/NATIVE_MEASUREMENT_REASON_PROPOSAL.md)

## Trailing-child measurement decision — 18 November 2026

The coordinating reviewer approved the plain `Text` trailing-child design under
delegated authority. The staged ordinary paragraph v27 query was withdrawn
after the mounted UIKit threshold test found overlaps. Capability 3 and the
unused v27 wire and cache path were removed. ADR-0050 still governs ordinary
iOS `Text` paint. The supported v24 read-only text-view geometry, v25 ordinary
text measurement and optional synchronous diagnostics retain their existing
contracts.

The existing passive text view is under review solely for eligible trailing
composition. Its own line fragments can supply geometry for its paint.
Ordinary iOS `Text` continues using `UILabel`. Any conditional paint ownership
requires separate approval after an independent native placement, lifecycle,
accessibility and performance check. Dart continues to own the composition and
child positions. Wrapped placement needs the full native paragraph height
before applying the composite's own constraints and overflow behavior.

[Design and native evidence](../tasks/chat_example_2026-11-07/INLINE_WIDGET_COMPOSITION_PROPOSAL.md#ordinary-text-measurement-and-compatibility)
