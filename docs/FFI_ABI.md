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

The first host interaction must allow version negotiation.

Conceptually:

```c
uint32_t natively_abi_version(void);
```

The Dart runtime must reject incompatible hosts with a clear error.

## Mutation entry point

Prefer a batched operation model.

Conceptually:

```c
int32_t natively_apply_mutations(
    const uint8_t* bytes,
    uint64_t length
);
```

The exact representation may evolve before ABI v1 freezes.

The semantic rule is stable:

> framework semantics are resolved before this function is called.

## Mutation model

Expected mutation categories:

```text
CREATE_NODE
DELETE_NODE
INSERT_CHILD
MOVE_CHILD
REMOVE_CHILD
SET_FRAME
SET_PROPERTY
REGISTER_EVENT
UNREGISTER_EVENT
BEGIN_TRANSACTION
END_TRANSACTION
```

Do not create widget-specific ABI functions such as:

```text
natively_layout_row(...)
natively_update_expanded(...)
```

Those are framework semantics and do not belong in the ABI.

## Node handles

Dart owns stable logical IDs.

Native hosts maintain a registry:

```text
NodeId -> native object
```

A handle must not be reused while the host could still reference the previous object.

## Property typing

Avoid unstructured JSON in the production ABI.

Prefer a compact typed wire representation with:

- opcode
- node ID
- property ID
- typed payload

String payloads should use an explicit encoding, normally UTF-8.

## Memory ownership

Every pointer crossing the ABI must have documented ownership.

For every API, specify:

- who allocates
- who may mutate
- how long the memory is valid
- who frees
- on which thread it may be freed

Never rely on "obvious" ownership.

## Temporary buffers

A native callback must not retain a pointer into temporary Dart memory beyond the documented call duration.

Likewise, Dart must not retain a pointer to stack or temporary native memory.

## Native to Dart events

Events fall into two classes.

### Synchronous UI-thread callback

Allowed only when:

- the Dart runtime is able to receive it on the correct thread
- reentrancy is defined
- payload lifetime covers the call

### Asynchronous event

The payload must have owned lifetime independent of the native caller's stack.

Use an event queue/runtime ingress mechanism designed for asynchronous delivery.

Do not pass temporary string pointers into asynchronous Dart callbacks.

## Reentrancy

Reentrant callbacks are dangerous and must be explicit.

Example:

```text
Dart commits button event registration
native click occurs later
native calls Dart event callback
Dart setState schedules framework work
```

The callback should not accidentally trigger a nested mutation commit unless the scheduler explicitly supports it.

## Threading

All native UI creation and mutation occurs on the platform UI thread.

The runtime adapter is responsible for satisfying this invariant.

If an event originates on a background thread, it must be marshalled safely before UI-facing work.

## Error handling

ABI functions return explicit status codes for transport/host failures.

Framework semantic errors should be detected before transport where possible.

Do not encode normal framework exceptions as native crashes.

## Development transport

Development mode consumes the same platform-neutral `MutationBatch`.

It may serialise mutations differently for tooling, but may not implement separate widget semantics.

## ABI testing

Required:

- ABI version test
- struct/opcode compatibility test
- malformed payload rejection
- unknown property rejection
- invalid handle rejection
- create/delete lifecycle
- string ownership tests
- asynchronous payload lifetime tests
- Android JNI attachment/thread tests
