# ADR-0002: Use a Small Stable C ABI for Native Interop

**Status:** Accepted

## Context

Natively needs low-overhead native communication while preserving a stable boundary across Dart, Swift/Objective-C, C/C++, JNI, Kotlin, and Java.

Direct dependence on language-specific ABIs would make compatibility fragile.

## Decision

The stable native boundary is a versioned C ABI consumed through Dart FFI.

iOS:

```text
Dart FFI -> C ABI -> Swift/Objective-C -> UIKit
```

Android:

```text
Dart FFI -> C ABI -> C/C++ -> JNI -> Kotlin/Java -> Android Views
```

The ABI carries platform-neutral mutations, measurements, events, and environment data.

## Consequences

- ABI can be tested independently
- Swift ABI details remain private to host implementation
- JNI remains contained behind the Android host
- explicit memory ownership is required
- binary schema/version discipline is required

## Reversal conditions

A new interop mechanism may replace or complement this only through a new ADR demonstrating better stability, performance, and maintainability.
