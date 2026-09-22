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

The current mutation protocol version is `3`. The Dart runtime must reject incompatible host versions with a clear error. Native text measurement has its own independently versioned ABI and is currently at measurement ABI v2; both native hosts continue to accept legacy v1 plain-text requests.

## Canonical Binary Wire Protocol (ABI v3)

The production transport uses a contiguous, binary, deterministic, length-bounded, Little-Endian wire format.

### 1. Header Framing (16 bytes fixed)

```text
 0                   1                   2                   3
 0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
|                       Magic: 'NATV' (0x5654414E)              |
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
|                       ABI Version: 3                          |
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
|                       Mutation Count                          |
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
|                       Payload Byte Length                     |
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
```

- **Magic**: 4 bytes ASCII `'N', 'A', 'T', 'V'` (`0x5654414E` in Little-Endian `uint32`).
- **ABI Version**: `uint32_t` (currently `3`).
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

Native retains the dispatcher function pointer until `register_event_dispatcher(NULL)` or reset. `FfiEventBridge.close()` unregisters first, then closes the callable, and is idempotent. The Flutter Zero restart listener closes the bridge before discarding the Dart tree/engine and resetting the host. Host reset removes native views, hierarchy state, event targets/recognizers, the mounted-content relationship and the dispatcher pointer. The externally owned platform root view remains available for the next bootstrap.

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
