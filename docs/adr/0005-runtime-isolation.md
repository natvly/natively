# ADR-0005: Flutter Zero as the Initial Runtime and Tooling Substrate

**Status:** Accepted

## Context

Natively needs much more than a Dart UI framework.

A practical application framework also needs:

- Dart runtime integration
- debug/JIT execution
- release/AOT compilation
- application packaging
- iOS and Android build integration
- device launching
- VM service/debugging
- hot reload infrastructure
- hot restart infrastructure
- platform-thread/bootstrap integration

Reimplementing all of this would dramatically expand Natively's scope and distract from its core purpose: providing a Dart application framework that renders real native UI.

Flutter Zero is designed as a stripped-down Flutter runtime/tooling foundation that removes the normal rendering stack while retaining compatibility with Flutter's established tooling and Dart runtime infrastructure.

Natively should benefit from that substrate without allowing Flutter Zero internals to become part of Natively's framework architecture.

## Decision

Flutter Zero is Natively's **initial runtime, compilation, build, and development-tooling substrate**.

Conceptually:

```text
Natively
  |
  +-- Widget / Element / State
  +-- reconciliation
  +-- structural layout
  +-- native logical model
  +-- mutation engine
  +-- FFI/native host contracts
  |
  v
RuntimeAdapter
  |
  v
Flutter Zero
  |
  +-- Dart runtime integration
  +-- debug/JIT execution
  +-- release/AOT build pipeline
  +-- Flutter tool compatibility
  +-- VM service/debugging
  +-- device launching
  +-- hot reload infrastructure
  +-- hot restart infrastructure
  +-- platform build/bootstrap integration
```

Natively framework packages must not depend directly on Flutter Zero internals.

All runtime-specific behaviour must be contained behind `natively_runtime` and a narrow `RuntimeAdapter`.

## Compilation and builds

Natively should rely on the Flutter Zero/Flutter toolchain for application compilation and platform build orchestration wherever practical.

Natively should not create its own Dart compiler pipeline or duplicate the Flutter build system unless an approved future ADR demonstrates a compelling need.

A future command such as:

```text
natively run
natively build ios
natively build apk
```

should preferably orchestrate the existing substrate rather than replace it.

## Hot reload

Flutter Zero provides the underlying Dart/runtime/tooling mechanism.

Natively owns the framework reaction.

Semantic contract:

```text
Dart hot reload
    |
    v
RuntimeAdapter notifies Natively
    |
    v
framework reassemble/rebuild
    |
    v
reconciliation
    |
    v
relayout only if required
    |
    v
native-state diff
    |
    v
MutationBatch
    |
    v
existing native controls update
```

Hot reload should preserve:

- compatible `State`
- Element identity where valid
- layout/native identity where valid
- native platform control identity where valid

Hot reload must not be implemented as a full application restart.

## Hot restart

Flutter Zero provides the underlying Dart restart mechanism.

Natively must coordinate a complete framework/native reset.

Semantic contract:

```text
hot restart
    |
    +--> discard Dart application State
    +--> clear framework trees/queues
    +--> unregister native callbacks
    +--> clear native logical state
    +--> reset host NodeId registry
    +--> remove/reset Natively-owned native root hierarchy
    |
    v
main()
    |
    v
fresh application bootstrap
```

The exact runtime hook belongs to `natively_runtime`.

The reset semantics belong to Natively.

## Native source changes

Dart hot reload does not reload:

- Swift
- Objective-C
- Kotlin
- Java
- C
- C++

Changes to those native components require rebuilding/restarting the native application.

## Consequences

Positive:

- Natively avoids rebuilding a mature compiler/build/debug toolchain
- hot reload and hot restart can use established Dart/Flutter infrastructure
- Natively can focus engineering effort on framework and native UI semantics
- familiar developer workflows become achievable earlier
- runtime concerns remain testable behind an adapter

Cost:

- Natively initially inherits some Flutter Zero/Flutter tooling assumptions
- runtime adapter maintenance is required
- changes in Flutter Zero may require adapter updates
- hot reload/restart still require correct Natively lifecycle integration

## Guardrails

The following are prohibited without a new ADR:

- importing Flutter Zero internals throughout framework packages
- making Flutter Zero's internal layout/rendering concepts part of Natively semantics
- implementing a separate Natively compiler pipeline merely for branding
- treating hot reload as native-tree recreation
- assuming native source changes are Dart-hot-reloadable

## Reversal conditions

Flutter Zero may be replaced if:

- it can no longer support Natively's runtime/threading requirements
- maintenance becomes unsustainable
- an alternative offers materially better portability/tooling
- Natively eventually develops or adopts a superior standalone runtime substrate

Because runtime-specific dependencies are isolated behind `RuntimeAdapter`, replacing the substrate should not require rewriting Natively's widget, reconciliation, layout, or mutation semantics.
