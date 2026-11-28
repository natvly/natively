# Testing Strategy

## Goal

Natively should be testable at each architectural layer independently.

A screenshot is evidence, not a specification.

## Test pyramid

```text
Property/invariant tests
Unit tests
Framework lifecycle tests
Layout conformance tests
Mutation/diff tests
ABI tests
Native host integration tests
End-to-end sample tests
Visual smoke tests
```

## Unit tests

Use for small deterministic components:

- constraints
- geometry
- key identity
- mutation encoding
- property diffing

## Property tests

Property tests are especially important for layout.

Example invariant:

```text
for every valid BoxConstraints c
and every successfully laid out node n:

c.minWidth <= n.width <= c.maxWidth
c.minHeight <= n.height <= c.maxHeight
```

Generate combinations of:

- zero
- finite
- large
- tight
- loose
- unbounded

## Reconciliation tests

Use an in-memory fake tree.

Verify:

- Element reuse
- widget replacement
- State persistence
- State disposal
- key movement
- in-memory dirty marking and deterministic rebuild scheduling
- stable same-depth scheduling order
- elements dirtied during another rebuild are processed safely
- invalidation domain separation

No native host should be required.
Phase 1 reconciliation and framework lifecycle tests reside in `packages/natively_framework/test/`.

### Button-family retained updates

Every admitted button variant must reuse the following update contract. A Widget
rebuild is permitted; redundant native configuration and compatible control
recreation are not.

- Unchanged parent and sibling rebuilds produce no button property assignments
  or additional fitting queries.
- Compatible label/content changes retain Element, State, keys and native objects;
  only changed configuration reaches the control.
- Callback replacement delivers the latest callback without native styling work.
- Style and enabled-state changes apply their changed inputs while retaining
  valid platform-owned highlighting, fade/ripple, cancellation and focus.
- Genuine contact survives unrelated updates; scrolling cancels through the
  platform's existing interaction owner.
- Removal unregisters callbacks and releases resources through the existing
  unmount/publication lifecycle; stale events cannot activate removed controls.

The parameterized retained-update cases in
[text_button_projection_test.dart](../packages/natively_widgets/test/text_button_projection_test.dart)
exercise TextButton and the temporary generic Button for both platform mappings.
They independently check mutations, fitting queries, retained identity, current
callbacks, enabled transitions and removal. Generic Button has no admitted style
API, so its cases do not invent one. Future FilledButton, OutlinedButton,
ElevatedButton and IconButton admissions must extend these same cases for their
actual content/style contracts, without placeholder variants.

Native evidence additionally requires the actual public Dart runtime: the
`testTextButtonCallbackUpdatesPublicInspection` observer in
[RunnerTests.swift](../examples/counter/ios/RunnerTests/RunnerTests.swift), its
`testNativelyTextButtonCallbackUpdates` genuine-input driver in
[ControlTests.swift](../tool/ios_navigation_control/ControlTests.swift), and
`textButtonCallbackUpdatesPublicDemo` in
[CounterAcceptanceTest.kt](../examples/counter/android/app/src/androidTest/kotlin/com/natively/android/CounterAcceptanceTest.kt).
Observe retained objects, actual rendered labels, setter activity and intermediate
contact/release appearance. Native IDs alone are insufficient. Compare UIKit
feedback with an independent traditional system button where relevant; Android
retains its native Material feedback. The animations need not be identical across
platforms. Reuse unchanged earlier evidence rather than repeating whole phases.

## Layout tests

Use fake intrinsic measurement services when testing structural layout.

This ensures layout algorithms remain deterministic and platform independent.

Example:

```text
FakeTextMeasurement("hello", maxWidth: 100) -> Size(40, 20)
```

The test is then about Row/Padding/Flex, not typography.

## Flutter conformance oracle

For APIs where Natively claims Flutter-compatible layout semantics, maintain equivalent fixtures.

Suggested structure:

```text
tool/conformance/
  fixtures/
    sized_box_001.json
    padding_001.json
    row_flex_001.json

  flutter_oracle/
  natively_runner/
```

A fixture describes:

- tree
- constraints
- relevant parameters

The Flutter oracle records:

- sizes
- offsets
- errors for invalid scenarios

The Natively runner executes the same semantic fixture.

The test compares results within explicitly documented tolerance.

Do not copy Flutter implementation source.

Use observable behaviour as the oracle.

Phase 2 introduces the conformance test runner under `tool/conformance/test/layout_conformance_test.dart` validating fixtures under `tool/conformance/fixtures/` (`sized_box_tight.json`, `sized_box_override.json`, `padding_basic.json`, `align_center.json`, `nested_acceptance_001.json`).

## Phase 2 Layout Test Suites

- **Geometry Tests**: `packages/natively_geometry/test/geometry_test.dart` (value equality, operators, bounds).
- **Constraints Unit Tests**: `packages/natively_layout/test/box_constraints_test.dart`.
- **LayoutNode Core Lifecycle**: `packages/natively_layout/test/layout_node_test.dart` (downward constraints, upward sizes, relayout boundaries, clean subtree skipping).
- **Intrinsic Measurement Tests**: `packages/natively_layout/test/intrinsic_measurement_test.dart`.
- **Layout Primitives Tests**: `packages/natively_layout/test/primitives_test.dart` (SizedBox, Padding, Align, Center).
- **Widget Integration Tests**: `packages/natively_widgets/test/layout_widgets_test.dart` (SingleChildLayoutElement lifecycle, mount, update, unmount).
- **Constraints Property Invariants**: `test/invariants/box_constraints_property_test.dart` (bounds invariants, idempotence, tightness, deflating).
- **Nested Layout Acceptance**: `test/layout/nested_layout_acceptance_test.dart` (SizedBox 200x100 -> Padding 10 -> Center -> SizedBox 50x20 proving exact (75, 40) child offset).
## Phase 8 Layout Test Suites

- **Pure Stack Layout Tests**: `packages/natively_layout/test/stack_layout_test.dart` (exact Stack geometry, StackFit loose/expand/passthrough, 9 absolute alignments, positioned constraint derivation, single-edge unbounded measurement, empty/unbounded sizing, invalid low-level parent data, and overflow geometry).
- **Stack Property Invariants**: `packages/natively_layout/test/stack_property_test.dart` (100 randomized property tests verifying finite non-negative child sizes, finite offsets, constraint satisfaction, deterministic idempotence, positioned coordinate derivation equations).
- **Stack Widget Integration**: `packages/natively_widgets/test/stack_widget_test.dart` (Stack and Positioned widget tree integration, invalid Positioned placement assertion, constructor assertions).
- **Stack Lifecycle & Reconciliation**: `packages/natively_widgets/test/stack_lifecycle_test.dart` (parent-data replacement, removal and reset, keyed reorder, descendant rebuilds, compatible identity preservation).
- **Stack Mutation Minimality**: `test/mutation/stack_mutation_minimality_test.dart` (localized offset update emitting 1 SetFrameMutation, localized size update emitting 1 SetFrameMutation, zero native view recreations, zero wrapper native nodes for Positioned, alignment update, reordering).
- **Stack Native Acceptance**: `test/native_integration/stack_acceptance_test.dart` (end-to-end Stack layout acceptance in Dart).
- **Flutter 3.44.8 Stack Conformance Harness**: `tool/conformance/test/layout_conformance_test.dart` executes Stack-category fixtures regenerated by `tool/evidence/oracle.dart stack` against the exact Phase 8 Stack oracle profile (Flutter 3.44.8 / Dart 3.12.2, framework `058e0af2...`, engine `0cd61071...`). The repository-wide baseline remains Flutter 3.47.2 / Dart 3.13.2 for non-Stack fixtures.
- **Performance Benchmarks**: `benchmark/stack_benchmark.dart` (10 representative workloads: 100/1000 non-positioned, 100/1000 positioned, mixed, nested, local offset/size updates, alignment, reorder).
- **Native Host Test Suites**:
  - iOS Swift: `native/ios/Tests/NativelyTests/` (21 unit tests) and `examples/counter/ios/RunnerTests/RunnerTests.swift` (`testStackNativeLayoutAcceptance()` on booted iOS simulator).
  - Android Kotlin: `examples/counter/android/app/src/test/kotlin/` (`./gradlew testDebugUnitTest`) and `examples/counter/android/app/src/androidTest/kotlin/com/natively/android/CounterAcceptanceTest.kt` (`testStackNativeLayoutAcceptance()` on connected Android emulator).

## Phase 9 Box Decoration and Container Test Suites

The Phase 9 repair suites include Dart materialisation tests for release-safe
rejection of deferred decoration inputs and native-host state tests for
foreground/background decoration-layer reparenting, scoped blend application,
and background-colour removal. These tests do not promote Phase 9 beyond
`IN PROGRESS`.

- **Geometry Tests**: `packages/natively_geometry/test/geometry_test.dart` (Radius, BorderRadius, Matrix4, operators, lerp, wire serialization).
- **Layout Proxy & Constraints**: `packages/natively_layout/test/` (ProxyLayoutNode, ConstrainedBoxLayoutNode, LimitedBoxLayoutNode, BoxConstraints.tighten).
- **Box Decoration Primitives**: `packages/natively_widgets/test/box_decoration_test.dart` (BoxDecoration, Border, BorderSide, BoxShadow, Linear/Radial/SweepGradient, ImageProvider, DecorationImage).
- **Clipping Primitives**: `packages/natively_widgets/test/clipping_test.dart` (ClipRect, ClipRRect, ClipOval, deferred ClipPath, Stack.clipBehavior). Phase 9 verifies clipping geometry; `Clip.hardEdge` and `Clip.antiAlias` intentionally normalise to the same native clip ABI value, while `antiAliasWithSaveLayer` is rejected.
- **Transform & Matrix4**: `packages/natively_widgets/test/transform_test.dart` (Transform.rotate, Transform.translate, Transform.scale, Matrix4 wire serialization, proxy layout).
- **Container Composition & Sizing**: `packages/natively_widgets/test/container_widget_test.dart` (exact Flutter composition hierarchy, margin, padding, decoration, 0 NativeNodes for unadorned Container).
- **Container Lifecycle & Reconciliation**: `packages/natively_widgets/test/container_lifecycle_test.dart` (element/state persistence across rebuilds, native identity preservation).
- **Container Mutation Minimality**: `packages/natively_widgets/test/container_mutation_minimality_test.dart` (render-only changes avoid layout invalidation, minimal SetPropertyMutation generation).
- **Flutter 3.44.8 Container Conformance Harness**: `tool/conformance/test/layout_conformance_test.dart` executes Container-category fixtures generated by `tool/flutter_container_oracle/generate.dart` against the exact Phase 9 Container oracle profile (Flutter 3.44.8 / Dart 3.12.2, framework `058e0af2c2b57e369d905a03ac9748b0ebf543c6`, engine `0cd610717bde95fd88343c64f81c11ba4e5c0010`). The repository-wide baseline remains Flutter 3.47.2 / Dart 3.13.2 for non-Stack/Container fixtures.
- **Performance Benchmarks**: `benchmark/box_decoration_benchmark.dart` (100 unadorned Containers, 100/1000 DecoratedBoxes, render-only color mutations, Transform, ClipRRect).
- **Native Host Test Suites**:
  - iOS Swift: `native/ios/Tests/NativelyIosTests/NativelyIosTests.swift` (`testBoxDecorationPropertiesAndObjectIdentity`).
  - Android Kotlin: `./gradlew testDebugUnitTest` and generated-app acceptance.

## Versioning oracle results

Record the Flutter SDK version used to generate conformance results.

A Flutter version change may legitimately change behaviour.

Do not silently regenerate fixtures.

Review diffs.

## Text conformance

Text requires platform-aware testing.

Separate:

1. structural layout semantics
2. native typography measurement

For native text, compare:

```text
measurement service output
vs
actual native control frame/content fitting
```

using the exact same style inputs.

## Mutation tests

Given previous and next logical native state, assert the exact mutation batch.

Examples:

- colour update produces `SET_PROPERTY`, not destroy/recreate
- node reorder produces move/insert operations
- removed callback unregisters event
- unchanged state emits no mutation

## Transport tests

The same `MutationBatch` must be consumable by:

- fake host
- FFI transport
- development transport

No transport may reinterpret widget semantics.

## ABI tests

Test the C boundary directly.

Include:

- version
- malformed data
- lifetime
- error codes
- NodeId lifecycle
- unknown opcodes
- UTF-8
- large batches

## iOS integration tests

Verify:

- native class type
- parent/child view tree
- frames
- properties
- event callbacks
- intrinsic measurement

## Android integration tests

Verify the same semantic contract.

Also test:

- density conversion
- JNI thread attachment
- class/provider registration

## End-to-end tests

Keep a small set of canonical apps:

```text
counter
layout_gallery
text_measurement
state_reconciliation
scrolling
```

These are smoke tests, not substitutes for layer-specific tests.

Generated distribution acceptance has two distinct layers:

- `tool/accept_generated.sh <ios|android>` defaults to **cold** acceptance: it provisions the pinned managed runtime into an isolated empty `NATIVELY_HOME`, verifies generated dependency isolation, builds the fresh generated app, and produces generated native test artifacts. Platform CI uses this mode.
- `tool/accept_generated.sh <ios|android> --warm` is the cheaper local-development variant. It still creates a fresh generated app and performs the same dependency-isolation/build checks, but reuses the developer's existing **verified** managed runtime cache. It never runs `runtime repair`; if the cache is missing or invalid it fails and asks the developer to repair it explicitly.
- `tool/smoke_launch_generated.dart` launches that generated application through the public `natively run` path on an already available simulator/emulator/device, waits for the Dart VM service, then exits cleanly. Platform CI runs this launch smoke after generated native XCTest/instrumentation acceptance. Android also cold-launches the generated R8 release APK and requires a Dart-built native text view from that package. A successful install or Activity launch alone is insufficient.

Use warm acceptance while iterating on framework/layout changes that do not alter runtime provisioning. Run the default cold acceptance before merging changes that affect distribution, runtime identity/provisioning, templates, or release acceptance. A successful build alone must not be described as generated-app launch acceptance.

## Visual tests

Useful for:

- clipping
- decoration
- native styling
- platform regressions

They must not be the only test for structural layout.

## No circular expectations

Never calculate the test expectation using the same helper used by production code.

## Required test categories per public widget

Before a widget becomes `supported`:

- construction/API test
- lifecycle test where relevant
- layout invariants
- nested composition
- invalid scenario
- Flutter conformance if claimed
- iOS native integration if it creates native UI
- Android native integration if it creates native UI
