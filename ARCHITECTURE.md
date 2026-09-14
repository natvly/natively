# Architecture

## Purpose

This document defines the high-level architecture of Natively.

It is intentionally stable. Feature work should fit inside this model rather than reshape it casually.

## Architectural goals

Natively should:

- feel natural to Dart and Flutter developers
- render real native controls
- preserve native platform behaviour where appropriate
- use deterministic Dart-owned structural layout
- minimise platform-specific logic in shared framework code
- keep native interop small and auditable
- remain understandable to human maintainers
- support independent testing of framework semantics without booting a native host
- allow runtime and transport implementations to evolve without contaminating widget and layout APIs

## Non-goals

Natively is not initially trying to:

- implement every Flutter widget
- reproduce Flutter's painting engine
- provide pixel-identical rendering to Flutter
- replace UIKit or Android Views
- wrap every UIKit or Android API directly in Dart
- provide CSS or browser layout
- use Yoga or another Flexbox engine
- support arbitrary custom GPU painting in the first milestones
- guarantee zero-change execution of arbitrary Flutter applications

## Layers

```text
+--------------------------------------------------+
| Application                                      |
+--------------------------------------------------+
                       |
                       v
+--------------------------------------------------+
| Public widgets                                   |
| Text, Row, Column, Padding, Button, etc.         |
+--------------------------------------------------+
                       |
                       v
+--------------------------------------------------+
| Framework                                        |
| Widget, Element, State, BuildContext, Keys       |
+--------------------------------------------------+
                       |
          +------------+------------+
          |                         |
          v                         v
+-----------------------+   +-----------------------+
| Layout                |   | Native model          |
| constraints, size,    |   | native type, props,  |
| parent data, geometry |   | event identities     |
+-----------------------+   +-----------------------+
          |                         |
          +------------+------------+
                       |
                       v
+--------------------------------------------------+
| Engine / reconciliation pipeline                 |
| dirty work, lifecycle, layout invalidation,      |
| native-state diffing, mutation generation        |
+--------------------------------------------------+
                       |
                       v
+--------------------------------------------------+
| Mutation model                                   |
| create/update/move/remove/events                 |
+--------------------------------------------------+
                       |
             +---------+---------+
             |                   |
             v                   v
+------------------------+ +------------------------+
| FFI transport          | | Development transport  |
+------------------------+ +------------------------+
             |
             v
+--------------------------------------------------+
| Native host                                       |
| iOS: C ABI -> Swift/ObjC -> UIKit                 |
| Android: C ABI -> C/C++ -> JNI -> Android Views  |
+--------------------------------------------------+
```

## Package model

Recommended Dart package layout:

```text
packages/
  natively_foundation/
  natively_geometry/
  natively_framework/
  natively_layout/
  natively_native_model/
  natively_widgets/
  natively_engine/
  natively_runtime/
  natively_ffi/
  natively_plugins/
  natively_cli/
  natively/

native/
  ios/
  android/

tool/
  conformance/
  fixtures/
```

See `docs/MODULE_BOUNDARIES.md` for dependency rules.

## Ownership

### `natively_foundation`

Owns:

- keys
- diagnostics
- error types
- stable IDs
- small shared utilities
- lifecycle assertions

It must not know about layout, FFI, widgets, UIKit, Android, or native view types.

### `natively_geometry`

Owns:

- `Size`
- `Offset`
- `Rect`
- `EdgeInsets`
- `Alignment`
- scalar geometry utilities

It must not own layout algorithms.

### `natively_framework`

Owns:

- `Widget`
- `StatelessWidget`
- `StatefulWidget`
- `State`
- `Element`
- `BuildContext`
- key-based identity
- inherited dependency mechanics
- dirty-element scheduling contracts

It must not own platform view classes.

### `natively_layout`

Owns:

- `BoxConstraints`
- layout nodes
- parent data
- layout invalidation
- `Row`, `Column`, `Flex`, `Padding`, `Align`, `SizedBox`, `Stack` algorithms
- intrinsic measurement contracts
- geometry production

It must not import FFI or platform bridge code.

### `natively_native_model`

Owns platform-neutral descriptions of:

- native view types
- native properties
- event registrations
- accessibility properties
- logical native node identity

It does not call the native platform.

### `natively_widgets`

Owns the public widget catalogue and the adapters that connect widgets to framework, layout, and native-model concepts.

### `natively_engine`

Owns the pipeline that:

- schedules rebuilds
- reconciles elements
- performs layout
- diffs native state
- creates mutation batches
- commits batches

It must not contain UIKit- or Android-specific semantics.

### `natively_runtime`

Owns:

- the `RuntimeAdapter` boundary isolating Natively from Flutter Zero-specific runtime details
- application bootstrap lifecycle coordination
- platform thread contract reporting
- frame scheduling and event pump integration
- hot reload framework reassembly notification hooks (`ext.flutter.reassemble`)
- hot restart native reset coordination hooks
- VM service extension registration

It must not own:

- `Widget`, `Element`, or `State` lifecycle semantics (owned by `natively_framework`)
- structural layout algorithms or constraints (owned by `natively_layout`)
- native view descriptors or property definitions (owned by `natively_native_model`)
- native diffing or mutation batch generation (owned by `natively_engine`)
- binary ABI wire encoding or FFI transport execution (owned by `natively_ffi`)
- plugin API contracts (owned by `natively_plugins`)

Integration rules:

- `natively_runtime` is a top-level integration package.
- Framework, layout, native-model, engine, FFI, and plugin packages MUST NOT depend on it.
- Application/bootstrap composition code may depend on `natively_runtime` to initialise the runtime adapter.
- `natively_cli` may interact with runtime tooling only through explicitly documented tooling APIs and must not become a runtime dependency sink.
- Runtime coordinates native reset through an abstract bootstrap/lifecycle contract supplied at composition time; it must not import UIKit, Android host code, JNI implementation, or FFI transport implementation directly.

### `natively_ffi`

Owns:

- ABI bindings
- binary encoding and decoding
- memory ownership implementation
- ABI version negotiation
- FFI transport

It does not decide what a `Row` or `Text` means.

### `natively`

Owns:

- canonical application entrypoint (`void runApp(Widget app)`)
- application-level composition root assembling framework, layout, engine, runtime, and FFI transport
- public barrel file re-exporting developer-facing widgets, layout, geometry, and lifecycle APIs
- transparent platform detection, library resolution, and host initialization

See ADR-0008.

### Native hosts

Own:

- actual platform view creation
- actual property application
- native intrinsic measurement
- platform event capture
- platform lifecycle integration
- full native-window/display metrics ingress
- platform safe-area/system-inset observation
- native scrolling/navigation where specified

They do not own Natively structural layout semantics.

### Viewport, edge-to-edge, and environment insets

Natively's root viewport represents the full drawable native application window,
not the platform safe rectangle.

The host reports environment metrics to Dart; it does not globally apply them as
layout padding.

```text
iOS full root view / Android edge-to-edge window
                     |
                     v
            full Natively viewport
                     +
              environment metrics
              /       |        \
     safe-area     cutout      IME
      insets       insets     insets
                     |
                     v
               Dart layout
                     |
             optional SafeArea
```

This establishes the following permanent ownership rules:

- edge-to-edge is a root-window/viewport capability
- safe-area avoidance is an opt-in subtree layout policy
- system bars, display cutouts, gesture/navigation regions and keyboard/IME
  occlusion are environment inputs
- content that does not consume safe-area insets may intentionally draw behind
  system UI
- `SafeArea` or equivalent layout primitives consume environment data in Dart
- UIKit safe-area layout guides and Android native layout managers must not become
  authoritative for Natively structural geometry
- environment changes must invalidate only dependants that consume the changed
  values

Platform mapping:

- iOS: the host supplies the full root-view size plus `safeAreaInsets`
- Android: the host uses an edge-to-edge root and supplies `WindowInsets`-derived
  status-bar, navigation/gesture, display-cutout and IME information

The public environment API is not frozen here. Phase 9 owns its final shape and
conformance behaviour.

## Trees

Natively deliberately separates conceptual trees.

### Widget tree

Immutable configuration.

Short-lived.

### Element tree

Persistent identity and lifecycle.

Owns state relationships and update matching.

### Layout tree

Persistent layout objects and parent-specific layout metadata.

Owns constraints, sizes, and child positions.

### Native logical tree

Persistent platform-neutral desired native state.

It is not the actual UIKit/Android tree.

### Native platform tree

The actual host platform views/controllers.

The platform tree is updated through mutations.

## Identity

These identities are distinct:

```text
Widget configuration identity
Element identity
Layout node identity
Native logical node identity
Native platform handle
```

They may have one-to-one relationships for simple widgets, but the architecture must not assume that globally.

Example:

```text
Button widget
    |
    v
Button Element
    |
    +--> layout node
    |
    +--> one native UIButton
```

Another widget may have no native view:

```text
Padding widget
    |
    v
Padding Element
    |
    +--> layout node
    |
    +--> no native platform view
```

Another may map to more than one platform object.

The framework must support all three cases.


## Runtime and tooling substrate

Natively uses a runtime adapter between framework semantics and its initial runtime foundation.

```text
Natively framework / engine
          |
          v
     RuntimeAdapter
          |
          v
     Flutter Zero
          |
          +-- Dart execution/runtime integration
          +-- build and packaging integration
          +-- device launch/debug tooling
          +-- VM service
          +-- hot reload/restart infrastructure
          +-- platform-thread/runtime bootstrap
```

### Ownership boundary

Flutter Zero owns the execution/tooling substrate.

Natively owns:

- Widget/Element/State semantics
- reconciliation
- layout
- native logical state
- mutation generation
- native UI semantics
- FFI/native-host contract

Natively MUST NOT spread direct Flutter Zero internal dependencies throughout framework packages.

Runtime-specific calls must be contained behind the runtime adapter.

### Runtime adapter responsibilities

The runtime adapter may own:

- application bootstrap
- frame scheduling hooks
- reload/reassemble notification
- restart/reset notification
- VM/platform-thread integration assumptions
- environment ingress for viewport/display metrics and platform insets
- development lifecycle hooks

It must not own:

- Row/Column/Flex semantics
- Element compatibility rules
- State lifecycle semantics
- native property meanings
- mutation diffing rules

## Reload and restart lifecycle

Natively distinguishes hot reload from hot restart.

### Hot reload

Hot reload preserves compatible framework identity and state.

```text
runtime reload notification
        |
        v
Natively reassemble
        |
        v
schedule rebuild from affected/root scope
        |
        v
reconciliation
        |
        v
layout if invalidated
        |
        v
native-state diff
        |
        v
MutationBatch
```

Native platform objects should remain alive when their logical identity remains valid.

### Hot restart

Hot restart discards Dart application state and must also reset Natively-owned native runtime state.

The reset sequence must clear:

- Element tree
- State objects through normal teardown where possible
- layout tree
- logical native tree
- callback registrations
- pending framework work
- host NodeId registry
- Natively-owned native root hierarchy

The next application bootstrap constructs a new tree from `main()`.

The exact runtime hook is an adapter concern; the semantic reset contract is Natively's concern.


## Runtime isolation

The framework must not bind itself irreversibly to one runtime fork.

Runtime-specific details belong behind a runtime adapter.

See ADR-0005.

## One semantic pipeline

There is exactly one source of truth for native mutations.

The production and development paths may transport mutations differently, but they must not interpret widgets independently.

See ADR-0003.

## Error philosophy

Framework invariants fail loudly in debug and test modes.

Examples:

- tight flex under unbounded main-axis constraints
- invalid constraints
- duplicate keys
- stale state ownership
- unknown mutation opcode
- ABI version mismatch
- unsupported public parameter

Silent fallback is a correctness bug.

## Performance philosophy

Correctness comes first.

After semantics are stable:

- rebuild only dirty elements
- relayout only dirty layout roots
- cache intrinsic measurement
- diff native state
- batch mutations
- avoid redundant FFI crossings
- preserve native object identity
- profile before adding complexity

No performance optimisation may weaken semantic correctness without an explicit documented tradeoff.


## Node separation

Natively does not use one universal render node.

The canonical concepts are:

```text
Widget -> Element -> LayoutNode
                  -> NativeNode -> PlatformObject
```

Relationships are not necessarily one-to-one.

See `docs/NODE_MODEL.md`.

## Capability admission

Every new native-facing feature must be classified using `docs/PLATFORM_CAPABILITIES.md` before implementation.

## Runtime events and commits

Native events may synchronously enter Dart, but ordinary framework commits are deferred until event dispatch unwinds.

See `docs/RUNTIME_LIFECYCLE.md`.

## Specialised subsystems

Text input and animations have dedicated architecture specifications:

- `docs/TEXT_INPUT.md`
- `docs/ANIMATIONS.md`

Do not implement them as extensions of simple `Text` or property mutation without reading those specifications.
