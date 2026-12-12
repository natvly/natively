# ADR-0008: Canonical Application Package and Composition Root (`package:natively`)

**Status:** Proposed (Approved in Pre-Phase-6 Implementation Plan)

## Context

Natively's architecture strictly separates layers per `ARCHITECTURE.md` and `docs/MODULE_BOUNDARIES.md`:
- Pure framework packages (`natively_framework`, `natively_layout`, `natively_widgets`) own declarative widget semantics, layout algorithms, and widget adapters. They must not depend on `natively_runtime` or `natively_ffi`.
- `natively_native_model` owns platform-neutral descriptors and mutation batches. It does not depend on FFI or platform hosts.
- `natively_engine` coordinates reconciliation, layout, diffing, and batch commits. It does not know about UIKit or Android Views.
- `natively_ffi` owns the C ABI wire protocol and FFI transport.
- `natively_runtime` owns the `RuntimeAdapter` substrate boundary and lifecycle coordination hooks. It must not depend on FFI transport or widget catalogues.

In Phase 4 (iOS) and Phase 5 (Android), sample applications wired these layers manually inside `main()`:
- loading `DynamicLibrary`
- querying thread contracts
- creating `NativelyFfiBindings`
- creating `FfiMutationConsumer`
- instantiating `NativelyEngine`
- wrapping widgets in `NativeControlRoot`
- attaching `LayoutOwner`
- setting `DelegateNativeTreeMaterializer`
- wiring `FfiEventBridge`
- instantiating `RuntimeSession`
- invoking initial flush, mounting content root, and installing restart/reassemble hooks.

This manual wiring leaked internal engine, FFI, and runtime mechanics to application authors.

To establish the canonical developer experience:
```dart
import 'package:natively/natively.dart';

void main() {
  runApp(const MyApp());
}
```
an explicit **composition root** is required to assemble the framework, runtime, engine, and FFI transport packages into a cohesive application lifecycle without compromising the isolation of any inner module.

## Decision

1. **New Package `packages/natively` (`package:natively`)**:
   Introduce `packages/natively` as the canonical application-facing package and top-level composition root.

2. **Allowed Dependencies**:
   `natively` is a top-level aggregation package permitted to depend on:
   - `natively_foundation`
   - `natively_geometry`
   - `natively_framework`
   - `natively_layout`
   - `natively_native_model`
   - `natively_widgets`
   - `natively_engine`
   - `natively_runtime`
   - `natively_ffi` (which strictly encapsulates `dart:ffi`)

3. **Forbidden Dependencies**:
   - Pure framework packages (`natively_framework`, `natively_layout`, `natively_widgets`, `natively_native_model`, `natively_engine`, `natively_ffi`, `natively_plugins`) MUST NOT depend on `natively`.
   - `natively_cli` MUST NOT depend on `natively`.

4. **Public Surface**:
   - `package:natively/natively.dart` is the primary application import.
   - It re-exports public framework and layout types: `Widget`, `StatelessWidget`, `StatefulWidget`, `State`, `BuildContext`, `Key`, `ValueKey`, `Size`, `Offset`, `Rect`, `EdgeInsets`, `Alignment`, `Text`, `Button`, `SizedBox`, `Padding`, `Align`, `Center`.
   - It exports the canonical entry point:
     ```dart
     void runApp(Widget app)
     ```

5. **Bootstrap and Lifecycle Responsibilities**:
   `runApp()` owns:
   - Target platform detection (`Platform.isIOS` or `Platform.isAndroid`); rejects unsupported platforms fail-closed.
   - Opening host dynamic libraries (`libnatively_android.so` on Android, process symbols on iOS).
   - Binding creation and ABI version negotiation against the current `nativelyWireAbiVersion`.
   - Platform UI thread verification (`isMainThread`).
   - Host readiness verification (`isHostReady`).
   - Host reset.
   - Engine and composition instantiation (`FfiMutationConsumer`, `LayoutOwner`, `NativelyEngine`, `DelegateNativeTreeMaterializer`, `FfiEventBridge`).
   - Root widget attachment (`NativeControlRoot(child: app)`).
   - RuntimeSession management with deferred/coalesced frame scheduling.
   - Initial layout pass, initial mutation flush, and content root mounting (`mountContentRoot`).
   - Idempotent repeated `runApp()` calls: updating the existing root element rather than duplicating engines or bridges.
   - Hot reload (`ext.flutter.reassemble`): reassembles the element tree, invalidates layout/diff, and commits mutations while preserving state and native identities.
   - Hot restart (`registerHotRestartListener`): unregisters callbacks, closes event bridge, disposes the element tree, resets engine, and resets host state, readying the process for a clean subsequent `main()` -> `runApp()`.

### Application configuration runs in the managed frame

Accepted on 2026-11-18 by the coordinating reviewer under the owner's
delegated approval. This amends the timing of root widget attachment,
initial application projection, and repeated `runApp`.

`runApp` synchronously checks caller and host admission and sets up the
runtime session. It submits the application to the existing ordinary frame
for configuration, build, layout and native commit. Repeated calls reuse
that session and root. The latest unconsumed configuration wins. A request
during configuration belongs to a following frame, and restart discards
pending work through the existing runtime generation check.

The initial Dart root can mount with inert content for session setup.
Only the first successful application projection commits and attaches the
native content root. A failed application frame preserves the committed
projection and never acknowledges readiness. Its owner reports the original
error and stack through the managed diagnostic boundary. Corrected input can
recover in the same live session. Failed native attachment is reported
separately and leaves readiness withheld until a later successful attempt.
Explicit caller and setup/admission errors continue to throw synchronously.
This uses the existing runtime scheduler, dirty queue, and native commit
owner. There is no preemptive application error interception.

## Consequences

### Handled framework errors

Accepted on 2026-11-18 by the coordinating reviewer under the owner's delegated
approval. This decision admits the handled-error observer in the
[reviewed contract](../tasks/framework_error_reporting_2026-11-18/HANDLED_ERROR_OBSERVER_PROPOSAL.md).

The canonical package exports `FrameworkErrorDetails` and
`setFrameworkErrorObserver`. Foundation prints one primary diagnostic and
delivers the original exception and stack to the registered observer. The
observer is configured per isolate and does not own application scheduling
or native session lifetime. Observer exceptions are contained as secondary diagnostics.
Caught framework failures are not sent to the Dart uncaught channel. Independent
application errors and synchronous failures intentionally thrown to callers
follow Dart's existing error handling. Navigation settlement and release
requirements are unaffected.

### Positive
- Developers write standard declarative Flutter-like entrypoints without knowledge of FFI or runtime session internals.
- Existing module boundaries remain strictly enforced: framework packages do not know about FFI, runtime packages do not know about widgets.
- One single composition root owns application initialization.
- Lifecycle transitions (bootstrap, reassembly, restart, shutdown) are encapsulated and tested deterministically.

### Negative / Costs
- Adds one new package (`packages/natively`) to the monorepo workspace.
- Requires maintenance of the top-level barrel file.

## Alternatives Considered

1. **Placing `runApp` in `natively_widgets`**:
   Rejected. `natively_widgets` cannot depend on `natively_runtime` or `natively_ffi` under `docs/MODULE_BOUNDARIES.md`. Forcing widgets to own FFI transport or runtime session setup would violate core module boundaries.

2. **Placing `runApp` in `natively_runtime`**:
   Rejected. `natively_runtime` cannot depend on `natively_widgets` or `natively_ffi`. It is an adapter for runtime lifecycle hooks, not the application composition root.

## Reversal Conditions

This ADR may be amended or superseded if Natively moves to a unified code generation model or adopts an alternative composition pattern formally approved in a future ADR.
