# Walkthrough: Phase 8 — Stack Layout & Positioned Virtualization

This walkthrough covers the implementation, testing, native integration, performance profiling, and documentation for **Phase 8: Stack** on branch `phase/8-stack`.

---

## 1. Architectural Highlights

- **Pure Dart Structural Layout Authority**:
  - Implemented [`StackLayoutNode`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/packages/natively_layout/lib/src/stack_layout_node.dart) extending `MultiChildLayoutNode`.
  - Sizing and positioning algorithm runs 100% in Dart: constraints go down, sizes go up, parents set positions.
  - Native view hosts (`UIKit` on iOS, Android `ViewGroup`) **never** compute Stack layout using Auto Layout, FrameLayout, LinearLayout, ConstraintLayout, or Compose. Hosts receive final Dart-computed frames and apply them.
- **Total Virtualization of `Positioned`**:
  - Implemented [`Positioned`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/packages/natively_widgets/lib/src/stack.dart) as a virtual `ParentDataWidget<StackParentData>`.
  - Produces **0 `LayoutNode`s** and **0 `NativeNode`s**.
  - A `Stack` with `Positioned` children produces **zero native wrapper views**.
- **Deterministic 2-Pass Sizing and Positioning**:
  - **Pass 1**: Non-positioned children are laid out according to `StackFit` (`loose`, `expand`, `passthrough`). Stack size is determined from non-positioned bounds or incoming constraints.
  - **Pass 2**: Positioned children are laid out with derived constraints matching Flutter 3.47.2 equations for all coordinate/dimension combinations (`left`, `top`, `right`, `bottom`, `width`, `height`).
  - Alignment (`topLeft`, `topCenter`, `topRight`, `centerLeft`, `center`, `centerRight`, `bottomLeft`, `bottomCenter`, `bottomRight`) is applied to non-positioned children and partially positioned children on unpositioned axes.
- **Explicit Deferral Boundaries**:
  - **Visual Clipping (`clipBehavior`)**: Deferred to Phase 9/10. Geometry remains 100% deterministic regardless of overflow.
  - **Ambient Directionality (`PositionedDirectional`)**: Deferred to Phase 10. No implicit LTR defaults introduced.
- **Normative Architecture Record**:
  - Authored [ADR-0014: Stack Layout, Positioned Virtualization, and Overlapping Child Architecture](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/docs/adr/0014-stack-layout-and-parent-data.md).

---

## 2. Changes Made

### Framework & Layout Packages
- [NEW] [`packages/natively_layout/lib/src/stack_enums.dart`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/packages/natively_layout/lib/src/stack_enums.dart): `StackFit` enum (`loose`, `expand`, `passthrough`).
- [NEW] [`packages/natively_layout/lib/src/stack_layout_node.dart`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/packages/natively_layout/lib/src/stack_layout_node.dart): 2-pass pure Dart Stack layout algorithm.
- [MODIFY] [`packages/natively_layout/lib/src/parent_data.dart`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/packages/natively_layout/lib/src/parent_data.dart): Added `StackParentData` with positioning properties and `isPositioned` predicate.
- [MODIFY] [`packages/natively_layout/lib/natively_layout.dart`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/packages/natively_layout/lib/natively_layout.dart): Exported `StackFit`, `StackLayoutNode`, `StackParentData`.
- [NEW] [`packages/natively_widgets/lib/src/stack.dart`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/packages/natively_widgets/lib/src/stack.dart): `Stack` multi-child widget and `Positioned` virtual parent data widget.
- [MODIFY] [`packages/natively_widgets/lib/src/layout_element.dart`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/packages/natively_widgets/lib/src/layout_element.dart): Parent data reset on child replacement.
- [MODIFY] [`packages/natively_widgets/lib/natively_widgets.dart`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/packages/natively_widgets/lib/natively_widgets.dart): Exported `Stack`, `Positioned`.
- [MODIFY] [`packages/natively/lib/natively.dart`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/packages/natively/lib/natively.dart): Re-exported public Stack APIs.

### Conformance Fixtures & Tooling
- [NEW] [`tool/flutter_stack_oracle/bin/generate_fixtures.dart`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/tool/flutter_stack_oracle/bin/generate_fixtures.dart): Reproducible Flutter 3.47.2 Stack fixture generator.
- [NEW] 39 deterministic Stack fixtures in `tool/conformance/fixtures/stack_*.json`.
- [MODIFY] [`tool/conformance/test/layout_conformance_test.dart`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/tool/conformance/test/layout_conformance_test.dart): Integrated Stack and Positioned test harness builders.

### Native Integration & Acceptance
- [MODIFY] [`example/counter/ios/RunnerTests/RunnerTests.swift`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/example/counter/ios/RunnerTests/RunnerTests.swift): Added `testStackNativeLayoutAcceptance()`.
- [MODIFY] [`example/counter/android/app/src/test/kotlin/com/natively/android/NativelyAndroidHostTest.kt`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/example/counter/android/app/src/test/kotlin/com/natively/android/NativelyAndroidHostTest.kt): Added `testStackNativeLayoutAcceptance()` for JVM Robolectric acceptance.
- [MODIFY] [`example/counter/android/app/src/androidTest/kotlin/com/natively/android/CounterAcceptanceTest.kt`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/example/counter/android/app/src/androidTest/kotlin/com/natively/android/CounterAcceptanceTest.kt): Added `testStackNativeLayoutAcceptance()` with verified binary wire batch.

### Performance & Benchmarks
- [NEW] [`benchmark/stack_benchmark.dart`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/benchmark/stack_benchmark.dart): 10 representative Stack workloads (100/1,000 children, mixed, nested, local updates, alignment, reorder).
- [MODIFY] [`benchmark/run_all.dart`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/benchmark/run_all.dart): Registered Stack benchmarks in canonical suite.

### Documentation
- [NEW] [`docs/adr/0014-stack-layout-and-parent-data.md`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/docs/adr/0014-stack-layout-and-parent-data.md): Normative Stack architecture decision record.
- [MODIFY] [`docs/adr/README.md`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/docs/adr/README.md): Indexed ADR-0014.
- [MODIFY] [`docs/ROADMAP.md`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/docs/ROADMAP.md): Marked Phase 8 COMPLETE with checklist.
- [MODIFY] [`docs/SUPPORTED_SURFACE.md`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/docs/SUPPORTED_SURFACE.md): Classified Stack and Positioned as experimental; added Phase 8 section.
- [MODIFY] [`docs/PERFORMANCE_ARCHITECTURE.md`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/docs/PERFORMANCE_ARCHITECTURE.md): Documented Phase 8 benchmark table and methodology.
- [MODIFY] [`docs/TESTING.md`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/docs/TESTING.md): Documented Phase 8 layout test taxonomy.

---

## 3. Test Suites & Validation Results

### 1. Pure Layout Unit & Invariant Tests
- [`packages/natively_layout/test/stack_layout_test.dart`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/packages/natively_layout/test/stack_layout_test.dart): **14 tests passed**
  - Empty stack, single/multiple non-positioned children, StackFit (`loose`, `expand`, `passthrough`), all 9 alignments, positioned constraint derivation, partial positioning, invalid combinations throwing `ArgumentError`.
- [`packages/natively_layout/test/stack_property_test.dart`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/packages/natively_layout/test/stack_property_test.dart): **100 randomized property tests passed**
  - Proved all child sizes finite and non-negative, all offsets finite, Stack constraints satisfied, deterministic idempotence, and constraint equations holding.

### 2. Widget Integration & Lifecycle Tests
- [`packages/natively_widgets/test/stack_widget_test.dart`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/packages/natively_widgets/test/stack_widget_test.dart): **8 tests passed**
  - Tree integration, invalid `Positioned` placement outside `Stack` throwing `StateError`, constructor validation.
- [`packages/natively_widgets/test/stack_lifecycle_test.dart`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/packages/natively_widgets/test/stack_lifecycle_test.dart): **3 tests passed**
  - Replacing `Positioned` child, removing `Positioned` and verifying clean parent-data reset, keyed reordering, descendant rebuilds.

### 3. Mutation Minimality Tests
- [`test/mutation/stack_mutation_minimality_test.dart`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/test/mutation/stack_mutation_minimality_test.dart): **7 tests passed**
  - Local offset update (`left: 10 -> 20`): Exactly **1 `SetFrameMutation`**, **0 native view recreations**.
  - Local size update (`width: 100 -> 120`): Exactly **1 `SetFrameMutation`**, **0 native view recreations**.
  - Alignment update: Recalculates dependent children, **0 native view recreations**.
  - Child reordering: Updates native order, **0 native view recreations**.
  - Total virtualization: **0 wrapper `NativeNode`s** for `Stack` and `Positioned`.

### 4. Flutter 3.47.2 Conformance Harness
- [`tool/conformance/test/layout_conformance_test.dart`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/tool/conformance/test/layout_conformance_test.dart): **92 total tests passed** (including all 39 new Stack fixtures):
  - Covered empty stack, single/multiple non-positioned, 9 alignments, 3 fits, only-positioned, mixed, edge permutations (`left/top`, `right/bottom`, `left/right`, `top/bottom`, `left/width`, `right/width`, `top/height`, `bottom/height`), fully/partially positioned, nested stacks, Stack inside Flex, Flex inside Stack, zero-size children, tight/loose/unbounded constraints, overlapping order, and invalid combinations.

### 5. Repository Verification Pipeline
- [`./tool/verify.sh`](file:///Users/binemmanuel/Projects/natively%20%28antigravity%29/tool/verify.sh): **ALL CHECKS PASSED in 53.12s**
  - Step 1: Dependency Resolution (`dart pub get`) — PASSED
  - Step 2: Code Formatting Check (`dart run tool/format.dart --check`) — PASSED
  - Step 3: Strict Static Analysis (`dart analyze --fatal-infos`) — PASSED (0 issues)
  - Step 4: Module Boundary Validation (`dart run tool/verify_architecture.dart`) — PASSED
  - Step 5: Repository Hygiene Validation (`dart run tool/verify_hygiene.dart`) — PASSED
  - Step 6: Root Architecture Tests (`dart test`) — PASSED
  - Step 7: Conformance Harness Tests (`dart test tool/conformance`) — PASSED
  - Step 8: Package Test Suites (`natively`, `natively_cli`, `natively_engine`, `natively_ffi`, `natively_framework`, `natively_geometry`, `natively_layout`, `natively_native_model`, `natively_runtime`, `natively_widgets`) — ALL PASSED

### 6. Performance Benchmarks
Recorded on macOS Darwin 25.3.0, Apple Silicon, Dart 3.13.2 with 5 warmup and 50 measured iterations:

| Workload | p50 (μs) | p95 (μs) | Frame Mutations | Native Recreations |
|---|---:|---:|---:|---:|
| Stack 100 non-positioned children | 84.0 | 241.0 | N/A | N/A |
| Stack 1,000 non-positioned children | 124.0 | 186.0 | N/A | N/A |
| Stack 100 positioned children | 37.0 | 61.0 | N/A | N/A |
| Stack 1,000 positioned children | 124.0 | 139.0 | N/A | N/A |
| Stack mixed (50 non-pos, 50 pos) | 12.0 | 63.0 | N/A | N/A |
| Stack nested (10x10 = 100 leaves) | 37.0 | 46.0 | N/A | N/A |
| Stack local positioned offset update (100 ch) | 485.0 | 1201.0 | 1 | 0 |
| Stack local positioned size update (100 ch) | 211.0 | 817.0 | 1 | 0 |
| Stack alignment update (100 ch) | 276.0 | 660.0 | 100 | 0 |
| Stack child reorder (100 ch) | 317.0 | 772.0 | 1 | 0 |

### 7. Native Acceptance
- **iOS Swift Package Tests**:
  - `swift test --package-path native/ios` passed: **21 tests, 0 failures**.
- **iOS Simulator Runner XCTest**:
  - `xcodebuild test -workspace example/counter/ios/Runner.xcworkspace -scheme Runner -destination "platform=iOS Simulator,id=AA91BC87-16AF-4B2C-840A-A86E99225A5B"` passed:
  - `** TEST SUCCEEDED **`
  - `RunnerTests.testStackNativeLayoutAcceptance()` verified exact frames, overlapping subview ordering (`[background, overlay, button]`), 0 native view recreations, and button click event round-trip.
- **Android JVM / Robolectric Acceptance**:
  - `cd example/counter/android && ./gradlew testDebugUnitTest` passed:
  - `BUILD SUCCESSFUL` (38 tasks, 36 tests passed, 0 failures).
  - `NativelyAndroidHostTest.testStackNativeLayoutAcceptance()` verified binary wire batch application, ViewGroup layout params, child order, view retention, and event dispatch.
- **Generated-App Distribution Acceptance**:
  - `./tool/accept_generated.sh ios --warm`: PASSED
  - `./tool/accept_generated.sh android --warm`: PASSED (`BUILD SUCCESSFUL in 21s`)

---

## 4. Git & Code Hygiene
- `dart format --output=none --set-exit-if-changed .`: PASSED (0 changed files)
- `dart analyze --fatal-infos`: PASSED (No issues found)
- `git diff --check`: Clean (0 whitespace/formatting anomalies)
- Current branch: `phase/8-stack`
