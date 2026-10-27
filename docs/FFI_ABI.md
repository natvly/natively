# FFI ABI Specification

## Purpose

Natively communicates with native hosts through a small, versioned C ABI.

The ABI is a transport boundary, not a widget or layout API.

## Goals

- synchronous host calls on the platform UI thread where appropriate
- low crossing overhead
- deterministic ownership
- stable versioning
- easy native debugging
- no dependence on Swift ABI stability
- no direct Dart dependency on JVM object semantics

## iOS path

```text
Dart
  |
  v
C ABI via dart:ffi
  |
  v
Swift / Objective-C host
  |
  v
UIKit
```

Swift-facing functions exported to Dart must use a C-compatible ABI surface.

## Android path

```text
Dart
  |
  v
C ABI via dart:ffi
  |
  v
C/C++ native shim
  |
  v
JNI
  |
  v
Kotlin / Java host
  |
  v
Android Views
```

Dart FFI does not replace JNI for calling JVM-hosted Android View APIs.

JNI is an implementation detail behind the Natively host boundary.

## ABI version

The host interaction requires explicit version negotiation:

```c
uint32_t natively_ios_abi_version(void);
```

The current mutation protocol is ABI `6` in Dart, Android, and iOS. ABI `6`
adds `CORRECT_SCROLL_OFFSET` (`0x0E`, ADR-0018) to ABI `5`; nothing else
changed, and shared publication fixtures differ only in the header version. Phase 14B
ADR-0027 publication uses ABI `5`. It
implements `PUBLICATION OPEN`, `STAGE`, candidate-scoped `DRAWABLE`, `PUBLISH`,
and exact `PUBLISHED` evidence. `STAGE` carries the accepted identity, increasing
stage revision, required-presentation manifest, and canonical nested mutation
records. `DRAWABLE` reports current-stage native readiness without publishing
the candidate or advancing the Dart published snapshot/generation. `PUBLISH`
revalidates identity and readiness, then applies canonical replacement mutations
on the Android UI thread. Dart promotes its published snapshot/generation only
after matching `PUBLISHED` evidence.

The current worktree also has Android `ABORT`, `QUERY_STATUS`, `STATUS`,
`ABORTED`, and `FAULT` handling with terminal evidence replay. Dart publication
admission is scoped per coherent native boundary: independent sibling requests
can stage and publish in either order, while each exact `PUBLISHED` promotes only
its boundary into the one canonical published snapshot. A request with
`candidateRootId=0` removes an old child without staging a fake candidate;
`oldRootId=0` inserts a candidate without a fake old view. Both native hosts
accept these zero-root paths. A no-slot PUBLISH on a scroll boundary may also carry
unstaged ordinary records for trailing lazy entry roots (accepted ADR-0026
amendment, 2026-10-18); this changes no opcode, field or binary layout. The iOS external decoder accepts the five
PUBLICATION actions and routes them to the production host. Matched
Dart-v5/iOS-v5 Gate E acceptance passed on the exercised iOS 26.0 Simulator,
including lost-PUBLISHED QUERY_STATUS recovery and duplicate-terminal control.
The normal matched A/B navigation flow also passed on the connected iPhone 14
Pro Max. The complete accepted contract is in
ADR-0027. The Dart runtime must reject incompatible host versions with a clear
error. Native text measurement has its own independently versioned ABI and is currently at
measurement ABI v2; both native hosts continue to accept legacy v1 plain-text
requests.

Scoped Navigator retirement is an additive ABI v4 navigation capability, not
an alteration to existing records. New Dart requires
`uint32_t natively_<platform>_supports_scoped_retirement(void) == 1` during
bootstrap, after the ABI version check and before host reset or mutation. A
missing symbol or other value rejects an older v4 host with a clear error.
Within ABI v4, older Dart can use a newer v4 host because existing tags retain
their encoding and
the host emits `navigatorReleased` only in response to the new action. An older
v4 decoder rejects an unknown action/event deterministically, but that late
rejection alone is not a sufficient bootstrap compatibility check.

## Canonical Binary Wire Protocol (ABI v5)

The production transport uses a contiguous, binary, deterministic, length-bounded, Little-Endian wire format.

### 1. Header Framing (16 bytes fixed)

```text
 0                   1                   2                   3
 0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
|                       Magic: 'NATV' (0x5654414E)              |
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
|                       ABI Version: 5                          |
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
|                       Mutation Count                          |
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
|                       Payload Byte Length                     |
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
```

- **Magic**: 4 bytes ASCII `'N', 'A', 'T', 'V'` (`0x5654414E` in Little-Endian `uint32`).
- **ABI Version**: `uint32_t` (currently `5`).
- **Mutation Count**: `uint32_t` specifying the exact number of mutation records in the batch.
- **Payload Byte Length**: `uint32_t` specifying the total length in bytes of all mutation records following the header. The total buffer size must equal `16 + Payload Byte Length`. Any mismatch is rejected.

### 2. Endianness & Numeric Types

- **Byte Order**: Explicit Little-Endian for all multi-byte integers and floating-point values.
- **NativeNodeId**: `uint64_t` (8 bytes).
- **Index**: `uint32_t` (4 bytes).
- **Floating-point**: IEEE-754 64-bit `double` (8 bytes). NaN and infinities are rejected before UIKit application.
- **Strings**: `uint16_t` length prefix followed by UTF-8 encoded bytes without NUL termination.

### 3. Mutation Record Opcodes

Each mutation record begins with a 1-byte opcode (`uint8_t`):

| Opcode | Stage / Mutation | Payload Layout |
|---|---|---|
| `0x01` | `CREATE_NODE` | `nodeId: uint64`, `viewTypeLength: uint16`, `viewTypeUtf8: bytes` |
| `0x02` | `DELETE_NODE` | `nodeId: uint64` |
| `0x03` | `INSERT_CHILD` | `parentId: uint64`, `childId: uint64`, `index: uint32` |
| `0x04` | `MOVE_CHILD` | `parentId: uint64`, `childId: uint64`, `newIndex: uint32` |
| `0x05` | `REMOVE_CHILD` | `parentId: uint64`, `childId: uint64` |
| `0x06` | `SET_FRAME` | `nodeId: uint64`, `x: float64`, `y: float64`, `width: float64`, `height: float64` |
| `0x07` | `SET_PROPERTY` | `nodeId: uint64`, `nameLength: uint16`, `nameUtf8: bytes`, `valueTag: uint8`, `valuePayload: bytes` |
| `0x08` | `REGISTER_EVENT` | `nodeId: uint64`, `eventLength: uint16`, `eventUtf8: bytes` |
| `0x09` | `UNREGISTER_EVENT` | `nodeId: uint64`, `eventLength: uint16`, `eventUtf8: bytes` |
| `0x0A` | `SCROLL_TO` | `nodeId: uint64`, `offset: float64`, `animated: uint8` [, `durationMicros: uint32`, `curveId: uint8` if `animated == 1`] |
| `0x0E` | `CORRECT_SCROLL_OFFSET` | `nodeId: uint64`, `delta: float64` |
| `0x0B` | `ENSURE_VISIBLE` | `nodeId: uint64`, 12x `float64` (`descendantX`, `descendantY`, `descendantWidth`, `descendantHeight`, `paddingLeft`, `paddingTop`, `paddingRight`, `paddingBottom`, `viewportInsetLeft`, `viewportInsetTop`, `viewportInsetRight`, `viewportInsetBottom`), `animated: uint8` [, `durationMicros: uint32`, `curveId: uint8` if `animated == 1`] |

For `SCROLL_TO` (`0x0A`), `offset` must be a finite, non-negative IEEE-754 `float64` (`offset >= 0.0`). If `offset` is negative, NaN, or Infinite (`+Inf`, `-Inf`), hosts return `NATIVELY_ERROR_INVALID_GEOMETRY (-13)` without applying the mutation. `animated` must be `0` (false) or `1` (true). When `animated == 1`, the payload includes `durationMicros` (`uint32` Little-Endian) and `curveId` (`uint8`).
Valid `curveId` values:
- `0x00`: `linear`
- `0x01`: `ease`
- `0x02`: `easeIn`
- `0x03`: `easeOut`
- `0x04`: `easeInOut`
If `curveId > 0x04`, hosts return `NATIVELY_ERROR_INVALID_PROPERTY_TYPE (-12)`.

When an animation completes or is cancelled/interrupted, the native host dispatches a `scrollAnimationEnd` event with an 8-byte Little-Endian IEEE-754 `float64` payload representing the final logical offset.

`CORRECT_SCROLL_OFFSET` (`0x0E`, ADR-0018) shifts a scroll host's current
logical offset by `delta`, a finite `float64` (otherwise
`NATIVELY_ERROR_INVALID_GEOMETRY`); the target must be an existing scroll view
(`UNKNOWN_NODE_ID` / `UNSUPPORTED_VIEW_TYPE`). It is relative to the live
offset, not to the offset Dart last observed, and applies once the batch's
geometry has been applied, so the shift and the content change appear in the
same frame. It never stops a running deceleration or fling: iOS assigns
`contentOffset` (not `setContentOffset(_:animated:)`), and Android shifts the
fling's origin. During the iOS status-bar scroll-to-top exception the offset
shift is not applied; UIKit keeps the offset. It emits no `scroll` event of its
own. It is not admitted in publication staging.

`ENSURE_VISIBLE` (`0x0B`) is a native-backed visibility command, not a second
layout path and not a scroll-offset query. Descendant geometry is expressed in
the scroll content's Dart-computed logical coordinate space. The native host
uses its actual physical offset to decide whether the padded rectangle is
already visible, moves by the minimum required distance when it is obscured,
and emits no ordinary scroll event for its internal reveal animation. Geometry
and inset values must be finite; width, height, padding, and insets must be
non-negative. Animation flags, durations, and curve identifiers use the same
encoding and validation as `SCROLL_TO`.

While keyboard occlusion is non-zero, a host may temporarily extend only the
native scrollable end range enough to reveal a final descendant. That range is
not Dart content geometry. It is removed only after the platform reports that
the keyboard is actually hidden, at which point the physical offset is safely
clamped to the normal content range. A reveal received during native dragging
or deceleration is dropped rather than replayed after interaction ends. User
scroll position is authoritative once a gesture takes ownership of the viewport.

### 4. Typed Property Value Tags

For `SET_PROPERTY` (`0x07`), the `valueTag` byte defines the typed payload:

| Tag | Type | Payload Format |
|---|---|---|
| `0x00` | `NULL` | 0 bytes (explicit host property clear sentinel) |
| `0x01` | `BOOL` | 1 byte (`0x00` = false, `0x01` = true) |
| `0x02` | `INT` | 8 bytes (`int64_t` Little-Endian) |
| `0x03` | `DOUBLE` | 8 bytes (IEEE-754 `float64` Little-Endian) |
| `0x04` | `STRING` | `uint16_t` length prefix + UTF-8 bytes |
| `0x05` | `RECT` | 32 bytes (4x `float64`: x, y, width, height) |
| `0x06` | `SIZE` | 16 bytes (2x `float64`: width, height) |
| `0x07` | `COLOR` | 4 bytes (`uint32_t` ARGB Little-Endian) |
| `0x08` | `ATTRIBUTED_TEXT` | `textLength: uint16`, `textUtf8: bytes`, `runCount: uint16`, followed by `runCount` styled run records: `start: uint32`, `end: uint32` (UTF-16 code unit offsets, validated against `0 <= start <= end <= text.length`), `fontSize: float64` (finite, > 0.0), `fontWeight: uint16`, `fontStyle: uint8` (0=normal, 1=italic), `hasColor: uint8` (0=none, 1=present), [`color: uint32` ARGB if `hasColor == 1`], `fontFamilyLength: uint16`, `fontFamilyUtf8: bytes` |

### 5. Host Error Codes (`int32_t`)

| Code | Identifier | Meaning |
|---|---|---|
| `0` | `NATIVELY_OK` | Batch applied successfully |
| `-1` | `NATIVELY_ERROR_NULL_POINTER` | Null buffer pointer provided |
| `-2` | `NATIVELY_ERROR_INVALID_LENGTH` | Buffer length smaller than 16-byte header |
| `-3` | `NATIVELY_ERROR_INVALID_MAGIC` | Buffer does not start with `'NATV'` |
| `-4` | `NATIVELY_ERROR_UNSUPPORTED_VERSION` | ABI version not supported by host |
| `-5` | `NATIVELY_ERROR_TRUNCATED_BUFFER` | Buffer ends unexpectedly while parsing record |
| `-6` | `NATIVELY_ERROR_UNKNOWN_OPCODE` | Unrecognised mutation opcode |
| `-7` | `NATIVELY_ERROR_UNKNOWN_NODE_ID` | Reference to node not in registry |
| `-8` | `NATIVELY_ERROR_DUPLICATE_NODE_ID` | Attempt to create node ID that already exists |
| `-9` | `NATIVELY_ERROR_INVALID_PARENT` | Specified parent node does not exist |
| `-10` | `NATIVELY_ERROR_INVALID_CHILD_INDEX` | Insertion or move index out of bounds |
| `-11` | `NATIVELY_ERROR_UNSUPPORTED_VIEW_TYPE` | View type string not recognised by host |
| `-12` | `NATIVELY_ERROR_INVALID_PROPERTY_TYPE` | Property value tag incompatible with property |
| `-13` | `NATIVELY_ERROR_INVALID_GEOMETRY` | Frame or scroll offset contains NaN, Inf, or negative dimensions/offsets |
| `-14` | `NATIVELY_ERROR_THREAD_VIOLATION` | Batch commit attempted off the iOS main thread |
| `-15` | `NATIVELY_ERROR_TRAILING_BYTES` | Buffer contains unparsed trailing bytes |
| `-16` | `NATIVELY_ERROR_MALFORMED_UTF8` | String payload is not valid UTF-8 |
| `-17` | `NATIVELY_ERROR_SELF_PARENTING` | Attempt to parent a node to itself |
| `-18` | `NATIVELY_ERROR_ACTIVE_EVENTS` | Attempt to delete a node that still owns active event registrations |
| `-19` | `NATIVELY_ERROR_HOST_NOT_READY` | Host is not ready to receive mutations (e.g. root view not attached) |

## C ABI Entry Points

## Text-input native event payloads (Phase 13)

Text input reuses the existing native event dispatcher; it does not add JSON or
a second transport. Payloads are contiguous little-endian bytes:

- `edit`: `uint32 utf8Length`, exactly that many strict UTF-8 bytes, then
  `int32 selectionBase`, `int32 selectionExtent`, `int32 composingStart`, and
  `int32 composingEnd`. Offsets are UTF-16 code units. An unset pair is
  `(-1, -1)`; otherwise both offsets must be in bounds and composing must be
  normalized.
- `submit`: `uint32 utf8Length` followed by exactly that many strict UTF-8
  bytes.
- `focusChange`: exactly one byte, `0` or `1`.

Decoders reject underflow, overflow/trailing bytes, malformed UTF-8, and invalid
selection/composing ranges. Native callbacks retain ownership of the pointer;
the Dart FFI event bridge copies the payload synchronously before return.

Exported native C interface:

Both iOS (`natively_ios_*`) and Android (`natively_android_*`) expose the identical symmetric C ABI signatures:

```c
// Protocol negotiation
uint32_t natively_ios_abi_version(void);
uint32_t natively_android_abi_version(void);

// One-batch commit boundary
int32_t natively_ios_apply_mutations(const uint8_t* bytes, uint64_t length);
int32_t natively_android_apply_mutations(const uint8_t* bytes, uint64_t length);

// Event callback signature and dispatcher registration
typedef void (*NativelyEventDispatcher)(uint64_t node_id, const char* event_type,
                                        const uint8_t* payload, uint64_t payload_len);
void natively_ios_register_event_dispatcher(NativelyEventDispatcher dispatcher);
void natively_android_register_event_dispatcher(NativelyEventDispatcher dispatcher);

// Host lifecycle
void natively_ios_set_root_view(void* hostViewPtr);
void natively_android_set_root_view(void* hostViewPtr);

int32_t natively_ios_mount_content_root(uint64_t node_id);
int32_t natively_android_mount_content_root(uint64_t node_id);

int32_t natively_ios_is_host_ready(void);
int32_t natively_android_is_host_ready(void);

void natively_ios_reset(void);
void natively_android_reset(void);

// Debug inspection / test instrumentation
void* natively_ios_get_view(uint64_t nodeId);
void* natively_android_get_view(uint64_t nodeId);

uint64_t natively_ios_view_count(void);
uint64_t natively_android_view_count(void);

int32_t natively_ios_trigger_event(uint64_t node_id, const char* event_type);
int32_t natively_android_trigger_event(uint64_t node_id, const char* event_type);
```

## Memory Ownership & Buffer Lifetime

- **Allocation**: Dart allocates contiguous native memory using `malloc`.
- **Validity**: Pointer is valid strictly for the duration of the synchronous `apply_mutations` call.
- **Consumption**: The native host decodes and validates all data synchronously on the main UI thread.
  - On iOS, `UnsafeRawBufferPointer` decodes bytes directly.
  - On Android, the C/C++ JNI bridge creates a zero-copy direct `ByteBuffer` (`env->NewDirectByteBuffer((void*)bytes, length)`) passed into Kotlin `NativelyWireDecoder`, eliminating intermediate heap allocations and buffer copies.
  - The native host must NOT retain the raw pointer or buffer after `apply_mutations` returns.
- **Deallocation**: Dart synchronously deallocates the native buffer in a `finally` block immediately after `apply_mutations` returns.

## Two-Phase Native Batch Handling

To ensure atomic commit semantics without cloning native view objects:
1. **Phase A (Decode & Validate)**: The binary stream is decoded into validated native command structures. Preconditions (node existence, parent existence, child indices, view types, property types, geometry bounds) are checked against shadow registry/hierarchy state. If ANY check fails, the batch is rejected with a typed error code.
2. **Phase B (Apply)**: Validated commands are executed against live platform objects (UIKit `UIView`s on iOS, `View`s on Android). Because Phase A guaranteed validity, Phase B cannot encounter structural or reference failures, preventing halfway-applied native state.

## Clipboard Platform Service ABI

Phase 12 adds three non-view clipboard service entry points per platform:

```c
int32_t natively_<platform>_clipboard_set_text(const uint8_t* utf8_bytes, uint64_t len);
int32_t natively_<platform>_clipboard_get_text(uint8_t* out_buffer, uint64_t capacity, uint64_t* out_len);
int32_t natively_<platform>_clipboard_has_text(void);
```

`clipboard_get_text` supports a size query by passing `out_buffer == NULL` and `capacity == 0`; the host writes the exact UTF-8 byte length to `out_len`. Dart queries the size first, allocates the exact buffer, then performs the read. If clipboard contents grow between those two calls and the supplied buffer is too small, the host returns `NATIVELY_ERROR_INVALID_LENGTH` (`-2`) and writes the new required length to `out_len`; Dart retries with that size. `-18` remains exclusively `NATIVELY_ERROR_ACTIVE_EVENTS` and is never used by clipboard transport.

An empty string passed to `clipboard_set_text` clears Natively's plain-text clipboard content. `clipboard_get_text` then reports zero bytes and `clipboard_has_text` returns `0`. Native host/service failures return a negative error code; Dart surfaces those failures instead of treating them as an empty clipboard.

## Native Text Measurement Protocol (`NATM` / `NATR`)

Android Expressive compatibility narrowing (owner, 2026-10-26): the existing v5
button record retains its shape/corner fields, but Android admits only their
zero/default values. Explicit `buttonShape` / `buttonCornerRadius` mutation
properties are rejected, including explicit zero; omission leaves the native
variant's stateful shape intact. Dart rejects non-null `ButtonStyle.shape` before
transport. Border `side` remains supported. This changes admission, not record
layout or ABI version; iOS is unchanged. See ADR-0037/0042.

### Static AppBar intrinsic measurement v12

Owner-approved ADR-0042 (2026-10-27). The independent optional Android export
`natively_android_static_appbar_measurement_abi_version()` returns 2. Exact
capabilities 1 and 2 select v12; absence/zero/unknown is unsupported. Capability
1 admits presentations 1/2 only; capability 2 additionally admits 0/3. Requests
for 0/3 fail explicitly before transport on capability-1 hosts. It does not alter
button version negotiation: Android content ABI remains 5 (mapping 3), iOS is
unchanged, and context queries keep their existing version. v12 admits only kind
3 records, never context or button records at top level.

All integers and IEEE-754 doubles are little endian. Header: `u32 NATM` magic
0x4D54414E, `u32 version=12`, `u32 count`, `u32 payloadByteLength`. The header is
16 bytes; payload length excludes it and must match exactly. Count is 1..4096;
whole exchange is at most 16 MiB; each record is at most 1 MiB. Record order is
response order. There are no request IDs.

Kind-3 request, in exact order:

| Fields | Encoding |
| --- | --- |
| Envelope | u32 recordByteLength (including itself), u16 kind=3, u16 flags=0 |
| Context | u64 metricContextSerial, f64 density, u16 resource UTF-8 byte length, u16 locale UTF-8 byte length, resource bytes, locale bytes |
| Geometry | f64 allocatedWidth; u8 presentation (0 standard, 1 medium, 2 large, 3 pinned action row), u8 direction (0 RTL, 1 LTR), u8 brightness (0 dark, 1 light), u8 leadingMode (0 none, 1 automatic up, 2 system icon, 3 configured, 4 generic button) |
| Typography | f64 textScale; u16 title UTF-8 byte length, u16 family UTF-8 byte length, title bytes, family bytes; f64 fontSize (0 native default), u16 fontWeight (0 native default or 100..900 in hundreds), u8 fontStyle (255 native default, 0 normal, 1 italic), u8 reserved=0 |
| Leading | u32 nestedByteLength; zero unless mode>=2, otherwise the complete v5 kind-1 button record, including its own u32 length (equal to nestedByteLength) |
| Actions | u32 actionCount (0..4096), followed by that many entries: u8 representation (0 system icon, 1 configured, 2 generic), three reserved zero bytes, then a complete v5 kind-1 button record starting with its own u32 length |

UTF-8 is strict; each string length fits u16. Serial is positive and matches the
current native context. Density and scale are finite positive; width is finite
positive and ceil(width*density) must fit Android's 30-bit MeasureSpec size.
Font size is 0 or finite positive <=4096; scaled pixels must be representable.
No embedded record may extend beyond its enclosing record. Counts, enum values,
reserved bytes, exact record consumption and trailing bytes are validated before
fitting. Nested v5 records obey all existing v5 bounds, UTF-16 span and font
validation; their serial, density, locale and resource identity equal the outer
context, and mapping is exactly 3. Their iOS control/appearance/corner bytes are
zero. Retain all existing metric fields, including effective min/max constraints,
profile, title runs, icon placement and padding. No callbacks, colors, node IDs,
handles or extra fixedSize fields are encoded. Supported fixed sizes are clamped
and tightened by the shared hosted sizing resolver into those min/max fields.

The native fitter constructs detached controls through the rendering factories,
uses public exact-width/unconstrained-height measurement and returns complete
content-only height. Presentation 0 measures MaterialToolbar at its natural
height. Presentation 3 measures the pinned row using the native compact-row
design constraint also used by the mounted collapsing component; it supplies
Dart with the collapsed reservation, not the expanded height. Presentations 1/2
measure the complete expanded component, including title content above the
native resource minimum. An admitted explicit standard toolbarHeight bypasses
default intrinsic fitting. It does not dispatch insets, attach to a window, mutate
mounted controls, register callbacks or re-enter Dart. Preferred button fitting
is input to native Toolbar placement, not a final allocation guarantee.

NATR uses the same 16-byte header, response magic 0x5254414E, version 12 and the
same count. Success record is exactly **52 bytes**: u32 length=52, u16 kind=3,
u16 flags=0, i32 status=0, f64 width, f64 height, u64 hasBaseline=0,
f64 baseline=0, u64 contextSerial. Error record is exactly **12 bytes**:
u32 length=12, u16 kind=3, u16 flags=0, i32 existing intrinsic error status
(-101..-106). A host may instead return the existing negative exchange status
without writing a response; Android currently uses this path for failed batches.
The decoder admits the framed error form as well. Neither form permits a partial
success payload. Existing exchange-level malformed/capacity errors remain unchanged.
Results must be in request order with equal count, serial equal to each request,
finite positive width/height, no baseline and width equal to ceil(requestedWidth *
density)/density within one physical pixel. A failed or invalid result anywhere
fails the whole batch and inserts no new cache entry. Stale context is -104.

Cache identity includes the complete metric request: context, width, presentation,
direction, brightness, scale, title typography and ordered leading/actions with
their effective constraints. Public leadingWidth remains unsupported. Insets are
excluded and handled once by existing structural/safe-area owners. No new
scheduling or layout-resumption contract is admitted.

Owner-approved [ADR-0037](adr/0037-button-content-projection-and-native-fitting.md)
specifies the exact separately tagged NATM/NATR v3 button/context extension and
optional `natively_<platform>_measurement_abi_version` capability. Its tables,
statuses, capacity checks and failed-batch no-cache rule are authoritative for
that extension. Both hosts advertise capability 3 for the verified experimental
direct-plain-Text profile; see the [implementation evidence](tasks/stage_2_text_button_evidence/README.md).
The accepted H1–H3 expansion adds optional
`natively_<platform>_styled_button_measurement_abi_version` (4, mappingVersion 2).
The owner-approved native-first [H4 schema](adr/0037-button-content-projection-and-native-fitting.md#optional-native-titleicon-measurement-v5--exact-approved-revision)
adds optional `natively_<platform>_content_button_measurement_abi_version`
(5, mappingVersion 3), for whole native title/icon fitting and packaged-font
context identity. Its exact request tables, independent goldens and bounded
response rules are authoritative; it has no composed-content/chrome query.
[ADR-0038](adr/0038-adaptive-native-icons.md) (experimental) adds
`content_button_measurement_abi_version` 6 (mappingVersion 4), advertised by
the iOS host only; Android stays at 5. v6 keeps the v5 button record layout and admits icon
resource kind 3 (system symbol). For kind 3:

- the R-byte resource-name field carries the direction-resolved SF Symbol name;
- the u16 weight field carries the symbol weight (100–900, in steps of 100);
- the selector is empty, and the scalar and mirror are zero;
- a v5 request with kind 3, or any malformed kind-3 record, is rejected (-103)
  before mutation;
- the iOS host rejects icon kind 1 (an icon-font glyph) in v5 and v6 requests,
  in `buttonIconTag`, and as the leaf's `fontGlyph` property, because iOS
  renders SF Symbols only. Android keeps kind 1.

NATM/NATR v6 also admits standalone symbol **record kind 2**, distinct from
icon resource kind 2. Its exact request/result schema is defined in
[ADR-0038](adr/0038-adaptive-native-icons.md#standalone-symbol-measurement-record-owner-approved-amendment).
UIKit returns the configured image's natural point bounds; Dart applies parent
constraints. Requests carry context identity, resolved symbol name, point size
and weight. Invalid or unavailable resources fail explicitly; no square
fallback is permitted. Android retains v5 and never receives this record.

Mutations carry the same resource through `systemSymbol` (`Icon` leaf, JSON
`[name, pointSize, weight]`) and `buttonIconSymbol` (with `buttonIconTag` 3). An
unavailable name is rejected; there is no fallback.

The iOS host advertises v11 (mappingVersion 9); v7 introduced mappingVersion 5. v7 retains the v6 framing
and adds icon resource kind 4 for a system symbol whose point size is chosen
by the native control. Its symbol name and weight use the kind-3 fields;
iconSize must be zero, scalar/mirror remain zero and the selector is empty.
This is distinct from kind 2 (an empty icon). v6 rejects kind 4. Standalone
record kind 2 remains available in v7 with mappingVersion 5 and unchanged
explicit point-size semantics. Android continues to advertise v5.

Capability lookup uses min(content host version, 11) for content hosts, then styled v4 or base v3. Missing v5 rejects rich/icon requests rather
than losing content, while preserving legacy operations. Missing v6 rejects
system-symbol requests.
Text continues to use the v1/v2 formats below. Mutation ABI v5, root NATE v3
(192 bytes) and route NATE v2 (176 bytes) are unchanged.

Native text measurement operates through a dedicated, synchronous binary ABI on both platforms:

```c
int32_t natively_ios_measure_text(const uint8_t* request_bytes, uint64_t request_len,
                                  uint8_t* response_bytes, uint64_t response_capacity,
                                  uint64_t* out_response_len);
int32_t natively_android_measure_text(const uint8_t* request_bytes, uint64_t request_len,
                                      uint8_t* response_bytes, uint64_t response_capacity,
                                      uint64_t* out_response_len);
```

### 1. Request Framing (`NATM`)
- **Magic**: `0x4D54414E` ('NATM' Little-Endian uint32).
- **Version**: uint32 (`1` is the legacy plain-text format; `2` is the current format and always includes `spanCount`, which is `0` for plain text and greater than `0` for rich text). Both hosts accept versions 1 and 2.
- **Request Count**: uint32.
- **Payload Byte Length**: uint32.
- **Request Records**:
  - `contentLength: uint16`, `contentUtf8: bytes`
  - `fontSize: float64`, `fontWeight: uint16`, `fontStyle: uint8`, `fontFamilyLength: uint16`, `fontFamilyUtf8: bytes`
  - `maxWidth: float64` (-1.0 if unconstrained), `maxHeight: float64` (-1.0 if unconstrained)
  - `maxLines: int32` (-1 if unlimited), `textScaleFactor: float64`
  - **Version 2 Spans Extension** (when Version >= 2):
    - `spanCount: uint16`
    - followed by `spanCount` records:
      - `start: uint32`, `end: uint32` (UTF-16 code unit range validated against `0 <= start <= end <= content.length`)
      - `fontSize: float64` (finite, > 0.0)
      - `fontWeight: uint16`, `fontStyle: uint8` (0=normal, 1=italic)
      - `fontFamilyLength: uint16`, `fontFamilyUtf8: bytes`

### 2. Response Framing (`NATR`)
- **Magic**: `0x5254414E` ('NATR' Little-Endian uint32).
- **Version**: uint32 (matches request version).
- **Result Count**: uint32.
- **Payload Byte Length**: uint32 (`count * 28`).
- **Result Records** (28 bytes each):
  - `width: float64` (measured logical width)
  - `height: float64` (measured logical height)
  - `baseline: float64` (first line baseline)
  - `status: int32` (0 = OK)

Invalid request buffers or span bounds violations return negative status codes without modifying host state.

## Threading Invariant

All platform object creation, hierarchy modification, property updates, and frame assignments occur strictly on the platform UI thread:
- **iOS**: Validates main thread via `pthread_main_np() != 0` or `Thread.isMainThread`.
- **Android**: Validates UI thread in C++ via `gettid() == getpid()` and in Kotlin via `Looper.myLooper() == Looper.getMainLooper()`.
Any off-thread mutation attempt immediately returns `NATIVELY_ERROR_THREAD_VIOLATION` (-14).

## Native to Dart Event Return Path

1. UIButton uses target/action for `.touchUpInside`, mapped to logical `onPressed`. The earlier `onTap` event remains available for low-level transport tests.
2. The host invokes `NativelyEventDispatcher(node_id, event_type, payload, payload_len)` synchronously; the current button event carries null payload and zero length.
3. Dart `FfiEventBridge` maps the C callback to `NativeEventDescriptor(nodeId, eventType)` and copies any payload before the borrowed native pointer becomes invalid.
4. For an ordinary host-origin event while the engine is idle, `NativelyEngine.dispatchEvent(descriptor)` invokes the registered Dart callback synchronously. The callback may mutate `State` and schedule dirty framework work, but it may not start a nested framework commit. After non-scroll user events, the runtime also ensures at least one deferred Dart event-loop turn when no framework flush is already pending. This is required because an async callback can reach its first `await` while entered synchronously through `NativeCallable.isolateLocal`; the deferred turn lets the queued microtask continuation resume after native ingress unwinds.
5. If native mutation application itself synchronously produces an event while the engine is in `COMMITTING_NATIVE` (for example a programmatic scroll offset or `scrollAnimationEnd`), the copied event is queued by the engine instead of re-entering Dart framework callbacks on the native commit stack.
6. After `apply_mutations` returns successfully, the committed snapshot advances and pending mutation callbacks are acknowledged. The engine then returns to `IDLE` and drains the queued commit-generated events in order. If the native commit fails, commit-generated queued events are discarded with that failed transaction.
7. Any resulting application state changes schedule later framework work; the native event/commit stack is never recursively used for another framework commit.
8. A subsequent framework flush generates and applies the next incremental `MutationBatch` when required.

## Packing and fixed-width C parameters

Records are packed consecutively without padding, record-length prefixes, or alignment requirements. The opcode determines each record's shape; strings supply their own byte length. The Swift decoder copies integer bytes into aligned local storage before interpreting them. A record may begin at any byte offset.

The C boundary uses fixed-width `uint64_t` for mutation-buffer length, event payload length, and view count. Dart binds these as `Uint64` / `int`; Swift exports `UInt64`, safely validating conversion to `Int` before indexing memory or constructing `UnsafeRawBufferPointer`. Oversized values that cannot fit in Swift `Int` fail safely with `.invalidLength`. The wire header lengths/counts remain unsigned 32-bit, IDs unsigned 64-bit, indices unsigned 32-bit, signed integer values 64-bit, and floating values IEEE-754 binary64. Dart's current non-negative ID model supports the signed-positive 64-bit subset. Numeric enum `.code` values above are permanent; Dart `enum.index` is not wire data. Both Dart and Swift decoders strictly reject non-canonical boolean bytes (anything other than 0 or 1), non-finite floating numbers, and negative geometry dimensions.

Wire strings use a 16-bit byte count (maximum 65,535 UTF-8 bytes), not a character count and not a trailing NUL. Callback event names instead are temporary NUL-terminated UTF-8 C strings. The decoder rejects malformed UTF-8. The host rejects unsupported control/property/event names; Phase 4 supports UILabel `text`, UIButton `title` and logical `onPressed`. `NULL` clears a host property; desired snapshots omit cleared properties.

## Callback ownership and reset

The C callback runs synchronously on the Dart isolate's platform thread. `FfiEventBridge` uses `NativeCallable.isolateLocal`; arbitrary background-thread entry is unsupported. The event-name pointer and optional payload are borrowed only until callback return. Dart copies the payload before returning. Neither native nor Dart may retain temporary pointer storage. Engine-level deferral of commit-generated events retains only Dart-owned descriptor/payload values, never the borrowed native pointers.

Native retains the dispatcher function pointer until `register_event_dispatcher(NULL)` or reset. `FfiEventBridge.close()` unregisters first, then closes the callable, and is idempotent. The Flutter Zero restart listener closes the bridge, resets the host and verifies a fresh native epoch before discarding the Dart tree/engine. Host reset removes native views, hierarchy state, event targets/recognizers, the mounted-content relationship and the dispatcher pointer. The externally owned platform root view remains available for the next bootstrap.

## Explicit content mounting and ordinary zero identity

`NativeNodeId(0)` is an ordinary logical ID. `CREATE_NODE(0, ...)` creates a real registry object; it never identifies the platform root implicitly. `set_root_view` supplies an externally owned container, held weakly. After the content node exists, `mount_content_root(node_id)` attaches it explicitly, returning a host error for an unknown or logically parented node. Replacing the mounted content removes the previous mounted view. A replacement platform root reattaches the explicitly selected content. Reset discards this selection.

Canonical reparenting requires `REMOVE_CHILD(oldParent, child)` before `INSERT_CHILD(newParent, child)`. Inserting an already attached logical child and deleting a node with a logical parent or children are rejected. A batch rejection leaves existing objects, frames, properties and hierarchy untouched. Decoding and complete semantic validation precede application.

## Malformed input details

The C entry rejects a null buffer with -1. A buffer shorter than 16 bytes or a header payload-length mismatch returns -2. Record truncation returns -5; an unknown opcode aborts the whole batch with -6 and is never skipped; trailing bytes return -15; invalid UTF-8 returns -16. Unknown value tags and noncanonical boolean bytes return -12 in Swift. Frame non-finite values or negative dimensions return -13. Swift rejects non-finite double property values; decoded RECT/SIZE tags are representable but are not accepted by any current host property. Dart's decoder throws `NativelyWireFormatException` for framing/record errors rather than returning a host code; its BOOL parser currently accepts any nonzero byte and its standalone DOUBLE parser permits non-finite values. These decoder differences do not change what the native host accepts. Bounds safety assumes the caller supplies an actually readable buffer of the stated length.

A non-empty `MutationBatch` crosses `natively_ios_apply_mutations` once. Empty batches do not cross the render boundary. Event callbacks, lifecycle operations, and test inspection are separate from mutation commits. `trigger_event` is low-level test injection returning 0 or -1, not proof of a UIKit action.

## Bootstrap capability handshake (ADR-0010)

Both hosts export `bool natively_<platform>_is_main_thread(void)` and
`int32_t natively_<platform>_is_host_ready(void)`. Bootstrap requires both probes;
missing capabilities or failed checks are rejected before host reset, callback
registration, layout or mutation. iOS no longer uses the example-only
`natively_spike_is_main_thread` symbol. These additive entry points do not change
ABI v3 mutation encoding. Legacy hosts without the capability handshake are not
compatible with the new composition root and must be rebuilt with its matching
source distribution. Phase report exports are optional acceptance instrumentation.

## Phase 14 navigation extension (ABI v4)

ADR-0023 authorizes this extension. ABI v4 retains the NATV framing and existing
records unchanged. All three decoders negotiate version 4; version 3 is rejected.
Version negotiation does not imply that a native presentation adapter is installed.
Until it is installed, a valid navigation command fails whole-batch validation with
`NAVIGATION_UNAVAILABLE (-21)` before any view or presentation side effect.
`INVALID_NAVIGATION (-20)` denotes malformed navigation data or invalid transaction
state; `NAVIGATION_FAILED (-22)` denotes an asynchronous native presentation failure.

Existing abstractions inspected: MutationBatch, binary encoder/decoder, native
shadow validators, NativeEventDescriptor, environment codec and the Phase 14
transaction identity. Navigation records extend these owners; they do not add a
transport, renderer or native logical router. Platform-neutral navigation records
belong to native_model; their byte representation belongs to ffi/native decoders.

### Command framing and identity

ABI 4 session bootstrap provides `uint64_t natively_ios_navigation_epoch(void)`
and `uint64_t natively_android_navigation_epoch(void)`. These platform-thread
queries return the current host's positive signed-63-bit session epoch, or zero
when unavailable. They do not allocate or reset anything. Each host creation and
reset takes the next process-local native epoch; exhaustion returns zero rather
than wrapping. Reset makes the epoch unavailable before cleanup and publishes a
fresh positive value only after cleanup completes. Android JNI reset failures
clear the Java exception and keep the epoch query unavailable until a reset
succeeds. Bootstrap and teardown query after reset and reject unavailable or
non-advancing identity before mounting or disposing Dart content.
Hot reload does not reset or query a replacement identity. The epoch is carried
to widget navigation through the existing application root, without an FFI
dependency in widgets. These symbols are required by the unreleased Phase 14
ABI 4 contract; a missing symbol fails binding resolution.

Opcode `0x0C` is NAVIGATION: `action:u8`, `bodyLength:u32`, then exactly bodyLength
bytes. Every body starts with four LE u64 fields in order: epoch, navigator node
ID, transaction ID, base committed revision. IDs are positive signed-63-bit values;
revision is nonnegative signed-63-bit. Dart transaction IDs are odd, native-origin
IDs are even, monotonic within their respective origin and Navigator/session.
Only prepare requires odd parity; other commands may acknowledge native operations.
Integers are never transported through floating-point numbers. Lists use u16 counts
(maximum 65535); decoders validate remaining bytes before allocation/iteration.

A presentation descriptor is `lifetime:u64, presentation:u64, rootNode:u64,
presenterPresentation:u64, kind:u8`. The first three are positive; presenter may
be zero for pages only. Kinds: page=0, modal=1, sheet=2. Overlays require a nonzero
presenter other than themselves. Logical keys and Dart result values never cross
this boundary. Root nodes come from the existing node registry.

| Action | Body after identity |
| --- | --- |
| 1 prepare | editCount:u16 followed by edits below; zero count is admitted under ADR-0034 |
| 2 contentReady | presentation:u64, metricsGeneration:u64 (both positive) |
| 3 begin | no additional bytes |
| 4 acknowledgeSettlement | outcome:u8 (commit=0, cancel=1, rollback=2), actualRevision:u64 |
| 5 queryStatus | no additional bytes |
| 6 retireNavigator | no additional bytes |

### ADR-0034 configuration-only navigation amendment — accepted 2026-10-08

[ADR-0034](adr/0034-configuration-only-navigation-transactions.md) admits
`editCount=0` for the existing action 1 `prepare` only when a Navigator
already owns a nonempty committed presentation projection. The framing, command
and event tags, identity and settlement acknowledgement remain unchanged. The
host must validate the exact current epoch, owner, transaction ID, base revision,
single active slot and unchanged full descriptor projection. A zero-edit prepare
must not activate an empty Navigator or synthesize a presentation edit.

After accepted preparation, action 3 `begin` emits the existing `began` and
`settled(commit, baseRevision+1, unchanged projection)` evidence in the same
host turn, without UIKit or FragmentManager presentation work or a nonexistent
animation callback. Action 4 acknowledgement then emits `released` with zero
retired presentation IDs and frees the transaction slot. Exact duplicates,
stale/conflicting identities, rollback/fault before begin, retirement, reset and
explicit `queryStatus` recovery follow the ordinary transaction rules. Status
alone does not publish a Dart route configuration. Retained route content may
still issue ordinary widget/property mutations in the canonical batch.

This expands accepted semantics within the current mutation ABI v5 carrying
the navigation ABI v4 extension; older v5 native decoders reject count zero.
The contract therefore requires
`uint32_t natively_<platform>_supports_zero_edit_navigation(void) == 1` at new
Dart bootstrap after version negotiation and before reset/mutation. Missing or
non-1 capability fails early. No new opcode or mutation ABI v6 is used.

`retireNavigator` is a scope-lifetime request, not a route transaction. Its
identity uses a fresh, monotonically increasing **odd** Dart-origin transaction
ID, the exact current `(epoch, navigatorNodeId)`, and the current committed
revision. It does not contain route edits, create a staged route projection, or
advance that revision. A host accepts one retirement identity for a Navigator
lifetime. An exact duplicate is idempotent; another identity or a different
revision is invalid. Once accepted, new route operations for that owner are
invalid. An already accepted route transaction reaches its normal terminal
`released` boundary before retirement drains the remaining scope. The host
retains the retirement identity and terminal evidence after deregistering the
container, until session reset, so duplicate requests and `queryStatus` can
recover a lost terminal event.

Edits are deterministic deltas, not full-stack replay:

- remove (tag 0): index:u32, lifetime:u64, presentation:u64;
- insert (tag 1): index:u32, descriptor;
- replacePresentation (tag 2): index:u32, oldPresentation:u64, descriptor.

Removals run first in strictly descending current indices; insertions and
presentation replacements follow in strictly ascending resulting indices. No
index repeats in either group. A replacement retains lifetime/root and changes
presentation; logical replacement removes then inserts a fresh lifetime. Each
incoming descriptor/presentation is unique. Native shadow validation applies the
deltas against the expected revision and checks exact old identities, legal
base-pages-plus-terminal-overlay topology, presenter and root ownership, node
existence, and the single active transaction slot. A retained root cannot be
reparented by ordinary child mutations across its presentation-owner boundary.

Acknowledgement revision equals base+1 for commit, base for cancel/rollback;
overflow is invalid. Acceptance is idempotent for an exact repeated transaction
command; conflicting reuse is invalid. Completed identities cannot start new work.
Full-batch validation precedes native preparation; accepted async failures report
rollback proof or fault, never masquerade as atomic transport rejection.

The first admitted page prepare lazily activates the platform adapter for the
Navigator node in the existing registry. Its empty ordinary container must already
be mounted under the application's explicit native presentation owner; the
application root/container commit therefore precedes navigation preparation.
Incoming detached route roots may be created earlier in the prepare batch.
Activation checks the current native session epoch and initial revision, projects
the first page against shadow registry state, and performs no native allocation or
callback registration until the entire batch validates. Repeated accepted prepare
uses the same adapter. The Navigator container and its ancestry cannot be deleted
or detached by ordinary mutations while registered, and ordinary child insertions
cannot target the platform-owned Navigator container. Reset removes registration.
This does not introduce another root, renderer, registration opcode or logical
native routing authority. Broader reconciliation and Navigator scope retirement
remain required Phase 14 work.

### Native event framing

Event type `navigation` uses the existing dispatcher, with node_id equal to the
Navigator node ID. Payload: version:u16 (=1), tag:u8, bodyLength:u32, body bytes.
The body starts with the same 32-byte identity. Unknown versions/tags, bad lengths,
trailing bytes, invalid enums/IDs/geometry and duplicate proof identities fail
closed. Copy borrowed bytes before returning from native ingress.

| Tag | Body after identity |
| --- | --- |
| 1 interactionStart | lifetime:u64, presentation:u64; transaction must be even |
| 2 metrics | presentation:u64, generation:u64, exactly one existing 176-byte NATE v2 packet |
| 3 began | empty |
| 4 settled | outcome:u8, actualRevision:u64, error:i32, count:u16, ordered presentation descriptors |
| 5 released | count:u16, retired presentation IDs:u64 (unique) |
| 6 fault | error:i32 (negative), no inferred projection |
| 7 status | phase:u8: preparing=0, begun=1, settled=2, released=3, unknown=4 |
| 8 navigatorReleased | count:u16, released presentation IDs:u64 (unique) |

For a retirement identity, `status` additionally admits phase `retiring=5`.
The existing `released=3` denotes terminal retirement only when followed by
cached `navigatorReleased` evidence for that exact identity. A status reply by
itself never proves release. A retirement fault uses the existing tag 6, a
negative error and the retirement identity. An explicit `queryStatus` for a
completed retirement replays the cached tag 8 or fault after the status reply;
there is no periodic polling.

`navigatorReleased` carries the exact identity from action 6 and the sorted
ascending set of presentation IDs still owned when that request was accepted,
excluding any presentations subsequently proven released by an already-accepted
route transaction before retirement began draining. A zero count is valid for
an empty scope. The event is emitted only after all owned page, modal and sheet
presentations and the Navigator container have reached native terminal release,
the adapter is deregistered, no accepted native transaction/back interaction
remains, and no native reference to an owned content root remains. Dart compares
the set with its retirement lease before removing the retained content branch,
settling committed route results or disposing routes. This does not replace the
transaction-scoped tag 5 `released` proof. Duplicate tag 8 delivery is ignored
after exact first validation. A wrong epoch, owner, request identity, revision,
or release set is never accepted as proof.

Metrics reuse `NativeEnvironmentCodec` and its existing NATE v2 packet exactly,
including direction/orientation, gesture insets and text scale. Route width and
height must additionally be strictly positive. Generations increase per
presentation. The existing `NativeEnvironmentSnapshot` value moves to native_model
and remains re-exported by ffi; this permits platform-neutral event records without
a widgets-to-ffi dependency or duplicate environment representation.

A container keeps its original preparation identity on later metrics events,
including after that transaction has settled/released and during another native
interaction. Dart correlates those events to the still-owned presentation and
its preparation origin, not to the current active transaction. Only a strictly
newer generation updates its route-local environment (including direction).
Before begin this invalidates preparation readiness. After begin it schedules
ordinary relayout without another contentReady/begin command. A presentation's
metrics ownership ends at its proven native release; the preparation transaction
finishing does not by itself retire retained presentations.

Settled error is zero for commit/cancel and negative for verified rollback. The
ordered descriptors prove the actual projection (including owners and roots),
not just its revision. Commit must match staged projection; cancel/rollback must
match the captured committed projection. Released IDs must match the exact retired
set after Dart acknowledgement. Fault carries no guessed successful projection.
A status query reports the phase and replays cached settlement/release evidence
when available; it is explicit recovery, not polling or permission to resend begin.
Progress stays native and has no command/event in this protocol.


## Root environment NATE v3 (Phase 15A, approved 2026-10-09)

Root `get_environment` output and `__natively_environment__` events require the
192-byte NATE v3 layout in [ADR-0016](adr/0016-environment-viewport-insets-and-directionality.md#phase-15a-amendment--accepted-2026-10-09).
C function signatures, main-thread execution and callback-frame byte lifetimes
remain unchanged. Root queries reserve 192 bytes and reject a legacy v2 header;
all bytes are decoded before returning from borrowed ingress. Geometry offsets
and fail-closed checks remain unchanged. New offsets are 176 brightness u32,
180 preferences u32, 184 availability u32 and 188 reserved zero u32; only the
approved enum/bit values and canonical unavailable encodings are valid.

This root amendment does not change mutation v5. Route metrics still contain
exactly 176-byte NATE v2; route encoders/decoders and golden bytes stay unchanged.

### Independent iOS control size (measurement v8)

ADR-0038 adds `buttonIOSControlSize` for configured IconButtons. In the
configured-button record, the first reserved byte following brightness is
0 (native default), 1 (mini), 2 (small), 3 (medium), or 4 (large). The other
two reserved bytes remain zero. Nonzero values require platform 1, family 2,
mappingVersion 6, and measurement v8. Older records retain zero reserved bytes.
Record length is unchanged. The field participates in measurement cache identity.

The canonical mutation property is emitted only for explicit iOS selections;
removal restores UIKit's default. Android retains v5 and identical Material
measurement/configuration inputs. AppBar items reject this control-owned option.
Symbol point size and weight retain their independent fields and meaning.

### Native iOS button styling (measurement v9)

ADR-0038 extends configured IconButton metrics to mappingVersion 7. The three
bytes after brightness are now control size, appearance, corner style. Appearance
0 preserves the constructor profile; 1–12 are plain, gray, tinted, filled,
borderless, bordered, borderedTinted, borderedProminent, glass, prominentGlass,
clearGlass, prominentClearGlass. Corner 0 preserves the factory default; 1–6 are
fixed, dynamic, small, medium, large, capsule. Nonzero appearance/corner requires
iOS family 2 and v9. v8 still requires the last two bytes zero. Record lengths and
older-version interpretation remain unchanged. All three fields enter metric
request equality/hash identity. Android remains v5/mapping 3.

Canonical additions are `buttonIOSNativeStyle` (bool), `buttonIOSAppearance` and
`buttonIOSCornerStyle` (integers), and `buttonIOS{Foreground,Background}` followed
by `Disabled`, `Highlighted`, `Selected` or `Focused` (colors). They require
family 2 and mapping 7. Existing padding, icon weight, background/foreground,
border and radius properties retain their types. State colors resolve in UIKit's
configuration update handler; no Dart press feedback mechanism is introduced.
Appearance/corner are shared fitting/rendering inputs. Colors, stroke and radius
are render-only inputs, independently checked not to alter fitting. Explicit
glass appearances fail below iOS 26; omitted appearance retains the existing
version-adaptive constructor behavior. AppBar's property subset is unchanged.

### Android AppBar envelope (ADR-0042 stage 2, 24 October 2026)

The existing mutation vocabulary adds, on Android only:
- View type `AppBarEnvelope`: a container admitting exactly one `AppBar` child and
  one body child; a third child or a second child of the same kind is
  `INVALID_PARENT`. The AppBar child has native-owned geometry and receives no
  `SET_FRAME`. A body `SET_FRAME` applies its width and height; MDC owns its
  position.
- `appBarTopInset` on `AppBarEnvelope`: a finite, non-negative double in
  logical pixels, or null for 0. The envelope fills the area behind the status
  bar; the host dispatches the inset to MDC as a status-bar window inset, so
  the bar's surface covers it, its content stays below it, and it never
  scrolls away. The window's own insets do not reach the envelope.
  Any other value is `INVALID_PROPERTY_TYPE`.
- `contentScrollView` on `UIScrollView`/`ScrollView`: bool; true enables Android
  nested scrolling; false or null disables it.

None changes the batch format, the measurement ABI or any version number. Dart
emits them only on Android, from a Scaffold with a medium/large AppBar.

### iOS AppBar group properties (ADR-0038, 23 October 2026)

The existing SET_PROPERTY scalar vocabulary adds:
- AppBar `appBarIOSActionGroups`: canonical comma-separated positive decimal
  lengths in Dart reading order. Empty string is valid only with zero actions.
  Sum must equal the final trailing AppBar child count, excluding `appBarLeadingId`; null restores automatic grouping.
- AppBarIconButton `buttonIOSBarSharesBackground`: bool; null restores true.
- AppBarIconButton `buttonIOSBarProminent`: bool; true selects `.prominent`;
  false/null restores `.plain` on the retained item. Tint selects the prominent
  fill and UIKit chooses glyph contrast.

These non-null properties require iOS 26+. Phase A rejects malformed lengths,
wrong types, unsupported OS versions and false sharing or true prominence inside multi-item groups
before touching UIKit. Separators are host configuration, not nodes. Items retain
IDs and callbacks and receive no frames. UIKit rightBarButtonItems order is the
reverse of Dart reading order, including inserted zero-width separators. No
mutation framing or measurement ABI changes. Older native builds reject unknown
properties; rebuild the host when adopting these extensions. Android receives
none of these properties and its native host is unchanged.

### Numeric OS context (measurement v10, ADR-0038)

The iOS content ABI ceiling and its derived mapping ceiling (`version - 2`)
share one host definition. Configured mutation properties admit mappings 1
through that ceiling; icon configurations require at least mapping 3. Feature
minimums remain cumulative (control size: 6; expanded native style: 7). Wire
records must match their envelope mapping and cannot exceed the advertised ABI.
System-mode hosted AppBar items use their separate resource-property contract, without a
`buttonMappingVersion` property. Configured hosting below uses the full button mapping.

The iOS content-measurement export advertises 10, mappingVersion 8. NATM/NATR
v10 retains v9 request, button-fit and standalone-symbol layouts. Only the
successful kind-0 context response grows: immediately after resourceIdentity's
string16 bytes, append `osMajorVersion:u32`, `osMinorVersion:u32`,
`osPatchVersion:u32`, little-endian. Major must be positive; minor and patch
may be zero. All three fields are mandatory in v10. The envelope and record
lengths include these 12 bytes; maximum context-response capacity is 131138
bytes (68 plus two maximum-length string16 payloads).

UIKit reads `ProcessInfo.operatingSystemVersion` directly. The resource identity
is opaque and is never parsed for platform availability. v3–v9 responses keep
their original layout and decode with absent numeric fields. Explicit iOS 26
grouping/sharing and glass requests fail actionably before transport when those
fields are absent; they do not infer availability from resource text. Android
continues to advertise v5 and its output is unchanged. Base measurement ABI v3,
text records and mutation ABI are unchanged.

### AppBar leading slot (ADR-0041, 23 October 2026)

Existing scalar SET_PROPERTY vocabulary:
- `appBarLeadingId`: positive integer identifying a direct AppBarIconButton child
  in the final validated tree; null clears the slot. Both hosts validate before
  mutation. The item is excluded from trailing menu order and actionGroups.
- `appBarAutomaticallyImplyLeading`: iOS boolean; null defaults true. UIKit
  receives `hidesBackButton = !value`, with custom left items replacing back.
- `appBarImpliedUp`: Android boolean; null defaults false. Dart resolves page-only
  eligibility; the native Toolbar uses its themed navigation indicator.

Android AppBar admits the existing `onPressed` event for implied up; explicit
leading uses the item's event. Clearing/replacing slots retains compatible native
items and trailing identities. Leading is intrinsically a singleton for iOS
bar-item styling. No opcode, record framing, measurement version, or navigation
command changes. Older hosts reject the new metadata; rebuild native hosts.

### AppBar title size (ADR-0042 stage 1)

The existing typed property transport admits `appBarTitleSize` on AppBar:
integer 0 = standard, 1 = medium, 2 = large; null restores standard. Values
outside 0...2 or non-integer values reject the batch before mutation. This
extends the AppBar property contract, not the wire record or measurement ABI.

On iOS 1/2 select UINavigationItem.largeTitleDisplayMode.always and 0 selects
never. On Android 1/2 select native MDC medium/large presentation in the fixed
Dart slot; 0 retains standard. `AndroidAppBarStyle.collapsingSize` validates
against titleSize in Dart and does not add a second property or enable collapse.
The iOS tuning and valid foreign-platform styles likewise emit no extra tags.


## Optional iOS lazy-range preparation v1 (ADR-0043)

This capability is separate from mutation and measurement versions, which are
unchanged. Bootstrap negotiates exact version 1; absent exports or another version
leave asynchronous preparation active and produce a diagnostic.

```c
uint32_t natively_ios_lazy_range_preparation_abi_version(void);
typedef int32_t (*NativelyLazyRangePreparer)(
    int64_t viewport_node_id, double logical_offset,
    double viewport_width, double viewport_height,
    double required_start, double required_end);
void natively_ios_set_lazy_range_preparer(NativelyLazyRangePreparer callback);
```

All values are scalars borrowed for the synchronous call; geometry must be finite,
dimensions positive and consistent with established Dart layout. The required
interval follows UIKit's physical viewport, including content behind translucent
chrome, mapped into the viewport's existing logical axis (including reverse).
There is no retained pointer, buffer, request queue or readiness lease.

Results: 0 Complete (requested visible rows committed and acknowledged); 1 busy
or recursive; 2 unresolved build/native-commit failure; 3 closed/absent viewport
or teardown; 4 invalid/changed constraints; 5 unrelated work or scope escape;
6 admitted work failed. Values 1–5 mean Not admitted. Unknown values never mean
readiness. Failed/Not admitted preserve ADR-0018's status-top asynchronous path
and transient-unprepared-row exception without offset writes.

Only the platform/isolate thread may invoke it. Production calls originate from
NativelyScrollView layout during the existing status-bar scroll-to-top lifetime,
outside native mutation application. Touch drags/flings do not use it. The engine
must be idle, live and free of unresolved failure, and all work must remain within
the established viewport subtree. Structural layout and canonical mutations are
shared with the ordinary pipeline; synchronous native acknowledgement is required.
An asynchronous development consumer cannot report Complete.

Null unregisters the callback. Shutdown unregisters before freeing the isolate-local
callable and before host reset. Native viewport closures use weak references and
are removed on teardown. ScrollController/application event delivery is deferred;
commit-generated events wait for the ordinary drain. No borrowed native pointers
survive the call.

### Shared iOS button configuration measurement v11

Content ABI v11 (mappingVersion 9) retains the v10 request/result record shape
and numeric OS version fields. It admits the existing iOS appearance, control-size
and corner/style fields for configured family 1 as well as family 2. Shared
text-button iOS styling and the hosted family-1 toolbar default require mapping 9;
older hosts fail explicitly before transport. This is a versioned interpretation
extension, not a new mutation layout or opcode.

### AppBar configured-button hosting capability v1 (ADR-0038)

Optional `natively_<platform>_app_bar_button_abi_version()` returns 1 for expanded
leading/actions hosting; absent or unknown versions reject expanded configurations
in Dart before transport. iOS reports 1 on iOS 16+, 0 earlier; Android reports 1.
The FFI adapter adds this independently queried value to the immutable measurement
context/cache identity. No NATM/NATR bytes, mutation record layouts or opcodes change.
Development consumers must provide the same capability in their measurement service;
omission defaults to 0 rather than silently interpreting configured hosted items.

Historical type AppBarIconButton remains a frameless item under AppBar, including
leading selected by appBarLeadingId. The shared scalar property vocabulary adds:

| Property | Value / meaning |
|---|---|
| buttonHostedControl | integer 1 selects configured native control; null clears to system item |
| buttonHostedGeneric | bool true selects existing generic Button family; null/false uses configured family |
| buttonHostedMinWidth / MinHeight | finite nonnegative logical double, resolved client minimum |
| buttonHostedMaxWidth / MaxHeight | finite nonnegative logical double, optional upper bound |
| buttonHostedFixedWidth / FixedHeight | finite nonnegative logical double, optional fixed extent subject to bounds |

The size properties have the common `buttonHosted` prefix (for example
`buttonHostedMinWidth`). Expanded mode also carries the existing configured button
mapping/content/style/event properties, preserving their feature minimums. No child
text/image nodes or SET_FRAME records target the item. Phase A validates complete
final configuration and constraints before native mutation. IOSBarItemStyle
shared/standalone requests remain system-item-only. Prominence also admits
configured text and image-and-text controls: the UIBarButtonItem owns prominence
and fill, while its configured custom view supplies content and interaction.
Null clearing returns native defaults.

UIKit uses existing UIButton construction/fitting and UIBarButtonItem customView;
Android uses existing Button/MaterialButton fitting and finite Toolbar LayoutParams.
UIKit item groups expose current UIAction/UIMenu menuRepresentation through the same
onPressed event IDs. Its visibility/overflow is native-owned. No aggregate width
admission is introduced. Android actions use native IF_ROOM overflow, with no new
wire fields or custom menu system. Menu representation preserves
primary semantics only, not the complete configured control's visuals/interactions.


### Native-default Android button typography — v13

Accepted in ADR-0037 by the owner on 2026-10-27. The optional export
`natively_android_native_button_typography_abi_version()` returns **1**. Exact 1
admits this contract. Absence, zero or an unknown capability fails explicitly
when native-default button typography is required. Concrete legacy requests
retain their v5/v12 validation. Content-button ABI **5**, mapping **3**, and
independent AppBar capability **1/2** are unchanged; v13 must not upgrade either.
There is no iOS change.

NATM/NATR v13 uses the existing 16-byte little-endian header (magic, version,
record count, payload byte length). Count is 1..4096; complete batch <=16 MiB;
each complete record <=1 MiB. Only kinds **1** and **3** are admitted. Exact
count/order, record and payload consumption are required.

- Kind 1 retains the complete v5 **176+S+R+T** record and mapping 3. Root f64
  font size **0**, u16 weight **0**, u8 font style **255** and empty family mean
  current native defaults. Explicit size is finite, positive and <=4096; weight
  is 100..900 in hundreds; style is 0 normal / 1 italic. Reject every other
  value and unrepresentable scaled pixel sizes. Existing reserved zeros,
  constraints, profile, padding, images and extension validation are unchanged.
- Rich runs retain **21+F** framing. Size/weight 0, style 255 and empty family
  inherit the respective field from the resolved root. Explicit run sizes are
  already scaled. Strict UTF-8, UTF-16 boundaries, ordered complete coverage,
  title mode, run count/byte limits and record bounds remain mandatory.
- Kind 3 retains v12's AppBar field order, framing and constraints. Nested
  leading/actions are complete length-prefixed **v13-semantic kind-1** records,
  bounded by their enclosing record. Mapping 3, density, resource/locale and
  context equality are required. AppBar capability 1 admits presentations 1/2;
  capability 2 also 0/3. Typography capability alone never enables AppBar fitting.
  Outer title typography semantics are unchanged. Legacy v12 nested records
  continue requiring concrete v5 typography.
- Successful NATR records remain **52 bytes**: u32 length=52, u16 matching kind,
  u16 flags=0, i32 status=0, f64 width/height, u64 hasBaseline=0, f64 baseline=0,
  u64 metric context serial. Dimensions must be finite/nonnegative and satisfy
  the button constraints or allocated AppBar width; serial must be current.
  Error records remain 12 bytes with -101..-106 statuses. Negative batch return
  values remain admitted. No partial result may enter the cache.

Mounted Android configured buttons use `buttonTypographyVersion: 1`, gated by
capability 1, with the same 0/0/255 root semantics. Family null clears to native.
ATTRIBUTED_TEXT's value framing is unchanged; optional run sentinels are admitted
only in the fully merged marked configured-button configuration. Validation is
independent of property ordering and occurs before mutation. Ordinary Text,
unmarked buttons and iOS retain concrete validation. Dev transport carries the
same values and marker; it must not resolve native fonts or change semantics.

The existing themed factory resolves omitted fields independently, applies text
scale once and supplies fresh effective typography to retained controls.
Clearing uses the current theme, not a saved previous default. Cache keys retain
optional root/run values and brightness; color remains render-only. No opcode,
public API, layout owner, scheduler or shape replacement is introduced.


### Native-default Android button icon metrics — v14

Owner approved ADR-0037's scoped extension on 2026-10-27. Independent optional
export `natively_android_native_button_icon_metrics_abi_version()` returns exact
**1**. Absence, zero and unknown versions fail explicitly when these semantics
are requested. v14 also requires typography capability 1. It never upgrades
content-button ABI 5 / mapping 3 or AppBar capability 1/2. iOS is unchanged.

NATM/NATR retains the 16-byte little-endian header with version **14**, count
1..4096 and exact payload length. Complete batch <=16 MiB; complete record <=1
MiB; exact ordered consumption and kinds **1/3** only, as for v13.

- Kind 1 retains every v13 field in the same order, including optional root/run
  typography. At the existing f64 iconSize and iconGap positions, exact **-1**
  means the current selected native component default, only for Android icon
  kinds 1/2. Concrete metrics are finite 0..4096 logical units. Other negatives,
  NaN and infinities fail. Append one f64 **iconSizeScale** after the existing
  selector and rich-run bytes. Complete record length is **184+S+R+T**, versus
  176+S+R+T in v13. The trailer is included in the record length; no implicit
  extension bytes are allowed. Scale is finite and positive; concrete size is
  already scaled and requires canonical scale **1**. Resolve native size first,
  multiply once, then reject effective sizes beyond 4096 or representable pixel
  bounds. Gap is not text-scaled. No-icon records require size=0, gap=0, scale=1
  and the existing canonical empty resource/placement fields.
- Kind 3 retains its complete v12/v13 outer field order. Its length-prefixed
  nested controls are complete **v14 kind-1** records, including the trailer,
  bounded by the enclosing record. Independently require the applicable AppBar
  capability and matching mapping/density/resource/locale/context. v14 does not
  assign hosted widths or change the existing hosted constraint resolver.
- NATR success remains 52 bytes and error remains 12 bytes, with v13's matching
  kind/order, reserved zeros, constrained finite geometry, absent baseline and
  current serial validation. Existing -101..-106 statuses and negative batch
  returns remain. Per-record failure is allowed on the wire, but the decoder and
  measurement service reject the entire result before caching; no partial cache
  publication is permitted. Legacy v5/v12/v13 reject new sentinels/trailers.

Mounted Android controls use `buttonIconMetricsVersion: 1`, alongside the existing
`buttonTypographyVersion: 1`. `buttonIconSize`/`buttonIconGap` carry the same -1
sentinel; `buttonIconSizeScale` carries the multiplier (1 unless absent native
size needs scaling). Validate the complete merged configuration before mutation,
independently of property order. Unmarked legacy controls retain concrete metrics;
removing the marker requires a valid concrete configuration. iOS rejects the new
marker. Dev transport carries the identical properties/semantics, with no local
resolution or new opcode/value tag.

The selected themed native factory resolves size/gap before drawable construction.
Retained updates copy freshly resolved metrics onto the same control; clearing,
variant/theme/text-scale changes never reuse a stale saved default. Request/cache
identity includes optional intent, capability, multiplier and relevant resource
context. Explicit Icon.size still precedes ButtonStyle.iconSize; Icon's own
applyTextScaling context controls its multiplier. Standalone Icon semantics stay
unchanged. No public spacing API, renderer, scheduler or view replacement is added.


### AppBar subtitle/alignment extension (NATM/NATR v15)

ADR-0042 owner approval (2026-10-27) extends independent Android AppBar intrinsic
capability to 3. Existing v12/v13/v14 exchanges remain unchanged. v15 admits only
kind 3 top-level records. The v12 kind-3 prefix is followed by the existing leading
and action list, then this exact extension (little endian):

| Field | Encoding |
| --- | --- |
| extensionByteLength | u32, excludes itself; exactly 20 + string byte lengths |
| compactAlignment, expandedAlignment | u8 each: 0 native, 1 start, 2 center |
| subtitlePresent, subtitleDirection | u8 each: 0/1; 0 inherit, 1 LTR, 2 RTL |
| textByteLength, familyByteLength | u16 each |
| subtitleText, subtitleFontFamily | strict UTF-8, declared byte lengths |
| subtitleFontSize | f64: 0 native or finite positive <=4096 |
| subtitleFontWeight | u16: 0 native or 100..900 in hundreds |
| subtitleFontStyle, reserved | u8: 255 native/0 normal/1 italic; zero |

Absent subtitle canonicalizes strings empty, direction 0, size/weight 0 and style
255. Present empty text is distinct. Colors, callbacks, node IDs and system insets
are excluded. Cache identity includes subtitle direction as well as presence,
text, optional typography, both alignments and every existing metric key.

Every v15 nested button is the **v14 kind-1 record**, including its u32 length,
kind/flags and v14 trailers, without a NATM header. The outer version alone selects
the nested format. No length inference or per-button version header is allowed.
Both independent button typography and icon-metrics capabilities must equal 1
when at least one button is nested. No-button requests need neither. Never upgrade
button mapping/capabilities. Existing concrete nested values remain concrete;
optional intent uses v14 sentinels. Effective min/max constraints retain the hosted
resolver's fixed/minimum/maximum precedence; there are no new fixed-size fields.
The legacy nested selections remain v12→v5, v13→v13, v14→v14.

All nested and extension lengths must consume their enclosing record exactly;
reject trailing bytes, invalid enums/reserved bytes, malformed UTF-8, nonfinite
metrics and noncanonical absent content. Existing limits apply: 16 MiB exchange,
1 MiB record, 1..4096 records, u16 strings, finite positive allocated width and
30-bit Android scaled dimensions. Subtitle metrics use the existing font bounds.
Responses retain 52-byte success/12-byte error shapes with exact version 15,
count/order/context serial/width, positive finite height and zero baseline fields.
Failed batches publish/cache no partial result.

The optional `natively_{platform}_app_bar_content_abi_version` export independently
advertises mounted projection version 1 (missing=0). Measurement context retains
this value. It does not imply OS subtitle support or upgrade button capabilities.
`appBarSubtitle.*` carries the existing plain-label fields, retaining absence for
partial typography. `appBarTitleAlignment` and `appBarExpandedTitleAlignment` are
optional int 1=start/2=center, Android-only; removal restores native defaults.
Removing subtitle clears native text/attributed content. Unknown properties/types
are rejected atomically by both mutation transports. iOS 26+ applies managed
subtitle APIs; older supported iOS intentionally displays neither subtitle nor
styling, changes no geometry and installs no prompt/titleView. Numeric OS fields
and projection capability together expose availability independently of protocol
compatibility. This version introduces no scheduling or layout ownership change.


Mounted projection version 1 has the following exact optional AppBar properties:

| Property | Non-null value | Removal/null |
| --- | --- | --- |
| appBarSubtitle.text | string (present empty is distinct) | remove subtitle content |
| appBarSubtitle.fontFamily | string | native family |
| appBarSubtitle.fontSize | finite double >0 and <=4096 | native size |
| appBarSubtitle.fontWeight | int 100..900 in hundreds | native weight |
| appBarSubtitle.fontStyle | int 0 normal / 1 italic | native style |
| appBarSubtitle.textColor | color | native foreground |
| appBarSubtitle.textDirection | int 0 RTL / 1 LTR | ambient native direction |
| appBarTitleAlignment | int 1 start / 2 center | native compact placement |
| appBarExpandedTitleAlignment | int 1 start / 2 center | native expanded placement |

Mounted direction follows the existing plain-label convention, distinct from
v15 intrinsic direction (0 inherit/1 LTR/2 RTL). Unknown subtitle fields and invalid
types/ranges reject the batch before publication; the general geometry boundary
may reject nonfinite numbers first. Both transports carry identical names, tags,
null-removal semantics and validation. Alignment properties are emitted only for
Android. iOS accepts protocol-valid subtitle intent below 26 but invokes no
unavailable API and displays no subtitle; no content fallback is installed.
