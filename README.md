# Natively

Natively is a Dart application framework for building applications with real native platform UI.

The long-term goal is simple:

> Keep Dart and a Flutter-like application model. Replace the custom rendering stack with UIKit on iOS and Android Views on Android.

Natively is not a web renderer, a canvas renderer, or a Flexbox wrapper. It is a declarative Dart framework that owns application structure, state, reconciliation, and layout semantics while delegating actual control rendering, platform behaviour, accessibility, input, scrolling, navigation, and compositing to the host operating system.

## Getting started

Follow the [Windows](docs/CLI.md#install-on-windows) or [macOS](docs/CLI.md#install-on-macos) installation guide, then
create your first project with the installed CLI.

```sh
natively create hello
cd hello
natively run
```

The app uses hosted Dart packages and the shared Android and iOS hosts.
See the [developer guide](docs/DEVELOPER_GUIDE.md) and
[experimental API coverage](docs/SUPPORTED_SURFACE.md).

## Pre-implementation gate status


The mandatory Flutter Zero feasibility spike in `spikes/flutter_zero/` has completed:

```text
GATE: PASSED WITH ACCEPTED LIMITATIONS
```

See `spikes/flutter_zero/RESULTS.md` and `docs/PRE_IMPLEMENTATION_GATE.md`.

## Core principles

1. **Correctness before breadth**
2. **Flutter-like semantics where compatibility is claimed**
3. **Layout is deterministic and owned by Dart**
4. **Native controls render themselves**
5. **No Yoga**
6. **No asynchronous message bridge as the primary architecture**
7. **A small, versioned C ABI is the native boundary**
8. **Android uses Dart FFI into native code, then JNI into the JVM**
9. **The layout engine never imports FFI or platform code**
10. **The development transport and production FFI transport consume the same mutation stream**
11. **Public APIs are not added until their semantics are tested**
12. **Architecture changes require an ADR**
13. **The project is developed clean-room and does not copy proprietary framework code**

## Conceptual architecture

```text
Application
    |
    v
Widget tree
    |
    v
Element / State tree
    |
    v
Reconciliation
    |
    v
Layout tree
    |
    v
Platform-neutral native state
    |
    v
Mutation batch
    |
    +-------------------+
    |                   |
    v                   v
FFI transport       Development transport
    |
    v
Native host
    |
    +-------------------+
    |                   |
    v                   v
UIKit              Android Views
```

## Repository documentation

The complete reading/index map is `docs/DOCUMENTATION_MAP.md`.
For app-facing modal sheet usage, options, typed results and migration, see
[Native modal sheets](docs/NATIVE_SHEETS.md).


Start here:

1. `AGENTS.md`
2. `ARCHITECTURE.md`
3. `QUALITY_BAR.md`
4. `docs/MODULE_BOUNDARIES.md`
5. `docs/RECONCILIATION.md`
6. `docs/LAYOUT.md`
7. `docs/FFI_ABI.md`
8. `docs/NATIVE_HOSTS.md`
9. `docs/TESTING.md`
10. `docs/COMPATIBILITY.md`
11. `docs/SUPPORTED_SURFACE.md`
12. `AI_WORKFLOW.md`
13. `docs/ROADMAP.md`

Architecture decisions are recorded in `docs/adr/`.


## Runtime and tooling foundation

Natively is designed to use **Flutter Zero as its initial execution, build, and development-tooling substrate**.

Conceptually:

```text
Natively
  |
  +-- framework semantics
  +-- Widget / Element / State
  +-- reconciliation
  +-- Dart-owned layout
  +-- native logical model
  +-- mutation engine
  +-- FFI/native hosts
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
  +-- device launching
  +-- VM service/debugging
  +-- hot reload infrastructure
  +-- hot restart infrastructure
  +-- iOS/Android build integration
```

Flutter Zero is **not** Natively's widget framework, layout engine, renderer, or native-view abstraction.

Natively must depend on Flutter Zero only through a narrow runtime adapter so framework semantics remain portable if the runtime substrate changes in the future.

### Hot reload

Flutter Zero provides the underlying Dart/Flutter tooling mechanism for hot reload.

Natively is responsible for reacting correctly:

```text
Dart code reload
    |
    v
Natively reassemble
    |
    v
rebuild dirty/affected Elements
    |
    v
reconcile
    |
    v
relayout where required
    |
    v
diff native logical state
    |
    v
MutationBatch
    |
    v
existing native controls update
```

Hot reload should preserve compatible application `State` and native control identity where semantics permit.

### Hot restart

Flutter Zero provides the underlying restart mechanism.

Natively must reset framework and native-host state safely:

```text
hot restart
    |
    +--> discard Dart application State
    +--> clear Element/layout/native logical trees
    +--> unregister callbacks
    +--> reset native NodeId registry
    +--> remove/reset native application view hierarchy
    |
    v
main()
    |
    v
new Natively application tree
```

Native Swift/Kotlin/C/C++ changes still require a native rebuild/restart rather than Dart hot reload.


## Compatibility target

Natively does not initially promise that an arbitrary Flutter application can run unchanged.

The initial compatibility target is:

- Dart business logic remains unchanged.
- Pure Dart packages remain usable.
- The application lifecycle and declarative widget model feel familiar to Flutter developers.
- Supported widgets follow Flutter semantics closely enough to be validated by conformance tests.
- UI migration should trend towards an import swap plus small compatibility edits, not a rewrite.

An API is never labelled "Flutter compatible" merely because the class name or constructor looks similar.

## Status

Natively should be considered experimental until its core lifecycle, layout, native mutation, and conformance suites are stable.

See `docs/SUPPORTED_SURFACE.md` for the only authoritative list of supported APIs.


## Additional architecture specifications

- `docs/PRE_IMPLEMENTATION_GATE.md`
- `docs/NODE_MODEL.md`
- `docs/RUNTIME_LIFECYCLE.md`
- `docs/PLATFORM_CAPABILITIES.md`
- `docs/TEXT_INPUT.md`
- `docs/ANIMATIONS.md`
- `docs/COMPATIBILITY_BASELINE.md`
- `docs/LICENSE_DECISION.md`


## API fidelity

Any API described as Flutter-compatible must be verified against the pinned Flutter public API. Architectural shorthand must never be used to invent public Dart syntax.

See `docs/API_FIDELITY.md`.


## Background research

The initial architectural research is preserved at:

`docs/research/natively-framework-research.md`

It is informational only. Accepted ADRs and normative specifications take precedence.

## Licence

Natively's original code is licensed under [Apache-2.0](LICENSE).
See [NOTICE](NOTICE) for third-party attributions and applicable terms.
