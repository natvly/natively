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

The current mutation protocol is ABI `9` in Dart, Android, and iOS. ABI
`9` adds the Android preparation-failure control. ABI `7` added the
independently gated search activation record and ABI `8` added the
owner-approved publication exit-root manifest described below. ABI `6`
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
amendment, 2026-10-18); this changes no opcode, field or binary layout. The accepted 2026-10-28 ADR-0026 amendment additionally admits fresh ordinary entry subtrees under retained scroll descendants of an existing no-slot-removal boundary, subject to its unchanged retained-order/parent and complete pre-effect validation rules. That fresh-entry amendment did not admit retained exits or overlapping publications. Its ABI 7 framing was unchanged: the incompatible pre-extension Android/iOS validators were verified to reject the newly admitted batch before effects. See [the bounded proof and compatibility limits](tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/nested-publication-followup.md). The iOS external decoder accepts the five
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

On a capability-5 UIKit host, the target may also be an acknowledged
`UIView` row anchor that is directly owned by a live `NativePlainList`.
For that target only, the descendant rectangle uses the anchor's local
coordinates. The host validates the anchor and resolves its current
committed index and native collection geometry before movement. Removing
or detaching the anchor invalidates the target. The record, insets and
animation fields are unchanged for both target forms.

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
| `0x09` | `COLOR_VALUE` | Color capability 1 or later: `recordLength: uint32`, followed by canonical UTF-8 JSON color data from ADR-0078. |
| `0x0A` | `ATTRIBUTED_TEXT_VALUE` | Color capability 1 only: the existing attributed run layout, except each present color uses the length-prefixed canonical color record instead of uint32 ARGB. |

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

The optional iOS export `natively_ios_apply_detached_ordinary_removal_v1`
accepts the same borrowed mutation bytes and length as
`natively_ios_apply_mutations`, followed by the old subtree node ID
(`uint64_t`). It uses the same mutation ABI and status codes. The host
validates the exact detached retained page and removal before applying
the unchanged ordinary batch on the UI thread. Lack of proof returns
`publicationPlatformUnavailable` before effects. Dart never falls back
to an unguarded apply for a guarded batch. See ADR-0026.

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

### Optional synchronous rejection diagnostics v1

The optional platform export
`natively_<platform>_measure_text_with_diagnostics_v1` uses the exact
legacy measurement signature followed by `uint8_t* diagnostic_bytes`,
`uint64_t diagnostic_capacity` and `uint64_t* out_diagnostic_length`.
It returns the legacy Int32 status and writes the same NATR data as the
legacy export. Dart selects it when present and otherwise uses the legacy
entry point.

Diagnostics use at most 256 caller-owned bytes. The host initializes the
diagnostic length to zero, and can write a 16-byte little-endian header
followed by at most 240 UTF-8 bytes. Header fields in order are `i32 status`,
`u32 record_index`, `u16 kind`, `u16 reserved` and `u32 text_length`.
An unknown exchange-level record is `0xffffffff` and unknown kind is
`0xffff`; reserved is zero. The text is a bounded platform-authored reason
without application payloads or raw native exception strings.

Dart checks the output length, UTF-8, status, record index and known kind
against the actual failure before using it. Invalid or absent diagnostics
leave the original outcome and contextual status intact. The memory is
borrowed only during the existing platform-thread measurement call. This
boundary does not invoke a native callback, retain pointers or use
last-error state. See ADR-0012's 18 November amendment.

Native control sizing (ADR-0038 C2 / ADR-0022, 7 November 2026) reuses existing
SET_PROPERTY values; it does not change any measurement record, opcode, ABI
version or event. Optional finite nonnegative doubles `buttonVisualInsetX/Y`
describe centered visible button insets inside a standalone native interaction
frame. Presence, including zero, requests total Android managed background
insets; omission restores resource defaults. UIKit adds positive insets to its
native configuration and leaves zero/default configurations untouched.
Optional finite nonnegative `editorVisualHeight` centers native decoration paint
within an existing editor or shared decoration UIView. Omission restores full
decoration bounds. Native text/selection/focus and button event owners are
unchanged; ordinary AppBar controls do not publish standalone paint insets.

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

- the R-byte resource-name field carries the selected SF Symbol name: the
  existing curated `arrowBackward` fixed variant, or any other public name
  unchanged with UIKit-owned adaptation (ADR-0038 amendment, 2026-11-04);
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

1. UIKit buttons backed by `NativelyConfiguredButton`, including ordinary `UIButton` nodes, use target/action for `.primaryActionTriggered`, mapped to logical `onPressed`. The plain UIKit `UIButton` fallback uses `.touchUpInside`. The earlier `onTap` event remains available for low-level transport tests.
2. The host invokes `NativelyEventDispatcher(node_id, event_type, payload, payload_len)` synchronously; the current button event carries null payload and zero length.
3. Dart `FfiEventBridge` maps the C callback to `NativeEventDescriptor(nodeId, eventType)` and copies any payload before the borrowed native pointer becomes invalid.
4. For an ordinary host-origin event while the engine is idle, `NativelyEngine.dispatchEvent(descriptor)` invokes the registered Dart callback synchronously. The callback may mutate `State` and schedule dirty framework work, but it may not start a nested framework commit. After non-scroll user events, the runtime also ensures at least one deferred Dart event-loop turn when no framework flush is already pending. This is required because an async callback can reach its first `await` while entered synchronously through `NativeCallable.isolateLocal`; the deferred turn lets the queued microtask continuation resume after native ingress unwinds.
5. If native mutation application itself synchronously produces an event while the engine is in `COMMITTING_NATIVE` (for example a programmatic scroll offset or `scrollAnimationEnd`), the copied event is queued by the engine instead of re-entering Dart framework callbacks on the native commit stack.
6. After `apply_mutations` returns successfully, the committed snapshot advances and pending mutation callbacks are acknowledged. The engine then returns to `IDLE` and drains the queued commit-generated events in order. If the native commit fails, commit-generated queued events are discarded with that failed transaction.
7. Any resulting application state changes schedule later framework work; the native event/commit stack is never recursively used for another framework commit.
8. A subsequent framework flush generates and applies the next incremental `MutationBatch` when required.
9. `NativeCallable.isolateLocal` discards an exception that escapes the Dart callback. Framework work that fails during a native-requested frame is reported by the owning runtime boundary. If dispatch itself throws, `FfiEventBridge` reports the original exception and stack with the event and node context before returning across FFI. The optional `setFrameworkErrorObserver` callback receives the original exception and stack. Managed failures bypass Dart's uncaught-error handler. See [Framework error reporting](RUNTIME_LIFECYCLE.md#framework-error-reporting) for migration.
10. `__natively_diagnostic__` carries a UTF-8 developer message without application text. Both hosts emit it for navigation preparation and reconciliation faults, naming the navigator, transaction, revision, stage and readiness generations; Dart prints it. Dart's `NavigationFailure` then states whether the operation was cancelled by the platform or rolled back, with the native error code and the restored revision.

### Paired navigation shell

The `NavigationShell` view uses a single `navigationShell` string property
with JSON shape `[selectedIndex, [[rootId, label, symbol, glyph], ...]]`.
It names two to five distinct, detached `UIView` pane roots in canonical
branch order. The same live shell retains those roots across updates. On
iOS the glyph field is null and the symbol names an SF Symbol. On Android
the symbol field is null and the glyph uses the existing bundled font glyph
descriptor. Native validates pane ownership before applying the batch.

The host emits `tabIntent` with a one-byte zero-based index for a native
tap or reselect. A committed index update does not emit an intent.
`tabViewport` ordinarily carries a one-byte index followed by the 192-byte
root environment payload. The negotiated iOS 18 underlap adds the extension
described in [Native navigation bar option metadata](#native-navigation-bar-option-metadata).
This event proves that the selected native pane is attached
and offers its locally measured viewport. This event uses the existing
callback, environment decoder and Dart event deferral.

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

### Native Glass composition

`natively_ios_glass_version()` is an optional `uint32_t` export. It returns
2 when the running UIKit provides the native effects and 0 otherwise. The
measurement-context bootstrap attaches this capability independently of the
existing NATM/NATR response bytes. Dart emits `GlassGroup` only for the
accepted iOS capability on iOS or iPadOS 26+. The optional
`natively_<platform>_glass_fallback_version()` export returns 1 for the
pre-26 UIKit material or Android tonal backing. It admits the same
`GlassContainer` node and `glassAppearance` property without admitting
`GlassGroup`. The existing iOS Liquid Glass export keeps its meaning.

`GlassGroup` accepts the optional `glassSpacing` property as a finite
nonnegative DOUBLE in logical pixels. NULL clears it to the native default.
`GlassContainer` also accepts the optional STRING `glassAppearance`.
Its exact JSON array is `[style, interactive, tint, shape]`. Style is
`0` for regular and `1` for clear. Interactive is a JSON boolean. Tint is
unsigned 32-bit ARGB or null. Shape is null, `[1, maximumRadiusOrNull]`
for a capsule, or `[2, topLeft, topRight, bottomRight, bottomLeft]` for
fixed corners. Each radius is finite and nonnegative. Null property value
restores stock material, corners, tint and visual feedback in place.

Both accept the existing branch
visibility property and contain ordinary children. Phase A rejects invalid types,
properties, spacing and surface events. Phase B inserts and moves the native
children within the Liquid Glass view's public `contentView`, the pre-26 UIKit
foreground container, or the ordinary Android native view group. Each follows
the ordinary frame and lifetime mutations. No new opcode, property tag, wire
version, pointer ownership or thread contract is introduced. Older hosts
receive only the ordinary child mutations.

`natively_ios_glass_morph_version()` is an independent optional export.
Version 1 admits BOOL `true` or NULL for `glassMorph` on `GlassGroup` and
`glassForegroundBlur` on `GlassContainer`. NULL restores immediate placement
or a sharp foreground, respectively. Before applying an accepted membership
change, the iOS host captures the visible presentation for its existing group.
The ordinary commit still establishes the authoritative hierarchy and final
frames. Native Core Animation and foreground filtering operate on transient
presentation state. No completion event, extra frame transaction, new record
or pointer is sent through this ABI.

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
| 7 failPreparation | presentation:u64, metricsGeneration:u64 (both positive), Android only, odd Dart-origin transaction ID |

Action 7 is admitted for an unbegun Android transaction that prepares
exactly one page over its one committed page. It must match the active
transaction, the prepared presentation and its current generation. The
host restores and proves the prior projection before reporting the
existing rolled-back settlement, followed by the existing acknowledgement
and release. The engine can commit this control ahead of failed layout
against the last committed snapshot. A live identical request is
idempotent. The iOS decoder rejects this Android-only action. Mutation
headers negotiate ABI 9 on both hosts.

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
overflow is invalid. A batch carries at most one prepare, begin or retire per Navigator;
acknowledgements release one settled transaction each and may share a batch with
each other and with that command, but not repeat a transaction (ADR-0023,
2026-11-17). Acceptance is idempotent for an exact repeated transaction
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
Navigator node ID. Payload: version:u16, tag:u8, bodyLength:u32, body bytes.
Version 1 retains the table below. Version 2 is admitted only for Android sheet
metrics (tag 2): after the unchanged 176-byte NATE v2 packet append two
little-endian float64 values, offered content width and maximum height in logical
units. Both must be positive and finite. Width is tight; height has zero minimum.
The offer is independent of the observed viewport/insets in NATE. The resulting
body is 240 bytes (247 bytes including framing). Existing v1 events, including
iOS and ordinary Android routes, retain their exact bytes and decoding. Unknown
versions, v2 non-metrics events, truncated/trailing data and invalid offers fail
decoding. This changes no mutation opcode, NATE packet or native C signature;
an older Dart decoder rejects v2 rather than misinterpreting it.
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

On iOS 27.0.x and 27.2.1, the optional
`natively_ios_enable_below_bar_primary_scroll_metrics(epoch)` call enables
tag 2 event version 4 for the current epoch. The body is identical to v1.
Version 4 denotes a positive below-bar primary-scroll recommendation for
a page. False recommendations keep v1, and v2 remains the sheet layout
offer. A host starts each epoch without this opt-in. Other event kinds,
command bytes, and environment packets are unchanged.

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

### Android system color schemes

The optional `int32_t natively_android_get_system_color_schemes(uint8_t *out,
uint64_t capacity)` export accepts a caller-owned buffer of at least 4096 bytes
on the platform thread. It returns the byte count of a UTF-8 JSON object with
`version: 1` and `light` and `dark` maps of the 46 current named ColorScheme
roles as unsigned ARGB integers. Zero signals unavailable and negative values
signal errors. An absent export retains the supplied Dart scheme and existing
native defaults.

Android also publishes the existing root environment notification when only
the palette changes. Dart queries the snapshot before checking visual
environment equality. The notification payload and both NATE layouts retain
their original formats. See the [system color scheme ADR](adr/0054-android-system-color-schemes.md).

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


## Optional runtime display pulse (ADR-0067)

An iOS or Android host that exports
`void natively_ios_request_runtime_frame(void)` or
`void natively_android_request_runtime_frame(void)` accepts a main-thread
request for one display pulse. Repeated requests coalesce with the host's
existing lazy-viewport display work. A real display pulse emits node 0 event
`__natively_runtime_frame__` with one little-endian signed 64-bit monotonic
timestamp in microseconds. The host clock has no wall-time epoch. The
existing synchronous flush events retain their empty payload. Both forms
service pending ordinary work. Only a timestamped pulse advances animation.

The existing event callback copies the packet during ingress. Host reset
cancels the outstanding request. Earlier Dart runtimes ignore the new
payload and still flush as before. On host binaries without the optional
symbol, compatible Dart widgets commit endpoints and completion without
intermediate motion. This extension changes no mutation opcode, mutation
wire version or C callback signature.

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

## Optional iOS standalone accessory layout v1 (ADR-0057)

[ADR-0057](adr/0057-coherent-standalone-accessory-geometry.md)
defines the approved retained, direct standalone accessory scope. This is
independent of the existing mutation, measurement and navigation versions.
Only exact capability 1 and all three exports enable dispatch.

```c
uint32_t natively_ios_standalone_accessory_layout_abi_version(void);
typedef int32_t (*NativelyStandaloneAccessoryLayoutPreparer)(
    uint64_t footer_node_id, uint64_t accessory_root_node_id,
    const uint8_t* environment_bytes, uint64_t environment_length);
void natively_ios_set_standalone_accessory_layout_preparer(
    NativelyStandaloneAccessoryLayoutPreparer callback);
int32_t natively_ios_apply_standalone_accessory_frames(
    uint64_t footer_node_id, uint64_t accessory_root_node_id,
    const uint8_t* batch_bytes, uint64_t batch_length);
```

The native wrapper calls the isolate-local function synchronously on the
platform/isolate thread with the existing NATE environment of the actual
regular accessory allocation. The call borrows bytes only until it
returns. Null unregisters before callable disposal and host reset. The
callback returns 0 for applied and acknowledged, 1 for busy, 2 for stale
or retired, 3 for ineligible, and 4 for preparation or application failure.
The ordinary viewport event and allocation path remain available.

The nested frame apply uses an existing encoded mutation batch restricted
to one `SetFrame` per current frame-bearing descendant of the active
retained root. It is callable once for the matching live footer and root
within that wrapper call. Validate byte bounds, record count, identity,
ancestry, unique IDs, completeness and numeric ranges before any view
write. Use existing native error results. The UIKit-owned root frame is
excluded. The scope excludes active transaction, recursive allocation or
measurement entry, staged, held, replaced and retired presentations. The
only native measurement admitted inside preparation is the existing
detached ordinary paragraph measurement at the real computed width.

Apply complete descendant frames before the UIKit callback returns.
Dart acknowledges them as observed native geometry before returning 0.
The next normal materialization diffs against those observations and
acknowledges the captured set only on successful commit. Any events caused
by application remain buffered in arrival order until the ordinary
runtime-frame callback. A rejected update does not claim acknowledgement.

### Shared iOS button configuration measurement v11

Content ABI v11 (mappingVersion 9) retains the v10 request/result record shape
and numeric OS version fields. It admits the existing iOS appearance, control-size
and corner/style fields for configured family 1 as well as family 2. Shared
text-button iOS styling and the hosted family-1 toolbar default require mapping 9;
older hosts fail explicitly before transport. This is a versioned interpretation
extension, not a new mutation layout or opcode.

### Ordinary label button variants (ADR-0037)

Optional `natively_<platform>_label_button_variants_abi_version()` returns `1`.
It admits ordinary configured label profiles `2` (filled), `3` (tonal),
`4` (outlined), and `5` (elevated) for family `1`. The same values occupy the
existing `u16` fit profile and mounted integer `buttonStyle`. Profile `1`
remains TextButton. Family `2` remains the distinct IconButton family.

The profiles reuse Android mapping 3 (standard v5 and its existing native
typography/icon-metrics envelopes) and iOS mapping 9 (v11). The version-1
capability is negotiated independently of the context record and its absence
or an unknown version prevents sending the new profiles. Existing hosts may
continue to receive the unchanged profiles. This capability adds no AppBar
slot representation, record layout, callback, or native view type.

### AppBar button hosting capability (ADR-0038)

Optional `natively_<platform>_app_bar_button_abi_version()` returns at least 1
for expanded leading/actions hosting. Absent or zero rejects expanded
configuration before transport. iOS reports 2 on iOS 26+, 1 on iOS 16–25,
and 0 earlier. Android reports 1.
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

Version 2 admits the optional color property `buttonIOSBarForegroundColor`
only on an iOS 26+ prominent system AppBarIconButton. The host prepares an
original-rendered SF Symbol for that color and preserves the existing
`buttonIconColor` as the prominent item's fill tint. Clearing the foreground
restores UIKit's contrast. The host validates the final system-item mode and
prominence before changing the native item. Version 1 retains the existing
single tint mapping, including the glyph fallback before iOS 26.

iOS AppBar button capability 5, available on iOS 17.4 and later, adds a
title-only system item. It sends `title` with the existing no-image tag `0`,
zero image geometry, no symbol or selector, and ordinary button state and
direction. It continues to use the existing menu descriptor and selection
event. Icon items keep their earlier property set. Dart sends the new system
title combination only to a host advertising capability 5.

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
optional int 1=start/2=center; expanded alignment remains Android-only. Mounted
projection capability 3 additionally maps compact alignment on iOS 16+: 1 selects
UINavigationItem.browser, 2/removal selects navigator. Shared explicit false
requires capability 3; true/null preserve older-host compatibility. iOS hosts
advertise 5 on 16+, 2 below that boundary. Capability 4 includes 1–3 and admits
optional string iosBackIndicatorText on AppBar. It configures decorative native
Back image text independently of predecessor/history naming. Removal clears the
owned per-item appearance and restores predecessor display mode; empty text means
arrow only. Native Back remains the sole interaction target. Android omits this
iOS-only property. Removal restores native defaults.

Capability 5 additionally admits the existing `contentScrollView` boolean on
`NativelyTextView` for a managed AppBar route's top edge. False or null retires
the designation on the same editor. An enclosing route scroll view remains
authoritative. Dart omits this editor designation on Android and older iOS
hosts. The existing ensure-visible record still carries the editor's layout
rectangle. The iOS scroll host can use the attached focused editor's current
native caret when the rectangle exceeds the visible viewport. No record or
opcode changes are introduced.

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
null-removal semantics and validation. Compact alignment is also emitted on iOS
with capability 3; expanded alignment is emitted only for Android. iOS accepts protocol-valid subtitle intent below 26 but invokes no
unavailable API and displays no subtitle; no content fallback is installed.

## ADR-0026 retained-exit OPEN manifest (mutation ABI 8)

Owner-approved 2026-10-28. Existing PUBLICATION opcode/action framing remains
`0x0D:u8, action:u8, bodyLength:u32, body`. ABI 8 OPEN action 1 has exactly:

| Order | Field | Bytes / bounds |
| --- | --- | --- |
| 1–5 | sessionEpoch, boundaryNodeId, publicationId, expectedPublishedGeneration, candidateRootId | five little-endian u64; existing signed-63-bit identity bounds |
| 6 | oldRootId | u64; existing zero-root rules |
| 7 | scopeKind | u8: 0 native ancestor, 1 external root |
| 8 | additionalExitRootCount | u16, 0..65535 |
| 9 | additionalExitRootIds | count u64 IDs, positive signed-63-bit, strictly ascending and unique |

Body length is exactly `51 + 8 * count`, without padding or a nested header.
Count zero is mandatory outside native-ancestor no-candidate removal
(`scopeKind=0, candidateRootId=0`). Root IDs must be disjoint ordinary published
subtrees rooted directly under retained nested scroll owners inside the existing
boundary, and must not overlap oldRootId, surviving content or another
publication/presentation/interaction owner. Both hosts validate the complete
manifest before installing any hold; stale/foreign/reparented/reordered structure
remains rejected. The existing hold makes exactly the removed roots native-inert
while preserving surviving siblings' interaction and the published geometry.

The manifest is immutable and part of OPEN idempotence. STAGE cannot change it.
PUBLISH removes exactly the declared exits with the original removal, eligible
entries and coupled geometry through the existing full pre-effect validator.
Failure/abort retains the old projection and inertness; a successor must cover
previously retired roots. Only exact PUBLISHED promotes the Dart baseline.
[ADR-0026](adr/0026-coherent-native-replacement-publication.md) defines the
remaining admission/release restrictions; this is not a general subtree edit API.

Mutation negotiation requires the **exact matching ABI 8**, independently of
search or measurement capabilities. ABI 7 OPEN has exactly 49 body bytes; hosts
must not guess version from length. Immediately preceding Android/iOS ABI 7
decoders reject the ABI 8 header before decoding or applying any commands. No
older host receives an ABI 8 extension under an unchanged-version assumption.
Dev and FFI share the same model, framing, bounds and validation. Other
PUBLICATION action/event layouts are unchanged; measurement versions do not
change.

## ADR-0044 adaptive AppBar search (approved 2026-10-27; experimental implementation, acceptance open)

Mutation ABI 7 adds SEARCH_ACTIVE (0x0F): node ID u64 then active u8 (0 or 1),
little-endian, exactly nine body bytes. Existing records retain their framing.
Independent search capability 1 is advertised as
`natively_<platform>_app_bar_search_abi_version`; absence means unsupported host
protocol, independently of OS availability and other measurement capabilities.
Native view type `AppBarSearch` uses AppBar `searchNode` and required `resultsRoot`
associations. Search editor properties/events reuse the existing editor contract.
`searchActivity` is exactly one bool byte. `searchEnvironment` is exactly the
192-byte NATE v3 packet, with real container-local geometry and once-only insets.
Both transports normalize that packet to NativeEnvironmentSnapshot before delivery.
These notifications are not navigation or publication acknowledgements; results
cleanup settles through the existing publication acknowledgement contract.

NATM/NATR v16 kind 3 retains the complete v15 AppBar prefix/tail, followed by
searchRecordLength:u32. Zero is absent. A present record is exactly:
format:u16=1, hintByteLength:u32, hint UTF-8, queryStyleMask:u8 (bits 0..4), then
present fields in order: color:u32 ARGB; familyByteLength:u32 and UTF-8; size:f64;
weight:u16; style:u8. Size is finite positive, weight uses the editor-supported
range, style is 0 or 1; unknown bits/formats, malformed UTF-8, length overrun,
trailing bytes and invalid values reject the request. Existing 1 MiB record and
16 MiB batch bounds apply with checked arithmetic. Empty hint canonicalizes to
absent for metrics. Optional-field presence remains in cache identity.
Nested button records remain the exact v14 format (no individual version header),
requiring the existing independent typography/icon capabilities only when present.
The existing kind-3 response is unchanged except for echoed outer version 16.
Search capability never upgrades button mapping or enables v16 on other kinds.


### Search results lifetime and hidden release capabilities (approved 2026-10-29)

The independent results-lifecycle capability is exactly 1, advertised by
`natively_<platform>_app_bar_search_results_lifecycle_version` and Dev metadata
`appBarSearchResultsLifecycleVersion`. Missing is 0. The internal registered event
`searchResultsRequired` contains exactly one byte, 00 or 01. Reject other lengths,
values and registration on a non-AppBarSearch node. Existing copied, ordered
registered-event ingress and failed-commit event rollback apply on both transports.
01 follows actual native presentation; 00 requires completed native dismissal,
including interrupted opening that actually finishes hidden. This event is
independent of deduplicated public searchActivity. Geometry, keyboard visibility
and close requests are not release authority.

Hidden release publication has its own capability, exactly 1, exported by
`natively_search_results_release_publication_capability` and Dev metadata
`searchResultsReleasePublication`. Missing is 0. New search admission requires
search 1, lifecycle 1 and release-publication 1 before projecting any search
subtree. Unknown versions fail admission; neither OS availability nor a measurement
version implies any of these capabilities. Non-search clients remain unaffected.
Dev implementations must advertise the same metadata and implement the same
semantics; shared model/byte tests do not establish live Dev integration acceptance.

Mutation/publication ABI 8 bytes, measurement v16 and existing event envelopes
remain unchanged. The release capability admits only the exact completed results
lifetime under the currently associated retained measured search root: candidate
zero, scope zero, no additional exits, empty STAGE mutations/requirements and exact
retired-subtree unregister/remove/delete effects at PUBLISH. Existing baseline,
phase, association, identity, overlap and active-interaction checks are revalidated
before effects. Release authority never establishes drawability for a candidate.
Detached ordinary roots gain no permission. Abort/failure cannot consume authority
or promote the baseline; only exact matching PUBLISHED promotes it. Reopening does
not turn cleanup into replacement: fresh native projection remains outside the
opened release until its exact settlement, then uses ordinary reconciliation.
See ADR-0026 for the complete bounded proofs.


### AppBar search placement — NATM/NATR v17 (ADR-0044, approved 2026-10-30)

Independent optional export `<platform>_app_bar_search_placement_version()` returns
1. Absent/other versions do not admit nondefault placement. It does not upgrade
search, button mapping, typography, icon metrics or OS availability capabilities.
Mounted AppBarSearch property `searchPlacement` accepts only string `appBar`;
omission/null clears to automatic. Both transports use existing NativeValue framing.

NATM v17 admits kind 3 only. Each length-prefixed record contains the complete
v16 AppBar record followed by exactly one u8: 0 automatic, 1 appBar. This byte is
outside the nested search record but inside the outer record length. Absent search
requires 0. Nested buttons remain v14 without individual version headers, with the
existing independently negotiated prerequisites; zero nested buttons requires no
button capability upgrade. Existing count (4096), UTF-8 (65535 bytes), record
(1 MiB) and batch (16 MiB) bounds apply. Unknown placement, short/trailing data,
absent-search/nonzero placement, malformed nested records and incompatible context
reject before effects. Nondefault intent requires placement 1, search 1 and static
AppBar fitting 3; nested buttons additionally require typography/icon metrics 1.
Default-only batches keep their prior selected version. A mixed v17 batch encodes
automatic records with byte 0. NATR echoes 17 and retains the existing 52-byte
metric record and complete serial/status/finite-result validation. Version mismatch
rejects the complete response. Placement and capability join existing cache/context
identity. No mutation ABI 8, publication, event or lifecycle framing changes.


### AppBar search entry — NATM/NATR v18 (ADR-0044, approved 2026-10-31)

Independent optional export `<platform>_app_bar_search_entry_version()` returns 1.
Missing/other versions reject nondefault entry before effects. This capability does
not imply placement, button mapping, typography, icon metrics or OS availability.
Mounted `searchEntry` is absent/null for adaptive, or string `icon`, `field`, `none`.
Unknown/type-invalid values reject. A retained owner cannot change its effective
entry, including clearing to adaptive; both hosts prevalidate the whole batch.
The Dart projection validates before widget/callback/results changes.

NATM v18 admits kind 3 only. The existing u32 length-prefixed AppBar record is the
complete v17 record, followed by exactly one u8 **inside that record length**:
0 adaptive, 1 icon, 2 field, 3 none. This follows the v17 placement byte, outside
its nested search record. No search requires both placement and entry bytes zero.
Nested buttons retain the established v14 framing without individual headers;
their independent capability prerequisites are unchanged. No hosted buttons implies
no button-capability upgrade. Existing count 4096, UTF-8 65535-byte, 1 MiB record
and 16 MiB batch bounds remain. Unknown entry, missing/trailing bytes, nonzero entry
without search, malformed nested records, incompatible capabilities and stale
context reject the complete exchange. Nondefault entry requires entry 1, search 1
and static fitting 3; nondefault placement additionally requires placement 1.

Default-only batches keep prior version selection. A mixed v18 batch writes entry
0 for adaptive records. NATR echoes 18 with the unchanged 52-byte complete metric
record and serial/status/finite-result validation. Wrong version/context or failed
batch cannot populate the cache. Entry and independent capabilities participate in
request/context equality, cache identity and batch deduplication. Dev and FFI carry
the same mounted NativeValue and intrinsic intent. No activity/results event,
publication ABI 8 byte, navigation or scheduling contract changes.

### Scroll keyboard dismissal capability (ADR-0017, 31 October 2026)

Optional native exports `natively_ios_scroll_keyboard_dismissal_version` and
`natively_android_scroll_keyboard_dismissal_version` return capability 1.
The platform-neutral capability/context field is `scrollKeyboardDismissal`.
Missing export means zero; an unknown version does not authorize new semantics.
This capability does not select a NATM/NATR version or upgrade button/search
mapping. Generic integer property `keyboardDismissBehavior` retains 0=manual,
1=onDrag and admits 2=interactive only with capability 1. Both transports use the
same mutation and whole-batch validation. Native hosts reject invalid values
before effects; clearing restores manual. ABI 8 framing and measurement records
are unchanged. UIKit owns interactive progress/cancellation; Android's value 2
uses the documented immediate-on-drag fallback.

### PageView scroll capability (ADR-0066)

The optional `natively_ios_scroll_paging_version` and
`natively_android_scroll_paging_version` exports report capability 1.
An absent export reports zero. A host with an absent or unrecognized value
cannot admit `PageView`. This field does not select a measurement envelope
version or change the mutation record format.

`scrollPageSnapping` is an optional Boolean property limited to `UIScrollView`
and its `ScrollView` alias. True enables native page settlement. False
uses ordinary drag settlement while keeping page-unit resize and accessibility
behavior. Null clears page mode. Both hosts validate the property before
effects. Page commands and progress use existing logical offsets,
`SCROLL_TO`, `scroll` and `scrollAnimationEnd`.

### Section heading capability (ADR-0069)

Optional exports `natively_ios_list_section_heading_version` and
`natively_android_list_section_heading_version` report capability 1. The
existing typed `SET_PROPERTY` carries `sectionHeading` on `NativeParagraph`.
True sets the native heading trait. False or null clears the trait. The
label and other accessibility properties keep their ordinary meanings. Both
hosts validate the type and node before effects. With a missing or unknown
capability Dart omits the property and retains the accessible paragraph.
Mutation framing, events and measurement records stay the same.

### Native ListTile and shared plain UIKit ListView (ADR-0069)

The optional `natively_<platform>_list_tile_version()` permits grouped
rows at iOS value 3 or Android value 2. Value 4 also permits standalone
or ordinary rows on the matching platform. iOS value 5 includes these
behaviors and permits the internal shared plain collection. iOS value 6
adds ordinary content and explicit padding to the grouped table. Older and
unrecognized hosts keep the ordinary ListView and Section fallback and
never receive the shared view, indexed-demand registration or row anchors.

On iOS, `NativeGroupedList` accepts a single UTF-8 `groupedList` string
property in an ordinary acknowledged batch. The 65,535-byte JSON
descriptor contains version 1, a Boolean RTL flag, then section
records. A section carries a positive uint32 ID, optional header and
footer strings and a list of [positive uint32 row ID, row fields]
records. Section IDs and global row IDs are independently unique.
The row fields carry version 1, direction, a zero position, title,
subtitle, their optional accessible labels, leading and trailing
SF Symbol descriptors, optional accessory label and three Booleans
for body action, body enabled and accessory enabled. The host validates
the complete shape before applying the batch. Native table cells are
local UIKit objects without application-tree IDs or Dart frames.

`groupedListAction` contains a uint8 action (0 body, 1 accessory)
and uint32 row ID in little-endian order. When a controller is attached,
`groupedListScroll` carries float64 logical offset followed by float64
maximum extent, both little-endian. Observations run after native layout
and coalesce at display cadence. `SCROLL_TO` and `scrollAnimationEnd`
use their existing representation for this type. Removing observation
cancels an animation at its current native position. The table has no
lazy-content preparation or correction-opcode contract. All group events
use the existing UI-thread dispatcher and borrowed callback payload
lifetime. The bridge copies the payload before returning.

On Android, `NativeListTile` accepts the version-1 row descriptor, using
native group positions and existing platform glyph selectors. Passive
section labels use descriptor version 2. The existing scroll view uses the
optional Boolean `groupedSectionList` for the Material viewport canvas.
`onTap` and `onTrailingTap` are separate registrations on the mounted row.
NATM 30 fit requests use the existing measurement header and a length,
request ID, uint64 metric-context serial, float64 width, float64 height
limit (-1 unbounded) and the row or label descriptor bytes. Each NATR 30
result contains request ID, status, serial, width and height. The host
fits the same Material components that it mounts. iOS values 4 through 6
also use NATM 30 for ordinary-row fitting. A version-3 descriptor adds
two finite non-negative leading slot dimensions. Its ordinary native
child is a single passive UIView root. The slot host keeps canonical
content frames and inserts them in the native accessory container.

`NativePlainList` accepts `plainListCount` as a uint32-range integer.
Each direct row anchor is an existing UIView with a unique
`plainListIndex` integer below that count. Canonical ordinary child
links are the committed association. Each anchor carries zero logical
main-axis origin, a cross-axis inset and its allocated bounds. The
host uses the native collection layout for the physical main-axis
position and validates parent association, geometry and uniqueness
before application. An explicit anchor can contain no native children.
An absent index has not been prepared.

`plainListDemand` carries a version byte (1), a reason byte (0 current
viewport/prefetch, 1 held programmatic destination), little-endian
uint16 range count, then pairs of little-endian uint32 indices for
sorted nonoverlapping half-open ranges. A zero range count clears that
demand. Demand is coalesced outside the collection data-source call.
Metrics use the existing `groupedListScroll` payload. `SCROLL_TO`
can accept a cold command and execute it after the needed anchor
frames and roots have committed. `scrollAnimationEnd` retains its
existing payload, and `ENSURE_VISIBLE` can address a live acknowledged
anchor as described above. UIKit owns offset and touch interactions.


### Grouped UIKit list ordinary content (ADR-0069)

iOS ListTile capability 6 includes capabilities 3 through 5. A
`NativeGroupedList` may own committed `UIView` anchors with
`groupedListContentSlot` integer, where 0 is its native table header
and 1 its native table footer. The host matches canonical child
associations, validates contiguous same-role runs and finite frames,
and uses the existing child frames for each ordinary subtree. Its
table supplies the physical position of each run, including after
its height changes. Existing `contentPaddingTop` and
`contentPaddingBottom` permit a native content inset on this owner.
The optional `groupedListCanvas` bool on the table's UIView wrapper
selects UIKit's adaptive grouped background. Neither the grouped
descriptor format nor existing scroll and activation events change.

UIKit ListTile capability 10 also accepts a `groupedListCanvas` ARGB
color on this UIView. The existing Boolean and null values retain
their meaning. On the `NativeGroupedList` itself, the same key accepts
ARGB, false for a transparent table under an explicitly colored
wrapper, and null to restore the native table's original adaptive
background. This changes paint without replacing the viewport, rows
or descriptors. Dart omits the new forms on older hosts. Android
uses the existing grouped viewport and generic `backgroundColor`.

Capability 6 also admits middle bands. For one of these anchors,
`groupedListContentSlot` is 1 plus the uint32 section ID and is
encoded in the existing signed integer property. The high bit of the
section ID is set for that synthetic ordinary-only section. Its existing
grouped descriptor record has null header and footer strings and
an empty row array. Authored section IDs use the low half of the uint32
space in this mode. The native host validates the slot against its
current descriptor or the validated replacement in the same batch.
Anchors of a given band are contiguous and use the existing bounds
and child geometry. Their physical container is a UIKit table
supplementary view, and group and band changes commit in one batch.

#### ListTile style records

iOS capability 7 and Android capability 5 retain the earlier row and fit
records. For row descriptor version 4 the first thirteen fields follow
the existing row record. The two following fields are a nullable
`[width, height]` passive leading size and a seven-field style array.
The style array is `[titleStyle, subtitleStyle, minVerticalPadding,
minTileHeight, headline, hideSeparator, subtitleSpacing]`. The three
dimensions are nullable finite nonnegative values. The two Boolean
values are false on Android, and subtitleSpacing is null on Android.
A text style is null or `[argb, fontSize, weight, italic, family]`.
All five fields are nullable. ARGB is unsigned 32-bit, font size is positive
and finite, weight is one of the existing 100–900 hundred-step values,
italic is Boolean and family is a nonempty UTF-8 font family. An empty
style array of all null fields is represented as null. The same version
is accepted by the row host and existing NATM 30 fitting. Section label
records stay at version 2.

When a grouped UITableView hides separators, grouped envelope version 2
is `[2, rtl, sections, true]`. Version 1 keeps the normal table policy.
Both envelope versions accept valid grouped version 4 rows without a
composed leading size. Style descriptors are only sent to a capable host.
Existing geometry and event formats are unchanged.

Android ListTile capability 6 also accepts the existing version 3
passive leading size and version 4 nullable size pair in grouped row
positions 1 through 4. The explicit dimensions are mutually exclusive
with a projected leading icon. The fitting descriptor, canonical
child relationship and row action events are the same as for an
ordinary Android row. Section label records still use version 2.

## AppBar native subtree hosting — ADR-0045

The mutation ABI remains 8; no opcode is added. Optional
`natively_<platform>_app_bar_subtree_abi_version()` returns 2 on the
implemented iOS/Android hosts (0 on macOS). Known1 remains compatible for AppBar
composition. Known2 adds body composed IconButton hosting and fitting (E1–E4).
Known3 retains both and adds the composed glyph contract below.
Missing/unknown capability rejects
requested composed configuration before publication; ordinary bars retain their
prior protocol. This is independent of runtime OS availability and search support.

Existing typed SET_PROPERTY carries AppBar `appBarTitleRoot`, frameless item
`hostedSubtreeRoot` / `hostedSubtreeMode` (0 passive leading, 1 configured button),
and root `hostedPreferredWidth` / `hostedPreferredHeight`. IDs are positive or
null to clear; preferred dimensions are a finite nonnegative pair, or both absent
for the initial reservation. Native validates the complete final association
graph before effects: unique parentless registered presentation root, correct
bar/item role, passive descendants, no events/nested native controls, compatible
title and named primary-action mode. Native clips allocations; Dart enforces
preferred sizes against native offers. Clear association before releasing root.

Ordinary root event `hostedBounds` is exactly 48 little-endian bytes:
`u32 format=1; u32 flags; u64 metricContextSerial; f64 offerWidth, offerHeight,
allocatedWidth, allocatedHeight`. Only flag bit0 (visible) is valid. Offers are
finite positive; allocations finite nonnegative and at most offers; visible
allocations are positive. Dart rejects malformed bodies, ignores stale context
and unregistered roots, and retains last valid allocation while hidden. Event
bytes are copied within the existing callback lifetime. No synchronous Dart
layout is called from native fitting. New root attachment resets bounds dedup.

Android static AppBar intrinsic capability 4 uses NATM/NATR v19. The exact v18
kind-3 prefix is followed by `u32 extensionByteLength`, then `u16 format=1`,
`u16 count`, then 20-byte descriptors: `u8 role` (leading0/title1/action2),
`u8 mode` (passive0/button1), `u16 actionIndex` (zero except actions),
`f64 preferredWidth`, `f64 preferredHeight`. Length is `4+20*count`. Ordered unique
roles/action indices, matching nested v14 records, valid enums/finite geometry,
existing record limits and exact exhaustion are mandatory. Empty button projection
is permitted only with its matching composed descriptor. Kind-3 result shape is
unchanged and echoes v19. Previous byte fixtures/versions remain unchanged.

See [ADR-0045](adr/0045-native-subtree-hosting-for-appbar-composition.md) and its
[byte/native/application evidence](tasks/app_bar_avatar_2026-11-03/README.md).
The platform-neutral model is shared. No executable Live Dev consumer exists;
no application-level Dev execution is claimed.

### Composed IconButton glyphs — subtree capability 3 (ADR-0045)

Android and iOS 17+ advertise capability 3. iOS 16 advertises 2 and
retains the explicit icon-size and color contract. NATM/NATR v19 accepts
known capabilities 1–3. Body fitting (v23) accepts 2 and 3.

NATM/NATR v26 fits native-default glyphs with the existing 16-byte envelope
and configured-button kind 1. The request uses the platform's existing
configured-button fields and appends `u64 ownerId` and `u32 appearanceFlags`
in little-endian order. These fields are part of the measurement cache key.

- iOS uses the v11 fields, mapping 9, family 2, and system symbol tag 4.
  `ownerId` is zero for body fitting or the positive signed-64 identifier
  of the mounted toolbar button. Flags carry the existing iOS native style
  (bit 0), prominent toolbar treatment (bit 1), and an explicit border
  width (bit 2). The toolbar treatment requires a nonzero owner. Other bits
  are reserved. The host uses the root's UIKit content-size category for
  body fitting. For toolbar fitting, the existing bounds event first
  publishes an offer once UIKit mounts the button. The offer carries the
  host's metric context serial, and the host fits against the button's
  effective content-size category sampled with that offer.
- Android uses the v14 fields, mapping 3, family 2, and bundled font glyph
  tag 1 with the native-size sentinel `-1`. Both trailing fields are zero.
  The host queries the stock MaterialButton size in the matching style and
  resource context.

Successful fits return the existing 52-byte kind-1 response with no baseline.
The transport splits mixed versions and preserves input order. The native
host validates the configured context before fitting.

The existing passive glyph leaf may set `hostedButtonGlyph` to the JSON array
`[symbol, selector, codePoint, weight, size, scale, nativeTint]`. iOS supplies
`symbol` and null for the bundled glyph fields. Android supplies `selector`
and `codePoint` with a null symbol. A null `size` requests the native default
multiplied by the positive layout scale. Explicit resolved sizes use scale 1.
`nativeTint` selects the live button's state-dependent tint. The existing
`textColor` property carries explicit tint. Pre-effect validation requires a
matching passive descendant of a configured button slot. The native button
continues to own input and accessibility for the composition.

## Native scroll refresh — ADR-0074

Optional `natively_<platform>_refresh_indicator_abi_version()` returns 1
when the paired SDK includes the refresh viewport. There is no measurement
protocol allocation. The `NativeRefreshIndicator` node holds one direct
ordinary native scroll. Its Boolean `refreshing` property starts or ends
the stock refresh control. `refreshRequested` carries no payload and reports
a terminal native activation. Dart observes the running value before callback
delivery so early or failed completion still sends the native end. Android
direct interception is admitted outside its existing nested scroll placements.

## Native time picker — ADR-0075

The independent optional `natively_<platform>_time_picker_abi_version()`
returns 1. An absent export sends no picker mutations or commands. The base
mutation ABI and native measurement protocol stay unchanged.

- iOS `NativeTimePicker` consumes `timePickerInitialMinutes` as an integer
  in `0..1439`. The view fills its Dart-assigned sheet viewport. The leaf
  owns its native subview fitting. `timePickerConfirmed` carries the current
  committed minute of day as u16 little-endian. `timePickerCancelled` is
  empty. Native Done reads the control synchronously at activation.
- The Android configured prepare action (8) has a reserved option marker
  `0x8000` in the Android option mask. It requires kind 2, both masks
  otherwise zero, then u8 hour in `0..23` and u8 minute in `0..59`. The
  descriptor is exclusive to Android and requires an imperative single
  overlay push. UIKit rejects this Android-only option.
- Android native-confirmed settlement v5 uses the navigation event header
  and v3 configured projection, followed by the removed presentation ID
  as u64 little-endian, hour as u8 and minute as u8. It requires a committed
  native removal of the matching top picker. The stock dialog's matching
  `onDismiss` supplies terminal evidence. Cancel and programmatic pop
  continue to use the existing settlement formats with no time payload.

## Native Gregorian date picker — ADR-0076

The independent `natively_<platform>_date_picker_abi_version()` export
returns 1 on admitted paired hosts. It returns 0 on iOS before 16. The base
mutation and measurement ABIs stay unchanged.

- The UIKit `NativeDatePicker` leaf consumes the immutable JSON array
  `datePickerDescriptor` `[firstDay,lastDay,initialDayOrNull,openDay]`.
  Each number is a signed day since 1970-01-01. `datePickerConfirmed` is the
  day as i32 little-endian. `datePickerCancelled` is empty.
- Android configured prepare action 8 uses sheet kind 2, iOS option mask
  zero and Android option marker `0xc000`. Four i32 little-endian words
  encode first, last, initial and opening day. The initial word is INT32_MIN
  when absent. Ordered inclusive bounds admit the opening and optional
  initial day. This stock picker is admitted for a single imperative push.
- Native settlement event 6 uses the v3 configured projection and appends
  the removed presentation ID as u64 little-endian and the selected day
  as i32 little-endian. The result is valid for the exact removed native
  picker and its inclusive range. The existing null and time formats stay
  unchanged.

## Native retained-content dialog — ADR-0077

UIKit uses the existing configured `IOSSheetOptions` form sizing, dismissal
and content-detent fields. Android optionally exports
`natively_android_floating_dialog_abi_version()` returning 1. Configured
prepare action 8 with kind 2 reserves Android mask `0xa000` and iOS mask zero,
followed by one Boolean byte (0 or 1) for native dismissal. The Android
descriptor is admitted only for one imperative overlay push. The existing
metrics separate actual native bounds from the native available layout offer.
Typed Dart pop and native dismissal use the current settlement and release
events. No base mutation, event or measurement version changes.

### Stock AlertDialog

Optional `natively_<platform>_stock_dialog_abi_version()` returns 5 on Android and 4 on iOS.
Version 1 required a nonempty action list. Version 2 adds a zero count
without changing the descriptor or settlement format. Dart only sends
a zero-action descriptor to hosts reporting version 2 or later. Version 3
also accepts the existing validated `nativeTheme` property on the detached
stock presentation root. Normal materialization delivers it before PREPARE
and carries subsequent updates and clears. It has no effect on root geometry.
The existing configured prepare action 8 uses presentation kind 2,
iOS mask zero and second mask `0x9000`. The stock descriptor is limited
to 16 KiB including the masks. A flags byte marks dismissal, presence
of a title and presence of a message in bits 0 through 2. Present strings
use the existing u16 UTF-8 length prefix. The descriptor continues with a u16
action count and records containing label, style byte, action flags byte
and Android slot byte. Styles 0–2 are standard, cancel and destructive.
Action flags carry enabled and UIKit preferred in bits 0 and 1. Android
slots 1–3 are positive, negative and neutral. UIKit records use slot
zero. Android records omit UIKit preferred.

Android version 5 admits a nonblank application binding name up to 1024
UTF-8 bytes. A stock configuration carries `binding` and optional `resultCount`
for native adapter rows. Stock row positions follow the existing action
indices in event 7. A retained dialog with a binding uses mask `0xa001`,
the ordinary dismissal Boolean and a u16-length UTF-8 name. Unbound retained
dialogs keep `0xa000`. The host validates provider availability at preparation.
No cursor, callback, key event or adapter reference travels over FFI.

Version 4 reserves flag 0x08 for a u16-length UTF-8 JSON configuration
following the actions inside the 16 KiB bound. It carries field options,
capture indices and platform-specific options. The detached root accepts
`stockDialogUpdate` for changes to existing text, enabled and preferred
slots. Updates never replay editor or selection state. Settlement version 8
extends version 7 with a u32 byte length and UTF-8 JSON array of strings
or selected indices for submit only. Android item results follow the button
indices. Legacy descriptors and ordinary results keep the earlier encoding.

The host prepares a real native alert without supplying a Dart viewport
generation. The measured readiness path remains unchanged for retained
content. Settlement event version 7 uses the configured projection format
and appends the removed presentation ID as u64 and the selected action
index as u16. Dart validates identity, action range and enabled state
against the outgoing route before resolving its typed result. Native
cancellation and ordinary programmatic pop keep their existing formats.

## Stock single-selection SegmentedButton — ADR-0073

Optional `natively_<platform>_segmented_button_abi_version()` returns 1.
NATM/NATR v34 reuses the 16-byte header, with 1–4096 requests and a maximum
total request size of 16 MiB. Each request has u32 record length, u16 kind
10, u16 zero and u64 current metric context serial. The remainder of the
record contains a UTF-8 JSON array of nonempty single-line titles, up to
32768 bytes. Its result is the standard 28-byte record with preferred width,
height, baseline -1 and status 0. Invalid batches write no results.

The `NativeSegmentedButton` view type consumes `segmentDescriptor`, a
32768-byte maximum UTF-8 JSON value `[1, [[token, title, enabled], ...]]`.
Tokens are unique positive signed 32-bit integers.  `segmentSelection`
names a token in the final descriptor for the commit. The two properties
can arrive in either order. The other properties are `enabled`,
`textDirection` and ordinary hidden state. UIKit and MDC own geometry
inside the control. The sole `segmentChanged` event is one positive token
in four little-endian bytes. Host-authored selection updates emit no event.

## Adaptive native LinearProgressIndicator — ADR-0072

The optional `natively_<platform>_linear_progress_abi_version()` export
admits value 1. NATM/NATR v33 uses the 16-byte envelope and 1–4096
records. A 32-byte record contains u32 length 32, u16 kind 9, u16 reserved
zero, u64 metric-context serial, f64 offered logical width, u8 mode (0
determinate, 1 unknown), and seven reserved zero bytes. The existing
28-byte result record returns the positive offered width, stock fitted
height, baseline -1 and status 0. Malformed records, stale contexts,
unusable widths and undersized outputs fail before any result is written.

The `NativeLinearProgress` view type accepts nullable `linearProgressValue`
(finite binary64 in [0,1] or null), `semanticsLabel`, `textDirection`
and ordinary hidden state. No event is registered. The iOS host retains
the outer leaf and only mounts the active stock progress control. Android
retains the native linear view and changes its native progress mode.

## Continuous native Slider — ADR-0071

The optional `natively_<platform>_slider_abi_version()` export admits value
1. NATM/NATR v32 uses the existing 16-byte header with 1–4096 records.
Each 24-byte record contains u32 length 24, u16 kind 8, u16 reserved
zero, u64 metric-context serial and f64 offered width, in little-endian
order. The stock control fits at that logical width. Positive finite
measurements use the existing 28-byte response record, returning the
offered width, native fitted height, baseline -1 and status 0.
Rejection leaves the response untouched. The native hosts reject widths
that cannot display an operable track or exceed native coordinate limits.

The `NativeSlider` type uses the existing mutation framing with Boolean
`enabled`, optional `semanticsLabel` and `textDirection`, and
`sliderPosition`. The position is the exact binary64 representation of a
finite Float32 in [0,1]. Ordinary hidden state is allowed. Only
`sliderChanged` can be registered on this type. The event contains one
phase byte followed by the Float32 position in little-endian order.
Phase 0 is a continuous proposal, 1 is an observed touch endpoint and 2
is a direct native adjustment proposal. A native cancel rollback
contributes the endpoint observation. Existing event buffer ownership
and current-node dispatch rules apply.

## Stock native Switch — ADR-0070

The optional `natively_<platform>_switch_abi_version()` export admits value 1.
A missing or unknown value specifically disables Switch admission. It has no
effect on the existing widget catalogue.

NATM/NATR version 31 uses the existing 16-byte header and 1–4096 records.
Each request contains exactly 16 bytes in little-endian order. The first
four bytes encode length 16, followed by kind u16 7, reserved u16 zero and
the current native metric-context serial u64. The response preserves record
order and uses the existing 28-byte size/status form: positive finite width
and height in logical units, baseline -1, and status i32 zero. The host
validates all records before writing any result. No label, value, color or
layout constraint is part of the measurement key. A detached stock control
supplies natural size before Dart applies parent constraints.

Within the current mutation framing, `NativeSwitch` admits Boolean `checked`
and `enabled`, an optional string `semanticsLabel`, and ordinary hidden state.
Its exclusive event `switchChanged` carries a single byte, 0 or 1. Native
property writes cause no application callback. The receiver records the
terminal native state through the existing observed-property commit owner.
No mutation opcode, event pointer lifetime or older measurement version changes.

## Native circular progress and passive actions — ADR-0046

The mutation ABI remains 8. Independent optional exports
`natively_<platform>_circular_progress_abi_version()` and
`natively_<platform>_passive_app_bar_actions_abi_version()` negotiate independently:
circular progress admits 1/2 (current hosts advertise 2), passive actions exactly 1.
Missing/unknown versions authorize neither feature;
macOS reports 0. Neither implies button, subtree, search or AppBar measurement
capabilities. Registered passive progress leaf `NativeCircularProgress` has no
children/events. Its final canonical property schema, compatibility normalization and all-or-nothing
pre-effect validation are normative in [ADR-0046](adr/0046-native-circular-progress-and-passive-appbar-actions.md).

NATM/NATR **v20** admits only typed kind4 progress measurements. The exact
88-byte-plus-resource/locale request and unchanged 52-byte result, reserved
fields, finite bounds, current-context requirements and metric-only cache key
are specified in ADR-0046's byte tables. Omitted stroke/gap have canonical +0;
unbounded maxima use −1. Failed/mismatched responses never partially populate
cache. Detached measurement controls must not animate.

The approved variant amendment adds NATM/NATR **v22**, kind4 only, mapping2:
the v20 record receives exactly four trailing bytes, Android selector u8
(0 omitted, 1 flat, 2 wavy), UIKit selector u8 (0 omitted, 1 medium, 2 large),
reserved u16 zero. Only the active platform selector is nonzero; no selector
requires mapping1/v20. Results retain the 52-byte shape and echo v22. Unknown,
opposite-platform or inconsistent selectors reject atomically. Existing transports
partition mapping1/v20 and mapping2/v22 requests and restore original result order.

Public iOS numeric input normalizes to activity mode0; valid Android stroke/gap
overrides normalize to absent before cache/wire/publication. Color and explicit
accessibility strings remain mounted nonmetric properties. Canonical UIKit native
records still reject numeric mode and Android properties; this rejects malformed
transport, not valid shared Dart configurations. Opposite-platform selectors
normalize to absent before capability checks; active selectors require capability2.

Android static AppBar fitting capability **5** selects **v21** for generic passive
actions. It retains the v18 prefix and extends the v19 subtree format to **2**:
action role2 can use passive mode0, with matching presentation3 action containing
zero reserved fields and no nested button record. Descriptor/action indices must
form the declared ordered bijection. Older v19 rejects passive action mode; prior
record bytes are unchanged. Unknown formats, duplicate/missing roles, malformed
lengths and incompatible independent capabilities reject before native output.

Mounted passive action presentation3 carries only its hosted root/mode and
nonempty UTF-8 `hostedStatusText` (maximum65535 bytes), with no enabled/button style or
activation event. Native overflow projects disabled, handler-free textual status.
Android can refresh open rows; UIKit menu content is a snapshot until reopen.
This extension does not turn a passive root into a button or add Dev-specific
interpretation. No executable Live Dev consumer has been validated.

### AppBar paint — ADR-0063

The optional `natively_ios_app_bar_paint_version` export returns 1.
`natively_android_app_bar_paint_version` returns 3. All admitted tiers
use the same paint tuple.
The existing AppBar mutation snapshot can contain an `appBarPaint`
string with JSON array `[1, background, foreground, shadow]`.
Each channel is null or an unsigned ARGB32 integer. Require exactly
four entries, version 1 and at least one present channel.
Validate before applying the batch. Removing the property restores
native or semantic defaults. Missing/unknown capability omits the paint.
Label styles use the existing typed title and subtitle properties and
native fitting fields. NATM/NATR records and AppBar content tiers are
unchanged. AppBar content tier 5 is additive on current UIKit hosts.

Android paint capability 2 adds nullable f64 `appBarElevation` to the
AppBar property set. A supplied value must be finite, nonnegative and
convertible to finite Android pixels. Zero is explicit. Removal restores
the current native default. Dart sends the property to capabilities 2 and 3
with a standard static Android bar, including version 1 paint bytes as
before when a paint channel is set. Version 1 never receives elevation.

Android paint capability 3 adds nullable f64 `appBarScrolledUnderElevation`
with the same finite scaled range. Dart projects it only for the existing
collapsing Android envelope outside Search. The mounted envelope applies
it only while it has one visible primary vertical nested scroll. Removing
the value or the target restores the native lift policy. Neither the
paint tuple nor NATM/NATR byte formats change. Earlier hosts receive no
scroll-linked elevation property.

The optional `natively_android_app_bar_status_icon_version` export returns
1 only for a participating Android application root on API 30 or later.
Capability 1 admits optional Boolean `appBarStatusBarDarkIcons` on AppBar.
True requests dark icons and false requests light icons. Removal restores
the existing owner. No other window appearance, measurement context bytes,
route commands or native layout records change.

The optional `natively_android_app_bar_edge_surface_version` export returns 1.
It admits nullable `appBarScaffoldInsets` on a standard AppBar without Search.
The string contains exactly three JSON numbers `[top, left, right]` in logical
pixels. Each must be finite, nonnegative and fit the Android AppBar padding
range after density scaling. The physical sides protect display cutouts in
both layout directions. An explicit all-zero tuple still selects outer
surface paint. Removing the tuple restores the existing compact row paint
and padding. Other AppBar compositions and earlier hosts receive no tuple.
The measurement query still fits the safe row and uses the existing records
and optional capability lookup path.

### Android AppBar padding — ADR-0042

Android static AppBar capability **6** admits nullable f64 SET_PROPERTY values
`appBarStartPadding` and `appBarEndPadding` on AppBar. NATM **v28** extends
the v21 request with two little-endian f64 values after the subtree section.
The order is start then end. Exactly `-1.0` means absent in the fitting
record. An explicit zero remains a value. Each nonnegative value must be
finite and at most `0x1fffffff` when scaled to pixels. The response shape
is unchanged. Padding is part of native fitting and the Dart measurement key.
Unpadded requests keep their prior wire versions, and older hosts receive
neither mounted property. [Decision record](adr/0042-android-appbar-padding.md).

Android static AppBar capability **7** accepts optional finite nonnegative f64
properties `appBarTitleSpacing`, `appBarActionsPaddingStart`,
`appBarActionsPaddingTop`, `appBarActionsPaddingEnd`, and
`appBarActionsPaddingBottom` for standard bars. Each is bounded at
`0x1fffffff` physical pixels. Removal restores native defaults. NATM **v29**
extends the v28 record with a 40-byte f64 tail in that same order. `-1.0`
means absent, and the four action edges are supplied together. A v29 batch
can include records with no compact overrides. Absent requests keep their
previous exact shape. NATR v29 uses the existing AppBar result record shape.

### MenuAnchor requests and observations — ADR-0047 / ABI8

Additive opcode **0x10 MENU_ACTIVE** has exactly17 payload bytes: existing associated
button ID u64LE, owner u64LE (1..0x7fffffffffffffff), active u8 (0/1). Existing ABI8
framing, canonical MutationBatch codecs, native validation and transport scheduling
apply. There is no new FFI function/view type or Dev renderer. The E2 composed-body
measurement record below is independent of this mutation opcode.
The proposal's earlier “ABI5” table was a documentation error; production framing
remains8. `MenuActiveMutation` is one-shot intent using existing queueMutation/isCurrent.

MenuAnchor owns internal button projection `menuAnchor`: JSON string version2 with
exact keys version/owner/enabled/iosPreferredElementSize/items. owner and each row
token are16 lowercase hex digits in positive signed64 range; enabled reflects the
ordinary button callback. Existing native descriptor rows carry label, enabled,
nullable checked/icon/iconColor. The public facade always omits size (null); this
retained descriptor facility does not admit D5 or ordinary-button configuration.
Pre-effect native validation checks full descriptors/events/source ownership.

`nativeMenuSelect` payload is exactly8 token bytes u64LE; `nativeMenuLifecycle` is
exactly9 bytes (owner u64LE, active u8). Lifecycle completion bypasses the ordinary
user-action route gate; selection does not. Current association/member/enabled checks
remain authoritative over native snapshots. Flat AppBar requests require known
appBarMenuVersion2/3/4; body/hierarchy requires3/4 as specified below. Missing,
legacy0/1 and unknown versions cannot receive a silent partial fallback. Protocol
negotiation is also subject to ADR-0047's initial runtime boundary: iOS17.4+
reports4; iOS16–17.3 reports0 without changing the framework OS floor. Dart
validates runtime/capability before attaching an anchor; native pre-effect validation
rejects unavailable menu declarations and MENU_ACTIVE commands. This changes no
ABI shape, version number or unrelated capability. Native configuration identity
matches completions. No desired-active property or replay queue is introduced.

### Body MenuAnchor / recursive hierarchy — ADR-0047 E1–E4

Menu capability3 includes flat AppBar capability2 and adds body anchors/hierarchy.
Flat AppBar descriptors may remain strict version2; body or nested requests require
known3 and are never flattened. Version3 root keys are unchanged. Each row adds
exactly `children`: null for a leaf, [] for a disabled empty branch, or a nonempty
array for an enabled branch. Branch checked must be null; tokens are globally
unique throughout the tree. Unknown fields, noncanonical types, inconsistent
branch enabled-state and invalid tokens fail whole-batch validation before effects.
Current enabled ancestor membership and leaf callbacks remain authoritative over
native snapshots. ABI8, MENU_ACTIVE and selection/lifecycle payloads are unchanged.

Subtree capability2 adds passive body IconButton content without a new native view
type or event. The actual registered button stays the anchor/input/AX owner; one
live subtree occupies its native content rectangle. Dart supplies finite parent
constraints and retains outer-frame ownership. Existing hostedBounds format1 is
unchanged. Native visibility/clipping and route/publication gates refuse concealed
anchors and dismiss unavailable owners; no remembered opening request is replayed.

NATM/NATR23 is reserved for body composed configured-button measurement. Same
16-byte envelope and kind1; request fixed bytes192 plus existing length-prefixed
strings: common136, canonical zero empty-content extension40, then preferred width
and height f64LE. Concrete typography (not v13 optional typography), family2,
empty title/icon resource, and finite nonnegative paired extents are required.
Mapping is iOS9 / Android3, with known subtree2 and existing content capability
(iOS11 / Android5). Extents participate in metric/cache identity. Response remains
the existing52-byte configured-button result after the16-byte envelope. Mixed
ordinary/composed batches use the existing measurement exchange for each selected
wire version and preserve request order. Earlier record versions are unchanged.

### Styled command leaves — ADR-0047 S1–S3

Known menu capability4 includes2/3 and permits descriptor4. Every descriptor4 row
has the version3 keys plus required `style`: null for unstyled, checked and branch
rows. A styled command leaf contains exactly `foregroundColor`, `backgroundColor`,
`textStyle`, `padding`, `iconSize`. Colors are nullable UInt32 ARGB; iconSize is
nullable finite nonnegative number. padding is null or four finite nonnegative
physical insets `[left, top, right, bottom]` in logical units, direction-resolved
in Dart. textStyle is null or exactly `fontSize`, `fontWeight`, `fontStyle`,
`fontFamily`: nullable finite nonnegative size, integer100–900 by100, integer0/1,
and string respectively. Final image tint uses existing iconColor. Style on a
checked/branch row, unknown keys/types/ranges or version4 on an older host fails
before effects. No new binary record, mutation opcode, event or lifecycle exists.
All declarations without a style keep strict2/3 descriptors. Any nonnull style,
including empty/no-op-only, requires4. Matched Dart/native packages are required;
older Dart must not guess support for4. See [public styling contract](NATIVE_MENUS.md#menuitembutton-styling--approved-experimental-subset).

### Explicit destructive command leaves — ADR-0047 DSTR1–DSTR3

Known menu capability5 includes2/3/4. Current Android/iOS17.4+ hosts report5;
iOS16–17.3 continues reporting0. New Dart selects descriptor5 only when a command
leaf explicitly requests destructive:true. Every recursive row then has exactly
the descriptor4 keys plus required `destructive: bool`; checked rows and submenu
branches must be false. Style remains nullable with descriptor4 validation.
Malformed/nonboolean/missing destructive, true on a checked/branch row, unknown
keys and unsupported versions fail before effects. New hosts retain strict2/3/4
acceptance. Clearing the last flag returns to the appropriate descriptor3/4 (or2
on a compatible flat2 host), without changing owner/token identity. A destructive
request requires5 before publication; no action-dropping fallback is inferred.
No C ABI shape, binary measurement packet, mutation opcode, event, selection or
lifecycle payload changes. Matched Dart/native hosts must ship together.
See [the public role/default/clearing contract](NATIVE_MENUS.md#explicit-destructive-commands--natively-extension).

## Native image composition capability 1 (ADR-0048)

The optional `natively_ios_image_abi_version()` / `natively_android_image_abi_version()`
returns 1. An absent symbol means 0; unknown versions are not admitted. The
existing configured measurement context carries this out-of-band capability to
widgets. ABI8 mutations and NATM/NATR23 remain unchanged. Rebuild native hosts
when adding this surface; layout never queries the export.

An internal ordinary UIView owns acquisition through `imageSource`, a JSON string
`[1,token,uri,scale]`. IDs/tokens are exactly 16 lowercase hexadecimal digits,
positive signed-64. A fresh root-allocated token identifies each changed provider,
including A→B→A. URI is exact `asset://<managed key>` or absolute http/https; scale
is positive finite. Null cancels/clears. This source view does not paint or expose
an accessibility element. Existing platform loaders own acquisition and caching.

The passive leaf type `UIImageView` presents native pixels and has no structural
children or input events. `imageOwner` is JSON `[1,ownerId,token]`, or null to clear.
The owner must be an ancestor with the same current, successfully decoded source;
prospective graph validation rejects invalid bindings before effects. No bytes,
pointers or decoded images cross this boundary. `imageFit` is BoxFit index 0–6,
default contain (1); `imageAlignment` is finite resolved `x,y`; `imageMirror` and
`imageExcludeSemantics` are booleans, default false; `imageSemanticLabel` is a string.
Null resets each style. Decoration-image defaults are unchanged.

The source's registered `imageState` event is copied UTF-8 JSON (at most 1024 bytes):
`[1,token,status,pixelWidth,pixelHeight,errorCode]`. Ready status 1 has positive
integer oriented pixel dimensions and null error. Failed status 2 has null
dimensions and one of `transport`, `http`, `decode`, `asset`. No URL, native error
text or download progress is delivered. Native acquisition identity guards all
completions; replacement/removal/reset cancel and invalidate the old request.
Events use existing commit deferral, then a later Dart turn rechecks mounted state
and token. The retained source continues loading when frameBuilder/errorBuilder
omits the pixels leaf. See the accepted proposal for full clearing/precedence and
platform contracts, and the task report for the exact validated runtime scope.

### Stretchable decoration image admission (approved, implementation in progress)

`imageCenterSlice` is an optional decoration property containing four finite doubles
as the existing comma-separated geometry string: `left,top,right,bottom`, in source
logical units. Null clears. Its final combined managed source, positive scale,
null/fill fit, no-repeat and destination fixed-cap bounds are validated by the
native decoration owner in batch preflight. Independent optional
`natively_{ios,android}_decoration_image_stretch_version()` returns 1; absence is 0.
The existing ingress context carries this capability. No mutation shape changes.
See [contract and evidence](tasks/stretchable_image_decoration_2026-11-07/README.md).

### Approved configured ordinary paragraphs — measurement v25

ADR-0012's 8 November resolved-paragraph amendment extends the existing family,
not the transport. NATM/NATR retain the 16-byte envelope; version25 uses kind6,
flags0 and length-delimited typed records. The request body embeds the canonical
v2 text record followed by int32 alignment (-1/native,0/left,1/right,2/center),
int32 direction (0/RTL,1/LTR), uint32 softWrap (0/1), uint32 overflow (0/clip,1/fade,2/ellipsis,3/visible).
Success carries the existing 28-byte size/baseline result after the 12-byte typed
record header. Optional `natively_{ios,android}_text_paragraph_options_version()`
returns2. Version1 admits clip only; nonclip requires version2. Missing/zero
rejects the configured request rather than silently using
unconfigured text metrics. Old v1/v2 and v24 kind5 records remain unchanged.

All four pinned modes are admitted. Values outside0–3 and malformed fields reject
atomically. Canonical font/run validation applies, including finite nonnegative
resolved font sizes (zero is empty native text), contiguous complete UTF-16 runs
without surrogate splits, and positive signed-32-bit maxLines. Request/cache
identity includes paragraph options and canonical text metrics, excluding colors.
See [the approved exact contract](tasks/native_text_line_limits_2026-11-08/TEXT_CONTRACT_DECISION.md#a-concrete-implementation-decision-resolved-clipped-native-paragraphs).
Its accepted Section C defines capability2, retained allocation/paint ownership
and backward-compatible clip requests.

### Approved opt-in paragraph metrics — measurement v24

NATM/NATR retain their 16-byte envelope. Version 24 uses kind 5, flags 0. Request
records contain u32 total length, u16 kind, u16 flags, u32 embedded v2 record
length, canonical v2 text-record bytes (without envelope), i32 alignment (-1
natural, 0 left, 1 right, 2 center), i32 direction (0 RTL, 1 LTR). Success records
are 84 bytes: u32 length, u16 kind, u16 flags, i32 status=0, eight f64 values
(width, height, first baseline, final left/right/top/bottom/baseline), i32 resolved
direction (-1/+1), u32 zero. Errors have the 12-byte prefix only. Lengths, selectors,
finite metrics and intervals are validated. Optional
`natively_{ios,android}_paragraph_metrics_version()` returns 1; absent/zero rejects
only the opt-in query before transport. Existing text versions are unchanged.
Approval provenance and native display ownership are in
[tasks/trailing_text_layout_2026-11-07/README.md](tasks/trailing_text_layout_2026-11-07/README.md).

## Flat native action-sheet menu capability6 — 8 November amendment

This approved compatibility branch supersedes the historical iOS16–17.3 zero
capability statements in the initial menu sections. Current UIKit hosts report6
only on iOS16–17.3; iOS17.4+ and Android continue reporting5. Capability6 is not
numerically cumulative: matched Dart admits only flat unstyled text commands,
disabled states and destructive roles through existing descriptors3/5. Native
validation rejects checked/icon/submenu/styled/element-size declarations. Other
platform/runtime combinations with6 are rejected. Query and declaration validation
share the same predicate. No opcode, packet, selection/lifecycle payload, C export
or transport shape changes. The existing menu ABI-version export carries6.

`Text.maxLines` separately uses the existing property mutation (`maxLines` positive
signed-32-bit integer or null) and existing NATM text maxLines field (-1 unlimited).
It adds no measurement or mutation wire shape. Matched packages are required;
older labels do not imply support. See ADR-0012 and the native text line-limit task.

## Native navigation bar option metadata

### Independent navigation bar — ADR-0053

The ordinary standalone `NavigationBar` is a leaf with a Dart frame and a native
Material BottomNavigationView or UIKit UITabBar. Its `navigationBar` string property is a
JSON array of selected index, callback-enabled boolean, RTL boolean, and
two to five destination records. Each destination record is a label,
SF symbol or null, bundled glyph descriptor or null, and an enabled boolean.
iOS requires the SF symbol. Android requires its bundled glyph. The host
validates the entire configuration before applying it.
The existing `tabIntent` event carries one unsigned index byte. Only
the paired `NavigationShell` uses `tabViewport` or registers pane roots.

The optional navigation-bar intrinsic query measures the same
validated configuration at a finite logical width. Its result is native bar
height before system insets. Use the application measurement context so
theme, density, font scale and window size qualifiers match the mounted
component. A host without the versioned query rejects the standalone
declaration before projecting a native bar.

NATM v27 contains exactly one record. Its payload is the finite width and
maximum height as little-endian float64 values, followed by the UTF-8
`navigationBar` configuration. Maximum height -1 denotes an unbounded offer.
NATR v27 returns one float64 height. The existing NATM and NATR headers
carry the request and response byte lengths.

The iOS 26+ paired Search projection appends an optional search-marker node
ID to the existing `navigationShell` JSON array. It identifies the shell's
single `AppBarSearch` native item. The root of its existing detached results
subtree keeps the ordinary search results lifecycle. The controller-managed
Search destination occupies the final branch index. The controller's
return request uses the existing one-byte `tabIntent` event and app veto.

The optional `natively_ios_detached_search_version` symbol returns 1 for
the standalone association. On iOS 26 or later, a native standalone bar
may own one `AppBarSearch` item with its existing results root and event
contract. The same bar configuration identifies its final item as Search
when this child is present. `tabIntent` remains the ordinary selection event.
The opt-in `tabChrome` event carries one little-endian float64, measured in
logical points. A nonnegative value is the top boundary of the content
guide for the regular iPad strip. The value -1 reports compact bottom
placement. The host measures the chrome after UIKit layout; Dart Scaffold
reserves it in its existing measured slots.
The existing `contentScrollView` designation may identify one outer
vertical scroll in the associated detached results root. The iOS results
controller owns that scroll's chrome inset adjustment.

The optional `natively_ios_navigation_bar_options_version` and
`natively_android_navigation_bar_options_version` symbols advertise the
metadata understood by the host. Version 1 appends a JSON object to the
existing configuration after the optional paired Search ID. Standalone
Android uses the same object in its existing NATM v27 configuration.
Skippable values preserve the legacy shape on older hosts.

The object has integer `version: 1` and at least one supported option.
Paired `enabled` is an exact-length array of JSON booleans. Paired `rtl`
is a JSON boolean. Android `labels` is `alwaysShow`, `alwaysHide` or
`onlyShowSelected`. Android `tooltips` is an exact-length array of strings
or null. Android `backgroundColor` and `indicatorColor` are unsigned
32-bit ARGB integers. Android `elevation` is a nonnegative finite logical
number. Readers reject extra fields, unknown versions, unsupported
platform/mode combinations and incorrect value types. Omitting the object
or a field restores its corresponding native default.

`badges` is an exact-length array of JSON strings or null. Empty strings
project native dots. The optional UIKit Search marker remains separate from
this per-item array.

iOS paired metadata version 2 accepts the version 1 fields and requires at
least one of `iosMode` or `iosMinimizeBehavior`. `iosMode` is one of
`automatic`, `tabBar` or `tabSidebar`. `iosMinimizeBehavior` is one
of `automatic`, `never`, `onScrollDown` or `onScrollUp`. Project
these strings only where the matching UIKit API is available. Omitted
settings use the controller default. Applications without an applicable
iOS option retain the version 1 schema. The iOS host accepts both schemas
for paired tabs. The independent UIKit bar retains version 1 here.

Android capability 2 admits Android metadata version 2 for either bar
mode. Version 2 requires one nonempty `androidAppearance` object and
accepts the existing Android version 1 fields. Its only keys are
`indicatorShape`, `ripple`, `activeLabel`, `inactiveLabel`,
`labelTint`, `iconTint`, `iconSize`, and `shadowColor`.
`indicatorShape` is the string `stadium` or four finite nonnegative
logical radii in physical top-left, top-right, bottom-right, bottom-left
order. Dart resolves optional RTL mirroring before encoding. `ripple` has eight
nullable ARGB integers in selected pressed, focused, hovered, idle
order followed by the same four ordinary values. `labelTint` and
`iconTint` have three nullable ARGB integers in disabled, selected,
ordinary order. Each state tuple requires at least one color. Null slots
inherit the corresponding native state color. Pressed takes precedence
over focused, then hovered. The label roles are `small`, `medium`
and `large`, using the pinned MDC Material3 LabelSmall, LabelMedium
or LabelLarge text appearance resources. `iconSize` is positive and
finite and must round to a pixel size in 1 through the Android MeasureSpec
size limit.
`shadowColor` is an unsigned 32-bit ARGB integer. API levels below 28
retain the native elevation shadow color. Reject explicit JSON nulls
outside state tuples, unsupported fields, wrong types, and radii that
overflow a native float after scaling before applying any change.
Omission clears overrides on the retained control. An Android host
advertising capability 1 receives its existing version 1 options only.

Android capability 3 adds metadata version 3 in both bar modes.
It uses the version 2 shape with at least one additional
`androidAppearance` key from `indicatorWidth`, `indicatorHeight`,
`indicatorHorizontalMargin`, `itemPaddingTop`, `itemPaddingBottom`
and `labelMaxLines`. The first five are nonnegative finite logical
lengths. The host rounds once using display density and rejects any
result outside the Android measured-size mask (0 to 0x00ffffff pixels).
`labelMaxLines` is a positive signed 32-bit integer. Explicit null,
a fractional line count, a negative length and expanded-indicator
sentinels are invalid. The same validation applies to a temporary
native measurement control and the retained display. Omission resets
each property to the matching stock theme value. Metadata versions 1
and 2 keep their exact previous fields. Version 2 is used when the
geometry fields are omitted and for otherwise applicable styling on a
capability 2 host. Capability 1 keeps its previous version 1 payload.

The optional UIKit export `natively_ios_navigation_bar_badge_appearance_version`
at 1 admits an explicit, independently negotiated badge style in both
bar modes. There is no change to NATM/NATR or the existing runtime-
and idiom-specific iOS navigation tier export. When at least one
explicit badge color is present, metadata version 15 adds a nonempty
`iosBadgeAppearance` object. Its only keys are `backgroundColor` and
`foregroundColor`, each an unsigned 32-bit ARGB integer. Reject JSON
null, booleans, non-integral values, overflow, extra keys, an empty
object, version 15 without the object, and the object in earlier
metadata versions.

The v15 envelope accepts the same constituent policies from older
metadata versions after the existing individual checks for each.
For an accessory-bearing v15 envelope on an applicable iOS 18 host,
retain the existing v13 underlap. The badge opt-in does not raise any
other capability tier, including v14 iPad customization. Missing
export, absence and both colors null retain the exact previous
outgoing metadata. Native code uses the explicit values only on the
presented `UITabBarItem` backing and restores each independent
default on clearing. The automatic standalone iPhone controller can use
the same paint on iOS 27 and later when UIKit presents the authored pane
items. `UITab` remains the source of the badge value on that controller.

On iPadOS 27 and later, iOS capability 14 admits version 14 for a
standalone or paired tab with explicit `iosMode: "tabSidebar"`.
Version 14 requires `iosCustomization`, with `id` (a nonblank
app-scoped string), `destinations` (one tuple per ordinary authored
destination), and optional `reorderGroup` (true for the existing paired
group). Each tuple contains nonblank unique ID, placement name, hide
permission and hidden default. Placements are `automatic`, `fixed`,
`movable` and `optional`. IDs cannot be the system Search identifier.
An enabled fixed item is required. Fixed items cannot be hidden, and
a hidden default requires hide permission. Count excludes the real
Search association. Reject unknown fields, wrong values, or a change
in the customization declaration on an already configured node.
Version 14 retains the valid existing options for its bar mode and
runtime. Existing option payloads and metrics keep their bytes.

On iPadOS 27 and later, iOS navigation options capability 16 admits
two additional ordinary tab placements, `pinned` and `sidebarOnly`,
in the existing `iosCustomization.destinations` tuples. Pinned and
fixed entries cannot hide. On a paired group, optional
`iosCustomization.sectionVisibility` contains one
`[allowsHiding, hiddenByDefault]` Boolean tuple per existing
`iosSidebarGroup.sections` entry in authored order. The first tuple
is `[false,false]`, a hidden default requires hide permission, and
at least one tuple requests hide permission. The policy is part of
the mounted immutable customization declaration. Reject it on a
standalone bar, on an ordinary paired bar, on an ineligible runtime
or idiom, or if any tuple or count is invalid.

Metadata version 16 requires at least one new placement or nondefault
section policy. It also accepts `iosBadgeAppearance` when independently
negotiated. The reader validates each additional policy, including
badge shape and existing tab/sidebar eligibility, before configuring
the controller. Without a version 16 policy, version 14 and the
independently negotiated version 15 retain their exact previous bytes.
On a tier 14 host, encode the two new placements as `automatic` and
omit section visibility. Other idioms and earlier runtimes keep their
ordinary fallback. The runtime export reports 16 only for the eligible
iPad idiom. This does not set or imply the independent badge capability.

With iOS navigation bar options capability version 3, standalone
`navigationBar` accepts metadata version 3 on iOS 26+. It requires
`iosMinimizeBehavior` using the same four values as the paired policy
and optionally accepts `iosPrimaryScroll` as a positive canonical
scroll node ID. Optional version 1 `badges` keeps its existing meaning.
The host requires that a referenced outer scroll belongs to the same
route as the footer. The reference supplies an observation only.
Measurement may omit the scroll ID. Paired metadata stays at version 2.
Standalone bars without an applicable policy keep the version 1 shape.

With capability version 4, iOS 26+ standalone metadata version 4
requires `iosMode`, accepts the version 3 minimization, scroll and
badge fields, and registers `tabObstruction` on the bar. An observation
ID requires a minimization policy. `tabObstruction` replaces that bar's
`tabChrome` event. Its 36-byte payload is uint8 version 1, uint8
presentation (0 compact reset, 1 regular), uint16 reserved zero, and
four little-endian float64 distances (physical left, top, right, bottom).
Units are route-local logical UIKit points with no display scaling.
The host converts the Scaffold's native scope and content guide into
the same route coordinate space and intersects them before subtraction.
All distances are finite and nonnegative. Reset has four zero distances.
Validate viewport-dependent sums against the current geometry as it is
laid out. Transient unavailable or incompatible geometry cannot lock
the last regular obstruction in place. Existing consumers and older
hosts retain their existing event and payload.

With iOS navigation bar options capability version 5, paired metadata
version 5 accepts the version 2 fields and requires
`iosProminentDestinationIndex`, a zero-based integer index into the
existing destination rows. Reject booleans, negative or out-of-range
values, and the final row when the Search node marker is present. Version
5 is valid only on iOS 27 and later. The field maps to the selected
destination's native tab identifier for presentation. Earlier iOS and
Android omit the field. Clearing the declaration omits the field and
returns to the version 1 or 2 shape, or omits the options object when
empty. The host restores UIKit's default prominence on the existing
controller.

With capability version 6, standalone metadata version 6 on iOS 27
and later requires `iosProminentDestinationIndex` with the same integer
and range rules. It accepts the optional `badges`, `iosMode`,
`iosMinimizeBehavior` and `iosPrimaryScroll` fields. A scroll reference
requires a minimization policy. Validate Search exclusion against the
final mutation graph because the Search editor is a separate child of
the standalone bar. Measurement validates the numeric declaration and
does not have a Search child. With mode present, register `tabObstruction`
exactly as in version 4. Without mode, use the existing `tabChrome`
event for the route-local controller. Clearing prominence restores
the version 3 or 4 shape if their policies still apply, or the existing
legacy shape. Detached Search retains its own controller contract.

With capability version 7, paired metadata version 7 on iOS 26 and
later requires the JSON boolean `iosAutomaticallyActivatesSearch: false`
and the separate paired Search node marker. It accepts the version 2
fields and, on iOS 27 and later, the version 5 prominence field. Reject
other value types, `true` in this version, and declarations without the
Search attachment. Dart omits the field for default/true and on earlier
iOS and Android. The host restores automatic Search activation when the
field is absent. Version 7 does not change the standalone schema.

With capability version 8, paired metadata version 8 on iOS 26 and
later requires `iosBottomAccessoryRoot`, a positive canonical UIView
root ID. It accepts the version 2, 5 and 7 fields with their existing
limits. The accessory root must be detached in the mutation tree and
owned by this shell alone, distinct from branch and route roots. Clearing
the declaration removes the accessory association and restores the
previous metadata shape. Version 8 is specific to iOS 26 and later.

The paired shell registers `tabAccessoryViewport` while declared.
Its payload starts with uint8 placement (1 regular, 2 inline), then a
little-endian uint64 accessory root ID, then the existing Root native
environment encoding for the allocated content bounds. The ID must
match the currently associated root. Width and height must be positive
and finite. No measured payload is emitted for a hidden or unallocated
host. Native clips the mounted root to the allocated content rectangle.
Layout and event processing use the existing native registry and
canonical mutation path.

With capability 10, a standalone `navigationBar` native property may
include `iosBottomAccessoryRoot` and metadata version 10 on iOS 26 or
later. The canonical root obeys the same detached registry and exclusive
ownership rules as the paired root. It is distinct from detached Search
results. Intrinsic requests omit this association and measure base tab
chrome only. Hosts below capability 10 receive the existing ordinary
payload.

Standalone reuses `tabAccessoryViewport`. Set the high bit of the
placement byte for this form. After the existing little-endian root ID,
insert a finite non-negative little-endian float64 for resting bottom
clearance before the native environment bytes. Inline reports zero for
this field. The standalone projection keeps the last regular clearance
through inline or hidden placement. Search allocations use the same
event. A regular Search allocation carries the last ordinary resting
clearance and includes the current native accessory environment.
Paired payloads retain their shape.

With capability 11 on iOS 27 and later, standalone `navigationBar` metadata
version 11 can add `iosHostedPrimaryScroll: true` to `.onScrollDown` with the
existing positive `iosPrimaryScroll` node ID and default controller mode.
The same ID identifies the observation and the only possible hosted scroll.
Intrinsic measurement omits both associations. Older hosts and earlier
runtimes keep the existing sibling observation payload.

The standalone bar registers `tabHostedScroll`. Its entire payload is one
little-endian uint64. A positive ID reports physical placement of the canonical
scroll in the published ordinary pane. Zero reports release. The main-thread
callback samples the current placement when delivered and invokes Dart through
the isolate-local FFI event bridge synchronously. If release and replacement
both occur before delivery, the callback reports the replacement. A retired or
staged bar cannot emit. Dart withdraws the extra sibling padding only for the
current matching scroll ID.

With capability version 9, paired metadata version 9 on iOS 27 and later
requires `iosSidebarGroup` and `iosMode: "tabSidebar"`. Its exact keys are
`destinationIndex`, `sections` and `selectedSection`. The destination is
an ordinary index in the existing branch array. The ordered section
array contains 2 to 256 records of three strings, in path ID, title and
SF Symbol order. IDs are distinct absolute paths. The nullable committed
section is an in-range index when supplied. The first record identifies
the branch landing page. A mounted shell retains the destination and
section identities and order. The native host validates the metadata
before applying it. Prior fields can coexist under their existing rules.

Only a paired shell registers `tabSectionIntent`. Its payload is exactly
two uint8 values in destination-index and section-index order. The
ordinary `tabIntent` remains unchanged. Native sends section intent only
for its current iPad group, including after a window trait change. Dart
dispatches to the existing branch Router and returns the committed
section through the configuration. No group metadata is sent to Android,
earlier iOS or hosts without capability 9. An iPhone with capability 9
accepts the metadata and keeps the flat tab controller.

With capability 12, on iOS 15–18, the paired or standalone bottom-bar
association uses metadata version 12 and the existing
`iosBottomAccessoryRoot` field and detached root validation. The
standalone bar has a dedicated UIView parent with the bar as its sole
logical child. Both forms report regular allocation in the existing
`tabAccessoryViewport` payload. For legacy standalone, the clearance
field is the extra accessory height above the base tab bar. Dart adds it
once through the footer container. The paired legacy root viewport ends
at the measured accessory top when visible. Clearing the association
releases the native wrapper before the registered content root.
The legacy form is rejected on modern iOS or Android. The v8/v10/v11
modern metadata, measurement requests and event packets are unchanged.

On iOS 18.x, capability 13 admits metadata version 13 on standalone and
paired bottom-bar associations. The root field and standalone allocation
event use the version-12 encoding. The `LegacyAccessoryFooter` native
container has the bar as its sole logical child. Its own empty bounds
do not claim hits. The bar's 64-point accessory host accepts hits on
content descendants, paints without a carrier background or clip and
reports 64 incremental points in the existing clearance field. Direct
Scaffold admits overlap for one eligible primary scroll and uses that
incremental value once. A declaration serialized as version 12 keeps
its 52-point mapping even on the new host. No intrinsic query includes
the association.

On paired version 13, `tabViewport` has exactly 209 bytes. It starts
with the selected uint8 index with bit 7 set, the current accessory
root as little-endian uint64, and the finite, nonnegative incremental
clearance as little-endian float64. The last 192 bytes remain the
ordinary NENV root environment. A zero clearance reports that this
association has no visible bottom slot. It is valid only for the current
root and selected index of a negotiated paired version-13 association.
Validate those conditions before acknowledging presentation attachment
or arming the existing geometry-committed readiness callback. The host
samples the current selected pane and accessory when its scheduled
callback runs, and discards detached, retired and superseded associations.
Older hosts, modern iOS, version 12 and omitted associations retain the
193-byte index and NENV packet exactly.

### Configured modal sheet extension — 19 November 2026

Legacy prepare action 1 and kind-only 33-byte descriptors are unchanged.
Configured preparation uses **action 8** with the same identity/edit structure.
Every incoming descriptor in that action appends `u32 optionByteLength` followed
by exactly that many bytes (maximum 16384). The complete packet is decoded and
validated before mutation application; native navigation then receives the
existing canonical prepare action 1. Old hosts reject action 8 atomically.

An option payload starts with `u16 iosMask`, followed by present fields in bit
order, then `u16 androidMask` and present Android fields in bit order. All integers
and float64 values are little-endian. Booleans are strict u8 0/1. Strings are
`u16 UTF8ByteLength + UTF8Bytes`, requiring valid UTF-8. Unknown bits, trailing or
truncated data, invalid numeric values, non-sheet options and conflicting settings
are errors. An empty payload value is four zero bytes, not a zero-length blob.

| iOS bit | Value |
| --- | --- |
| 0 | Detents: u8 count (1–32); each has string identifier, u8 kind, and float64 value only for tags 2 and 3. Kinds: medium=0, large=1, fixed points=2, maximum fraction=3, content=4. |
| 1 | Initial selected identifier string; must resolve to an enabled detent (default list is large). |
| 2 | Grabber boolean |
| 3 | Scrolling expands at edge boolean |
| 4 | Compact-height edge attachment boolean |
| 5 | Edge-attached width follows preferred content size boolean |
| 6 | Preferred content width float64 |
| 7 | Preferred corner radius float64 |
| 8 | Page sizing boolean |
| 9 | User dismissal boolean |

| Android bit | Value |
| --- | --- |
| 0 | Initial state u8: collapsed=0, expanded=1, halfExpanded=2 |
| 1 | Fit-to-content boolean |
| 2 | Peek logical height float64; -1 is native auto |
| 3 | Half-expanded ratio float64, representable inside (0,1) as native float |
| 4 | Expanded logical offset float64 |
| 5 | Maximum logical width float64 |
| 6 | Maximum logical height float64 |
| 7 | Draggable boolean |
| 8 | Draggable on nested scroll boolean |
| 9 | Skip collapsed boolean |
| 10 | User dismissal boolean (dialog cancellation + behavior hideability) |
| 11 | Outside dismissal boolean |
| 12 | Native drag handle boolean |
| 13 | Accessibility pane title string |
| 14 | Android resting positions; see below. |

Detent identifiers are unique, nonempty and at most 128 UTF-16 code units; system
identifiers match their kind, and custom identifiers cannot reuse them. Custom
heights/fractions are finite positive values, fractions at most 1. The list admits
ordered system detents, content alone or followed by large, or one ascending
custom numeric family optionally ending in large. The content detent has
identifier `content`. Preferred width is positive and corner radius is
nonnegative. Android peek and offset are nonnegative except for automatic
peek. Maximum sizes are positive, and all values are finite.
Native pixel representability is checked at actual Android density before applying
the batch. Half selection/ratio/offset require explicit fit-to-content=false.
Nondismissible sheets reject outside=true and skipCollapsed=true. Pane titles are
non-whitespace, at most 256 UTF-16 code units. Both hosts validate both platform
sections; only the owning platform applies its fields.

Configured **settled events use version 3, event kind 4**. Their existing identity,
outcome, revision, error and projection count are unchanged; each projection
descriptor appends the same length-framed option payload. Other event kinds cannot
use version 3. Unconfigured settlements remain version 1; version-2 sheet metrics
are unchanged. This records immutable creation identity, not current native height
or selection. Native interaction never rewrites or replays these initial options.

### Platform sheet positions

Android mask bit 14 adds an Android stop-list field after all lower bits.
It may appear with all iOS options, including detent tag 4. Both hosts
validate the complete record. Each host applies only its own fields.

| Field | Encoding |
| --- | --- |
| Stop count | u8, 1–3 |
| Initial selection | u8, 0 for the first authored stop, otherwise one-based index |
| Stops | Count records of u8 tag plus float64 for a numeric tag |

Android tags are content 0, full 1, height 2 and fraction 3. Numeric values
are finite and positive. The canonical value for fraction one uses the full
tag. Bits 0, 1, 2, 3, 4, 6 and 9 conflict with bit 14. iOS tag 4 and
Android bit 14 reuse the version-2 route layout offer for content sizing.
The prepare opcode and settled event version stay the same. With both new
fields absent, existing payloads are byte-for-byte unchanged.

The optional `natively_{ios,android}_platform_sheet_options_version()` export
reports 0 when absent, 1 for Android stops or for iOS with the native-large
content fallback, and 2 for iOS with content fitting. An older host rejects
a new field for its own platform before preparation. If only the inactive
platform supplied a new field, its option object is omitted from the older
native projection. Preparation and settlement check the same projection.
Authored route identity retains both options in Dart.

## Experimental semantic native palette (ADR-0054)

The optional `natively_{ios,android}_native_theme_abi_version()` export returns 1
for the semantic-palette/selected-destination descriptor protocol; absent is 0.
The existing measurement context carries `nativeThemeVersion`. No mutation
opcode, native measurement payload or layout ownership changes.

`nativeTheme` is an optional SET_PROPERTY string on configured buttons, hosted
items, AppBar, NavigationBar and NavigationShell. Canonical JSON is
`[1, brightness, accentOrNull, rolesOrNull, resolvedSurface?]`, with 0 dark/1 light,
unsigned 32-bit ARGB colors, and exactly the 46 current role names listed in
ADR-0054/the theme plan when roles are supplied. The optional surface is the
legacy backgroundColor before scheme.surface; omission uses the native surface.
Booleans, fractions, unknown/missing role keys, invalid versions and out-of-range
colors are rejected before effects. Null removes the palette; remaining explicit
component overrides remain authoritative. Deprecated role aliases stay in Dart.
Paint values do not belong to intrinsic measurement keys. Native state/selection
ownership is unchanged. Capability availability is not a declaration that the
broader in-progress theme consumer/acceptance matrix is complete.

### Explicit UIKit tab bar paint

The optional `uint32_t natively_ios_navigation_bar_appearance_version(void)`
returns 1 for the scoped iOS 18 mapping. Dart also requires the established
iOS 18 base navigation options tier 13. Absence, an unknown capability,
or an empty/inapplicable declaration retains the old options envelope.

Metadata version 17 has one new `iosBarAppearance` object, containing one
or both of `standard` and `scrollEdge`. Each supplied value is a nonempty
object containing `backgroundColor`, `separatorColor` or both. Colors are
unsigned 32-bit ARGB integers. Reject Booleans, fractions, null values,
extra keys, an empty object and incompatible versions before application.
Dart omits `scrollEdge` for an independent standalone bar. The standalone
decoder rejects that key. UIKit controls edge eligibility for paired bars.
Retain the existing iOS 18 validation for other constituents, including
the independently negotiated `iosBadgeAppearance` and the version-13
legacy accessory association. No other capability tier advances.
Measurement parses the same configuration and owns no paint.

### Android expanded indicator

Android options capability and metadata version 4 admit three keys inside
the existing `androidAppearance` object. Version 4 requires one or more
of these keys. `expandedIndicatorWidth` accepts a finite nonnegative
logical number, `matchAvailable` or `wrapContent`.
`expandedIndicatorHeight` and `expandedIndicatorHorizontalMargin` accept
finite nonnegative logical numbers. Convert each numeric length once
using view density and the existing maximum converted size of 0x00ffffff.
Reject wrong JSON types including Booleans, negative values and unknown
width mode strings before application. Map the two strings to MDC -1 and
-2 only on its expanded width setter. Missing keys restore the
corresponding stock getter value. All old versions keep their schemas.
When the declaration has no expanded values or the host lacks capability
4, encode only the applicable existing style fields at their existing
versions.

### Android NavigationBar appearance capability 5

Both standalone and paired version 5 metadata add four keys to the existing
JSON `androidAppearance` object. `activeIndicatorEnabled` and
`labelFontScalingEnabled` require JSON booleans. `activeIndicatorLabelPadding`
and `iconLabelHorizontalSpacing` require finite nonnegative numeric logical
lengths. The native decoder rounds these lengths to pixels using the current
density and rejects results above `0x00ffffff`. Explicit false and zero remain
distinct from absent. Null, wrong types, unknown keys and version 5 packets
without at least one new key reject before mutation. Version 5 may carry
earlier known appearance keys. Versions 1–4 retain their existing admission
rules and reject version 5 keys. Dart omits version 5 fields on earlier hosts
and emits the version selected by the remaining fields, exactly as before.
The native retained bar resolves missing values through the stock Material
style, independently for each field.

### Standalone iOS persistent Search capability

The optional `natively_ios_standalone_persistent_search_version` export
returns 1 on supported iOS 26 and later hosts. Missing, zero, or unknown
results preserve the earlier projection. Dart also requires the standalone
detached Search capability and a final authored Search destination.
The value is independent of the navigation options tier, accessory,
customization and badge capabilities.

A standalone navigation options object with the eligible explicit false
uses version 18 and the key `iosAutomaticallyActivatesSearch`, whose value
must be the JSON boolean false. Other constituent keys retain their
existing platform gates. Version 18 without the key, the key in any
earlier standalone version, true, numbers and unsupported runtime versions
reject. The measurement form can precede Search child publication. An
editor can open only through the current associated Search child in the
selected browse tab. Other standalone packets and paired packets retain
their existing versions and byte layouts. For explicit false on an older
host the standalone destination is an ordinary app tab, with no detached
Search child or version-18 entry.

### Passive navigation destination artwork

The optional `natively_{ios,android}_navigation_artwork_version()`
export returns 1 for the following independent association. Missing or
unknown values advertise no support and do not change the existing
navigation tiers or measurement request.

On a NavigationBar or NavigationShell, `navigationArtwork` accepts null
or a string encoding `[1, [[authoredIndex, sourceRootId], ...]]`. Omission
and null mean no artwork. At most five pairs are allowed. The zero-based
indices are strictly increasing and within the existing configured
destinations. Source identifiers are distinct positive integers in the
node ID domain. On the detached source UIView, the same property is
boolean true to declare its paint-only role. The source must be passive,
with one live owning bar, distinct from any pane, accessory, search,
navigation, or application content root. Validate the association and
descendants against the prospective tree before mutating the platform.
Native Search is system-owned and has no source association.

The existing tab descriptor carries a measurement glyph where the
associated composition needs one. The association is consumed once the
batch has committed the source's paint and geometry. On clear the bar
restores its descriptor glyph. Built-in Image publishes via its existing
source token and leaf; raw decoration image completion refreshes only a
still-owned source after paint. The native registry owns source lifetime
through existing batch and retirement paths. The association adds no
opcodes, platform views, per-frame transport or native selection events.
See [ADR-0061](adr/0061-passive-navigation-destination-artwork.md).

### NavigationBar theme badge appearance

Android navigation options capability 6 allows a top-level
`androidBadgeAppearance` object in both existing bar descriptors. The
object is required at version 6 and forbidden at versions 1–5. It has at
least one of `backgroundColor` and `foregroundColor`, each an integral
unsigned ARGB32 value. Null, empty and unknown entries are invalid.
`androidAppearance` is optional at version 6. When present it retains the
allowed fields from versions 2–5. Previously valid packets retain their
validation rules. An older host receives no badge-paint object and
retains its existing version.

UIKit component theme values resolve into the existing iOS badge and
bar appearance packets with unchanged native backing and capability
checks. See [ADR-0060](adr/0060-navigation-bar-application-theme.md).

### iOS system bar item menus

AppBar button capability 3 admits MenuAnchor on an iOS system AppBarIconButton.
The menu capability and descriptor versions are unchanged. A composed toolbar
trigger declares an exclusive passive UIView artwork source through the existing
navigationArtwork association at index zero. Its buttonArtworkProfile integer
is the existing IconButton profile (1 through 4), used for matching composed
glyph fitting. Both properties clear when the trigger returns to a single
glyph. An unnegotiated host does not receive this association. Native menu
selection and lifecycle use the existing MenuActiveMutation and owner/token
events. AppBar button capability 4 supplies `UIBarButtonItem.menu` on iOS
17.4+. The same menu descriptor and selection token carry row semantics.
Dart sends no imperative requests for this trigger, and UIKit emits no root
lifecycle event. The export still reports 3 on iOS 16–17.3. Updated Dart
accepts capabilities 3 and 4, and should ship alongside a capability 4 host.

### Ordinary lazy list standalone scroll indicator (ADR-0069)

On iOS 26 and later, `natively_ios_ordinary_scroll_indicator_abi_version()`
returns 1. A negotiated `UIScrollView` accepts `scrollIndicatorBottomInset`
as a finite nonnegative double in points. It affects only
`verticalScrollIndicatorInsets.bottom`. Clearing restores zero.
Unrecognized or absent capabilities receive no property.

### Grouped ListView standalone scroll indicator (ADR-0069)

`natively_ios_grouped_list_scroll_indicator_abi_version()` reports 1 on
iOS 26 and later and 0 otherwise, independently of ListTile and the grouped
AppBar capability. Only a negotiated `NativeGroupedList` accepts
`groupedListIndicatorBottomInset`. The value is a finite nonnegative
double in logical points above the system bottom inset. Null, omitted
initially, or zero restores the native zero override on that edge. UIKit
keeps automatic adjustment and all other edges. The property carries the
measured footer supplement only, independently of authored content
padding. The host uses the existing property mutation. Earlier hosts
receive no new property.

### Grouped ListView standard AppBar top association (ADR-0069)

`natively_ios_grouped_list_app_bar_abi_version()` reports 1 on iOS 26
and later and 0 otherwise. This independent capability does not change
UIKit ListTile version negotiation. With capability 1, the existing
Boolean/null `contentScrollView` property accepts `NativeGroupedList`.
True nominates the active table to the existing ordinary page's standard
managed AppBar through the existing validated route owner. False/null
clears it. The grouped table does not nominate a bottom edge, and the
existing `groupedListAutomaticInsets` and padding properties keep their
own meanings. Older hosts never receive this property on grouped tables.

### Grouped ListView automatic system insets (ADR-0069)

UIKit ListTile capability 9 includes capability 8. The ordinary property
mutation `groupedListAutomaticInsets` accepts a Boolean or null only on
`NativeGroupedList`. True selects UIKit's `.always` system inset adjustment.
False and null restore `.never`. Dart emits the property only for the
negotiated direct standalone grouped viewport on iOS 26 or later.
The existing vertical content-padding properties still carry authored
padding and any residual footer supplement. The existing NATM 30 fit is
unchanged and accepts capability 9. The host enables automatic adjustment on
a retained table before applying that batch's viewport expansion. UIKit then
adjusts from the prior safe area as the navigation chrome settles. A clear,
mixed policy writes, or retirement uses the ordinary mutation order. There is
no new row envelope, event, scroll command or tab association.

### Live ListTile child slots (ADR-0069)

Row descriptor version 5 is the existing prefix of thirteen fields with
its version set to 5, followed by nullable leading dimensions, nullable
trailing dimensions, and a nullable version 4 style array. At least one
dimensions pair is present. A pair is `[width, height]` with two finite
nonnegative numbers at most 65535. A live leading child is mutually
exclusive with a projected leading icon. A live trailing child is
mutually exclusive with a projected trailing icon, label and action.
Section label records remain at version 2. The same v5 row record is used
for ListTile's existing NATM 30 fit and displayed configuration.

The host accepts v5 after negotiation of Android ListTile capability 7
or UIKit ListTile capability 8. Ordinary row descendants are mounted
through canonical direct UIView anchors. An anchor carries the integer
`listTileChildSlot` (0 leading, 1 trailing). The role is unique within
the row, is present exactly where the row declares live dimensions, and
the child's geometry is committed with the descriptor. Host operations
preserve the relationship through retained child geometry updates.

On an iOS NativeGroupedList use the separate integer
`groupedListRowSlot` on the direct UIView anchor, encoded as
`stableRowID * 2 + side` (0 leading, 1 trailing). The anchor must bind
to a declared live side of the same table's committed row ID. Old
grouped envelopes and the supplementary band properties are independent.
A native cell must never keep an anchor when its row binding changes.

In the UIKit grouped envelope, a non-null dimensions pair is [0, 0] and
declares a slot that the table can request. Its actual geometry comes
from the canonical group's acknowledged slot frame. A request uses
`groupedListDemand` with byte 0 set to 1, byte 1 set to 0, a little-endian
uint16 count (0–96), then that number of sorted unique little-endian
uint32 stable row IDs. It replaces the prior demand. The host coalesces
requests outside rendering callbacks. It includes visible rows, nearby
rows, any pending programmatic destination, and the current focused
anchor. The actual layout, attachment and target offset wait for the
acknowledged shadow-validated row anchors.

### Projected ListTile icon color (ADR-0069)

UIKit capability 11 and Android capability 8 add an optional final
unsigned 32-bit ARGB integer to their existing projected decorative
ListTile icon tuples. UIKit accepts `[1, sfSymbol, argb]`. Android accepts
`[2, selector, codePoint, mirror, argb]`. Omission keeps the original
resource tuple and native tint. Null, Boolean, fractional and out-of-range
values are invalid. A projected actionable trailing accessory cannot carry
this field. A themed trailing IconButton instead uses the existing live
slot on hosts that support it. Both grouped and ordinary descriptors and
NATM 30 use the same resource encoding. All row, fit, and event envelopes
retain their existing versions.

### Lossless color capability (ADR-0078)

`natively_ios_color_abi_version()` and
`natively_android_color_abi_version()` admit the extended property/run
records (iOS version1; Android version2 also admits Android source records). The overall mutation ABI and legacy COLOR/ATTRIBUTED_TEXT framing do
not change. Embedded paint descriptions reuse the same canonical color data;
`nativeTheme` schema 2 admits it, while schema 1 retains legacy scalar rules.

The original UIKit bounded snapshot entry is
`int32_t natively_ios_resolve_color(uint64_t node_id, const uint8_t* record,
uint32_t length, double* out_rgba, uint32_t* out_space)`. It executes on the UI
thread, validates a registered view and all input, writes four caller-owned
doubles in a/r/g/b order plus the space index, and retains no pointers. Android
capability1 evaluates UIKit-only authored fallbacks in Dart. Capability2 adds
the equivalent native snapshot entry for Android sources. Missing optional capabilities never make layout query FFI.
Older hosts receive converted sRGB numeric values; unsupported paired iOS
semantic requests are diagnosed before native mutation. See ADR-0078 for record
arities, role resolution, native setter conversion and local paint ownership.

#### Android-native color extension (capability 2)

Android color capability2 adds canonical color kinds 6 (OS role plus appearance),
7 (OS palette plus shade), and 8 (native theme attribute), each with a fallback.
No value tag, mutation opcode, navigation or measurement version changes.
`natively_android_resolve_color` now uses the same bounded signature and buffer
layout as the iOS snapshot entry above. It resolves the registered destination
view's actual native context and the default ColorStateList state on the main
thread. Dart selects other-platform fallbacks before capability negotiation;
UIKit capability1 therefore continues consuming its native selected fallbacks.
The earlier statement that Android needs no snapshot entry applies only to
capability1/UIKit-only source declarations.

Native resource availability includes minor SDK additions: public roles added
in Android37.2 use SDK_INT_FULL and actual resource presence; older runtimes
select the authored fallback. OS availability is not a paired-host error.

### Centered iOS widget dialogs

The existing configured floating dialog marker (kind 2, iOS mask 0, second
mask 0xa000, one canonical dismissal Boolean) is also consumed by
`natively_ios_floating_dialog_abi_version() == 1`. The iOS host supplies a
bounded two-axis offer separately from the measured viewport. The Dart
projection requires the target host symbol and never sends this marker to
a legacy sheet-only iOS host. Stock alerts continue to use 0x9000.
