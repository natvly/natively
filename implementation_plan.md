# Natively Pre-Phase-4 Performance Architecture Gate

## Overview

The Pre-Phase-4 Performance Architecture Gate hardens Natively's platform-neutral architecture against known performance traps before introducing Phase 4 (UIKit host, Android Views, FFI transport, runtime bootstrap, or real native widgets).

The central performance invariant is:
> The cost of an update should scale primarily with what changed, not with the total size of the application tree.

Current state:
- Phase 0: Complete
- Phase 1: Framework lifecycle complete
- Phase 2: Pure Dart layout kernel complete
- Phase 3: Native logical model and mutation engine merged
- Phase 4: Has NOT started (and will NOT be implemented in this gate)

---

## Reference Architecture Study Findings

We conducted a clean-room architectural review of public documentation and design principles from three established declarative UI frameworks:

### 1. Flutter
- **Principles Studied**:
  - `BuildOwner._dirtyElements` depth ordering: shallower elements rebuild before deeper elements, preventing redundant rebuilds of descendants.
  - Separate invalidation phases: `BuildOwner` (rebuild) $\to$ `PipelineOwner` (`flushLayout`, `flushCompositingBits`, `flushPaint`).
  - Relayout boundaries: layout invalidation stops at boundary nodes and does not propagate to the entire tree.
  - Virtual configuration: Widgets/Elements are virtual; layout nodes are separate.
- **Natively Adoption**:
  - `ProductionDirtyQueue` scales via depth buckets with $O(1)$ amortized insertion, $O(\log D)$ minimum depth retrieval, and same-depth FIFO.
  - Strict phase distinction: Rebuild $\to$ Layout $\to$ Native Materialisation/Diff $\to$ Batch Commit. Unchanged phases are skipped.

### 2. React Native Fabric (Modern Renderer)
- **Principles Studied**:
  - Immutable shadow tree with structural sharing: Unchanged `ShadowNode` subtrees are reused by pointer; only modified nodes and their ancestor spine are cloned.
  - View flattening: Purely layout-oriented nodes without background, borders, or event listeners are flattened out, creating zero native host views.
  - Atomic mounting transactions: The entire mutation batch is applied as a single atomic commit across the host boundary rather than crossing the language boundary per mutation.
  - Prohibiting JSON: Replaced asynchronous JSON serialization with synchronous, typed memory structures.
- **Natively Adoption**:
  - `NativeTreeSnapshot` supports structural sharing where unchanged `NativeNode` instances are preserved across frames.
  - Layout primitives (`Padding`, `Center`, `Align`, `SizedBox`) remain strictly virtual layout nodes with zero `NativeNode` presence.
  - Formal rule: Future native transport commits canonical `MutationBatch` atomically; production JSON rendering protocol is strictly prohibited.

### 3. Jetpack Compose
- **Principles Studied**:
  - Phase-specific invalidation: Updates affecting only layout or styling bypass composition entirely.
  - Positional memoization & stability: Skipping composables whose inputs have not changed.
- **Natively Adoption**:
  - Phase-specific invalidation contracts: Native property-only changes do not trigger layout; layout-only changes do not recreate native controls or re-apply unchanged properties.

---

## Current Performance Risks & Audit

| Subsystem | Asymptotic Complexity | Tree Scope | Allocation Behaviour | Can Work Be Skipped? | Identity Preserved? | Known Scaling Trap |
|---|---|---|---|---|---|---|
| **ProductionDirtyQueue** | $O(n^2)$ | Active dirty set | Allocates list & map entries | Yes (unmounted/clean elements) | Yes | **CRITICAL**: Linear scan + `removeAt` shift for every dirty element |
| **Element Rebuild** | $O(k)$ | Dirty subtrees | Allocates new widgets on rebuild | Yes (clean children skipped) | Yes (`Element` & `State` persist) | Low (as long as dirty queue scales) |
| **LayoutOwner** | $O(m^2)$ | Dirty layout nodes | Allocates queue entries | Yes (relayout boundaries) | Yes (`LayoutNode` persists) | Linear scan + `removeAt` during `flushLayout` |
| **NativeTreeMaterializer** | $O(N)$ | **Full tree** | Allocates full snapshot & maps | No (full traversal) | Yes (preserves `NativeNodeId`) | **HIGH**: Re-traverses all $N$ nodes even for 1-property change |
| **NativeTreeSnapshot** | $O(N)$ | Full tree | Allocates `Map.from(nodes)` + full invariant check | No | Yes | Re-creates full node map without structural sharing |
| **NativeDiffer** | $O(N)$ | **Full tree** | Allocates ID sets, diff lists, stage lists | No (scans all retained nodes & edges) | Yes | **HIGH**: Compares all $N$ nodes and edges even when 1 property changed |
| **MutationBatch** | $O(M \log M)$ | Mutated nodes | Allocates stage arrays & batch object | Yes (empty when identical) | Yes | Low (scales with mutation count $M$) |
| **Property / Events** | $O(P)$ | Per node | Unmodifiable map/set allocations | Yes (checked for equality) | Yes | High allocation if recreated every frame |
| **Structural Diff** | $O(\text{parents} \times C)$ | All parents | List filtering and searches | No (scans all parents) | Yes (moves vs delete/create) | Scans all parents even if structure changed in only one |
| **Engine Flush Loop** | $O(n^2 + N)$ | Full tree | Allocates batches and snapshots | Partially (checks empty batch) | Yes | Full materialisation + full diff executed on every flush |

---

## Proposed Changes

Grouped by component layer:

### 1. `natively_native_model` (Platform-Neutral Logical Model)

#### [NEW] [change_set.dart](file:///Users/binemmanuel/Projects/natively%20(antigravity)/packages/natively_native_model/lib/src/change_set.dart)
- Define `NativeChangeSet` representing platform-neutral precise change information:
  - `addedNodeIds`: `Set<NativeNodeId>`
  - `removedNodeIds`: `Set<NativeNodeId>`
  - `frameChangedNodeIds`: `Set<NativeNodeId>`
  - `propertyChangedNodeIds`: `Set<NativeNodeId>`
  - `eventChangedNodeIds`: `Set<NativeNodeId>`
  - `structureChangedParentIds`: `Set<NativeNodeId>`
  - `isFullRebuild`: `bool` (indicates full-tree fallback)
- Define `NativeChangeSetBuilder` for mutable accumulation.
- Provide `NativeChangeSet.empty` and `NativeChangeSet.full`.

#### [MODIFY] [tree.dart](file:///Users/binemmanuel/Projects/natively%20(antigravity)/packages/natively_native_model/lib/src/tree.dart)
- Add structural sharing constructor / updater `NativeTreeSnapshot.updated(...)` to create new snapshots by reusing unchanged `NativeNode` instances and collections.
- Ensure previous committed snapshots remain strictly immutable and isolated.

#### [MODIFY] [natively_native_model.dart](file:///Users/binemmanuel/Projects/natively%20(antigravity)/packages/natively_native_model/lib/natively_native_model.dart)
- Export `change_set.dart`.

---

### 2. `natively_engine` (Reconciliation, Queue, Diff, and Flush Pipeline)

#### [MODIFY] [dirty_queue.dart](file:///Users/binemmanuel/Projects/natively%20(antigravity)/packages/natively_engine/lib/src/dirty_queue.dart)
- Replace linear-scan `List<Element>` with depth-bucketed queue using `SplayTreeMap<int, ListQueue<Element>>`.
- Maintain `_scheduled` set for $O(1)$ duplicate coalescing.
- Achieve $O(n \log D)$ total flush time (where $D \le \text{tree depth} \ll n$) instead of $O(n^2)$.
- Preserve shallower-first depth ordering and same-depth FIFO order.
- Safely handle elements unmounted or cleaned by ancestor rebuilds.
- Safely handle reparented elements whose depth changed while queued.

#### [NEW] [metrics.dart](file:///Users/binemmanuel/Projects/natively%20(antigravity)/packages/natively_engine/lib/src/metrics.dart)
- Define `EngineMetrics` for lightweight, optional operation tracking:
  - `elementsRebuilt`
  - `layoutNodesLaidOut`
  - `nativeNodesMaterialised`
  - `nativeNodesInspectedByDiff`
  - `mutationsProduced`
- Zero overhead when disabled (`null`).

#### [MODIFY] [materializer.dart](file:///Users/binemmanuel/Projects/natively%20(antigravity)/packages/natively_engine/lib/src/materializer.dart)
- Add `NativeMaterializationResult` holding `NativeTreeSnapshot snapshot` and `NativeChangeSet changeSet`.
- Extend `NativeTreeMaterializer` with `materialiseIncremental({required Element rootElement, required NativeTreeSnapshot previous})`, defaulting to full materialisation for backwards compatibility.
- Update `DelegateNativeTreeMaterializer` to support incremental callbacks.

#### [MODIFY] [diff.dart](file:///Users/binemmanuel/Projects/natively%20(antigravity)/packages/natively_engine/lib/src/diff.dart)
- Retain canonical full `diff()` as the correctness oracle and fallback.
- Extend `diff()` with optional `NativeChangeSet? changeSet` and `EngineMetrics? metrics`.
- When `changeSet` is provided and not full rebuild:
  - Only inspect affected nodes: added, removed, frame-changed, property-changed, event-changed, and structure-changed parents.
  - Skip scanning thousands of unaffected nodes.
  - Produce the exact same 9 canonical mutation stages in deterministic order according to `docs/MUTATION_ORDERING.md`.

#### [MODIFY] [engine.dart](file:///Users/binemmanuel/Projects/natively%20(antigravity)/packages/natively_engine/lib/src/engine.dart)
- Update `NativelyEngine` to:
  - Accept optional `EngineMetrics? metrics`.
  - Check phase invalidation flags: if no elements dirty, no layout dirty, and no native changes, return `MutationBatch.empty` in $O(1)$ without full materialisation or diff.
  - Utilize `materialiseIncremental` and pass `changeSet` to `differ.diff`.
  - Maintain committed snapshot advancing only on successful atomic commit.

#### [MODIFY] [natively_engine.dart](file:///Users/binemmanuel/Projects/natively%20(antigravity)/packages/natively_engine/lib/natively_engine.dart)
- Export `metrics.dart` and updated materializer types.

---

### 3. Documentation & Governance Specifications

#### [MODIFY] [docs/PERFORMANCE_ARCHITECTURE.md](file:///Users/binemmanuel/Projects/natively%20(antigravity)/docs/PERFORMANCE_ARCHITECTURE.md)
- Complete the canonical performance architecture specification covering all 18 required sections:
  1. Performance goal
  2. Central proportional-work invariant
  3. Known performance risks & audit table
  4. Incremental invalidation model
  5. Structural sharing strategy
  6. Virtual native tree / flattening requirement
  7. Dirty scheduler complexity ($O(n \log D)$)
  8. Native diff strategy (incremental diffing)
  9. Full-diff correctness oracle
  10. Materialisation strategy
  11. Mutation batching requirement
  12. Future FFI transport requirements (Phase 4 batch contract, no per-mutation FFI calls, binary ABI)
  13. Future measurement caching/batching requirements (Phase 6 text measurement)
  14. Future list virtualization requirement (Phase 7+)
  15. Benchmark philosophy
  16. Deterministic performance invariants
  17. Accepted current limitations
  18. Performance work intentionally deferred
- Update the permanent numbered Risk Register (PERF-001 through PERF-010) recording before/after statuses.

#### [MODIFY] [docs/ROADMAP.md](file:///Users/binemmanuel/Projects/natively%20(antigravity)/docs/ROADMAP.md)
- Formally document the `Pre-Phase-4 Performance Architecture Gate` between Phase 3 and Phase 4.

#### [MODIFY] [docs/DOCUMENTATION_MAP.md](file:///Users/binemmanuel/Projects/natively%20(antigravity)/docs/DOCUMENTATION_MAP.md)
- Add `docs/PERFORMANCE_ARCHITECTURE.md` to the documentation index.

---

### 4. Benchmark Area (`benchmark/`)

#### [NEW] [benchmark/README.md](file:///Users/binemmanuel/Projects/natively%20(antigravity)/benchmark/README.md)
- Document benchmark execution instructions, methodology, hardware considerations, and how wall-clock benchmarks differ from CI deterministic invariant tests.

#### [NEW] [benchmark/dirty_queue_benchmark.dart](file:///Users/binemmanuel/Projects/natively%20(antigravity)/benchmark/dirty_queue_benchmark.dart)
- Benchmark dirty element scheduling across 1, 100, 1,000, and 10,000 elements.

#### [NEW] [benchmark/native_diff_benchmark.dart](file:///Users/binemmanuel/Projects/natively%20(antigravity)/benchmark/native_diff_benchmark.dart)
- Benchmark native diffing across 100, 1,000, 5,000, and 10,000 nodes for:
  - No changes
  - 1 property changed
  - 1 frame changed
  - 1% nodes changed
  - 10% nodes changed
  - Sibling reorder
  - Subtree insertion
  - Subtree removal

#### [NEW] [benchmark/run_all.dart](file:///Users/binemmanuel/Projects/natively%20(antigravity)/benchmark/run_all.dart)
- Unified benchmark runner script.

---

### 5. Automated Tests

#### [NEW] [packages/natively_engine/test/performance_invariants_test.dart](file:///Users/binemmanuel/Projects/natively%20(antigravity)/packages/natively_engine/test/performance_invariants_test.dart)
- Deterministic invariant tests:
  1. Large dirty queue scaling (1,000 and 5,000 elements, verified to be non-quadratic).
  2. Incremental 1-property update visits only affected node (`metrics.nativeNodesInspectedByDiff == 1`).
  3. Incremental 1-frame update produces only `SetFrameMutation` without node recreation.
  4. Unchanged large native tree (1,000 nodes) produces zero mutations and inspects zero nodes.
  5. Structural sharing: unchanged nodes are identical instances across snapshots.
  6. Committed snapshot remains immutable after updates.
  7. Property clearing (`NativeValue.nullValue()`) produces canonical reset mutation.
  8. Layout-only virtual nodes (Padding, Center, SizedBox) produce no `NativeNode` identity.

#### [NEW] [packages/natively_engine/test/diff_equivalence_test.dart](file:///Users/binemmanuel/Projects/natively%20(antigravity)/packages/natively_engine/test/diff_equivalence_test.dart)
- Full-diff oracle vs Incremental-diff equivalence suite:
  1. Single property change: incremental result == full diff result.
  2. Multiple property changes: incremental result == full diff result.
  3. Frame changes: incremental result == full diff result.
  4. Event additions / removals: incremental result == full diff result.
  5. Sibling reordering: incremental result == full diff result.
  6. Subtree insertion: incremental result == full diff result.
  7. Subtree removal: incremental result == full diff result.
  8. Reparenting across retained parents: incremental result == full diff result.
  9. Randomized tree transformation fuzzing test (fixed seed, deterministic verification that incremental == full diff across 200 random operations).

---

## Verification Plan

### Automated Tests
- Format check: `dart run tool/format.dart --check`
- Static analysis: `dart analyze --fatal-infos`
- Module boundary check: `dart run tool/verify_architecture.dart`
- Hygiene validation: `dart run tool/verify_hygiene.dart`
- All unit, integration, and conformance suites: `./tool/verify.sh`
- Package-specific tests: `dart test packages/natively_engine`
- Dedicated invariant tests: `dart test packages/natively_engine/test/performance_invariants_test.dart`
- Dedicated equivalence tests: `dart test packages/natively_engine/test/diff_equivalence_test.dart`
- Benchmark harness execution: `dart run benchmark/run_all.dart`
- Git hygiene: `git --no-pager diff --check` and `git status`

### Performance Risk Register Exit Status
- Every PERF-* risk reviewed and updated (PERF-001, PERF-002, PERF-005, PERF-008, PERF-010 addressed; PERF-003, PERF-004, PERF-006, PERF-007, PERF-009 documented and protected).
