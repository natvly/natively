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

The current protocol version is `1`. The Dart runtime must reject incompatible host versions with a clear error.

## Canonical Binary Wire Protocol (ABI v1)

The production transport uses a contiguous, binary, deterministic, length-bounded, Little-Endian wire format.

### 1. Header Framing (16 bytes fixed)

```text
 0                   1                   2                   3
 0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
|                       Magic: 'NATV' (0x5654414E)              |
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
|                       ABI Version: 1                          |
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
|                       Mutation Count                          |
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
|                       Payload Byte Length                     |
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
```

- **Magic**: 4 bytes ASCII `'N', 'A', 'T', 'V'` (`0x5654414E` in Little-Endian `uint32`).
- **ABI Version**: `uint32_t` (currently `1`).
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
| `-13` | `NATIVELY_ERROR_INVALID_GEOMETRY` | Frame contains NaN, Inf, or negative dimensions |
| `-14` | `NATIVELY_ERROR_THREAD_VIOLATION` | Batch commit attempted off the iOS main thread |
| `-15` | `NATIVELY_ERROR_TRAILING_BYTES` | Buffer contains unparsed trailing bytes |
| `-16` | `NATIVELY_ERROR_MALFORMED_UTF8` | String payload is not valid UTF-8 |
| `-17` | `NATIVELY_ERROR_SELF_PARENTING` | Attempt to parent a node to itself |

## C ABI Entry Points

Exported native C interface for iOS:

```c
// Protocol negotiation
uint32_t natively_ios_abi_version(void);

// One-batch commit boundary
int32_t natively_ios_apply_mutations(
    const uint8_t* bytes,
    uint64_t length
);

// Event callback signature and dispatcher registration
typedef void (*NativelyEventCallback)(uint64_t nodeId, const char* eventType);
void natively_ios_register_event_dispatcher(NativelyEventCallback callback);

// Host lifecycle
void natively_ios_set_root_view(void* hostViewPtr);
void natively_ios_reset(void);

// Debug inspection / test instrumentation
void* natively_ios_get_view(uint64_t nodeId);
uint64_t natively_ios_view_count(void);
```

## Memory Ownership & Buffer Lifetime

- **Allocation**: Dart allocates contiguous native memory using `malloc`.
- **Validity**: Pointer is valid strictly for the duration of the synchronous `natively_ios_apply_mutations` call.
- **Consumption**: The native host decodes and validates all data synchronously on the main thread. It must NOT retain the raw pointer or buffer after `natively_ios_apply_mutations` returns.
- **Deallocation**: Dart synchronously deallocates the native buffer in a `finally` block immediately after `natively_ios_apply_mutations` returns.

## Two-Phase Native Batch Handling

To ensure atomic commit semantics without tree cloning:
1. **Phase A (Decode & Validate)**: The binary stream is decoded into validated native command structures. All preconditions (node existence, parent existence, child indices, view types, property types, geometry bounds) are checked. If ANY check fails, the batch is rejected with a typed error code.
2. **Phase B (Apply)**: Validated commands are executed against live UIKit objects. Because Phase A guaranteed validity, Phase B cannot encounter structural or reference failures, preventing halfway-applied native state.

## Threading Invariant

All UIKit object creation, hierarchy modification, property updates, and frame assignments occur strictly on the iOS main thread. `natively_ios_apply_mutations` validates that it is called on the main thread (`Thread.isMainThread` / `pthread_main_np() != 0`); violations immediately return `NATIVELY_ERROR_THREAD_VIOLATION`.

## Native to Dart Event Return Path

1. Host registers native event hooks (e.g. `UITapGestureRecognizer`).
2. Native gesture action invokes `NativelyEventCallback(nodeId, eventType)`.
3. Dart `FfiEventBridge` maps the C callback to `NativeEventDescriptor(nodeId, eventType)`.
4. Dispatches via `NativelyEngine.dispatchEvent(descriptor)`.
5. Dart application callback runs, mutates `State`, and schedules dirty framework work.
6. The native event stack unwinds completely.
7. Subsequent framework flush runs and generates an incremental `MutationBatch`.
8. Exactly one FFI commit call applies the incremental batch to the same live `UIView`.
