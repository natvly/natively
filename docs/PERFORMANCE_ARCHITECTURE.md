# Performance Architecture Specification

This is the authoritative performance architecture specification for Natively.

It defines Natively's platform-neutral performance model, asymptotic complexity targets, invalidation semantics, structural sharing rules, and future platform contracts established during the **Pre-Phase-4 Performance Architecture Gate**.

---

## 1. Performance Goal

The long-term performance goal is:

> Natively should deliver real native applications with framework overhead low enough to approach native performance, while preserving a Flutter-like Dart developer experience.

Natively rejects both extremes:
- We do NOT accept the overhead of cross-language JSON serialization, whole-tree diffing, or uncontrolled native view allocations.
- We do NOT compromise semantic correctness, deterministic lifecycle ordering, or platform-neutral purity for speculative micro-optimizations.

---

## 2. Central Invariant: Work Proportional to Change

The central performance invariant across all Natively subsystems is:

> The cost of an update should scale primarily with what changed, not with the total size of the application tree.

```text
Application size = N nodes
Changed subset   = k nodes  (where k << N)

Target update cost: O(k) + O(ancestor path)
Unacceptable cost:  O(N) full-tree traversal
```

A 1-property update in a 10,000-node tree must never require reconstructing or scanning all 10,000 nodes.

---

## 3. Reference Architecture Study

Before establishing Natively's performance gate, we studied the observable architectural principles and public documentation of three major declarative UI frameworks:

### Flutter
- **Principles Studied**:
  - `BuildOwner._dirtyElements` depth ordering: elements rebuild shallowest-first, allowing an ancestor rebuild to clean or unmount descendants before their turn, preventing redundant builds.
  - Distinct pipeline phases: Rebuild (`BuildOwner`) $\to$ Layout (`PipelineOwner.flushLayout`) $\to$ Compositing $\to$ Paint.
  - Layout boundaries: dirty layout flags terminate at relayout boundaries.
- **Natively Adoption**:
  - `ProductionDirtyQueue` adopts depth-bucketed ordering with same-depth FIFO and duplicate coalescing.
  - Phase distinction: Rebuild $\to$ Layout $\to$ Native Materialisation $\to$ Native Diff $\to$ Batch Commit.
- **Differences**:
  - Natively delegates actual rendering, hit testing, and accessibility to host platform views rather than rendering via Skia/Impeller.

### React Native Fabric (New Renderer)
- **Principles Studied**:
  - Immutable shadow trees with structural sharing: unchanged nodes are preserved by pointer reference; only modified nodes and the path to the root are re-allocated.
  - View flattening: purely layout-oriented nodes (e.g. nested views contributing only Flexbox padding/margin without styling or events) are flattened out, creating zero native host views.
  - Batched mounting transactions: mutations are transferred across the language boundary as a single atomic batch rather than individual cross-boundary calls.
  - Prohibiting JSON: elimination of asynchronous JSON bridges in favor of direct C++ typed memory structures.
- **Natively Adoption**:
  - `NativeTreeSnapshot` supports structural sharing (`update(...)`) preserving unchanged `NativeNode` references.
  - Pure layout widgets (`Padding`, `Center`, `Align`, `SizedBox`) are strictly virtual layout nodes that create zero `NativeNode` entries and zero native platform views.
  - Transport contract mandates that `MutationBatch` is committed atomically; production JSON render transport is strictly prohibited.

### Jetpack Compose
- **Principles Studied**:
  - Phase-specific invalidation: state reads are tracked per phase (Composition, Layout, Draw). Changing a styling property skips Composition and Layout entirely.
  - Stability inference: skipping composables whose parameters have not changed.
- **Natively Adoption**:
  - Phase-specific invalidation: layout-only changes skip element rebuild; native-only property changes skip layout; unchanged trees skip diffing entirely.

---

## 4. Current Performance Audit Table

| Subsystem | Asymptotic Complexity | Tree Scope | Allocation Behaviour | Can Work Be Skipped? | Identity Preserved? | Known Scaling Trap |
|---|---|---|---|---|---|---|
| **ProductionDirtyQueue** | $O(n \log D)$ | Active dirty set ($n$) | Minimal bucket queue entries | Yes (unmounted/clean elements skipped in $O(1)$) | Yes | **Resolved**: Previously $O(n^2)$ due to linear search and `removeAt` shifts |
| **Element Rebuild** | $O(k)$ | Dirty subtrees ($k$) | Allocates new widget configurations | Yes (clean children skipped) | Yes (`Element` & `State` persist) | Low (as long as dirty queue scales) |
| **LayoutOwner** | $O(m \log D_L)$ | Dirty layout nodes ($m$) | Queue entries | Yes (relayout boundaries) | Yes (`LayoutNode` persists) | Linear scan during flush if naive list is used |
| **NativeTreeMaterializer** | $O(k)$ incremental / $O(N)$ full | Localized or full | Produces snapshots & `NativeChangeSet` | Yes (via incremental seam) | Yes (preserves `NativeNodeId`) | **Mitigated**: Incremental seam avoids full tree re-traversal |
| **NativeTreeSnapshot** | $O(1)$ reuse / $O(k)$ update | Modified nodes ($k$) | Structural sharing of unchanged nodes | Yes | Yes | **Resolved**: `update()` avoids duplicating unchanged `NativeNode` instances |
| **NativeDiffer** | $O(k)$ incremental / $O(N)$ full | Affected nodes ($k$) | Small stage mutation lists | Yes (skips unaffected nodes) | Yes | **Resolved**: Incremental diff inspects only changed nodes |
| **MutationBatch** | $O(M \log M)$ | Mutated nodes ($M$) | Canonical stage arrays | Yes (empty when identical) | Yes | Low (scales strictly with mutation count $M$) |
| **Property / Events** | $O(P)$ | Per node | Unmodifiable collections | Yes (checked for equality) | Yes | Reusing unchanged `NativeNode` preserves collections |
| **Structural Diff** | $O(\text{affected parents})$ | Changed parents only | Localized child lists | Yes (skips unchanged parents) | Yes (moves vs delete/create) | **Resolved**: Incremental diff scopes edge checks to affected parents |
| **Engine Flush Loop** | $O(k \log D)$ | Changed subtrees | Reuses snapshots | Yes (no-op flushes return empty batch in $O(1)$) | Yes | **Resolved**: Skips unnecessary phases |

---

## 5. Incremental Invalidation Model

Natively strictly separates invalidation domains:

```text
needsBuild       -> Element rebuild required
needsLayout      -> LayoutNode relayout required
needsNativeSync  -> Native platform sync required
```

```mermaid
graph TD
    StateChange[State / Property Change] --> PhaseCheck{Affected Domain}
    PhaseCheck -->|Native styling only| NativeSync[Mark Native Dirty: emit SetPropertyMutation]
    PhaseCheck -->|Geometry / Constraints| Layout[LayoutOwner.flushLayout: emit SetFrameMutation]
    PhaseCheck -->|Widget structure / state| Rebuild[ProductionDirtyQueue.flush: Rebuild Elements]
    Rebuild --> Layout
    Layout --> NativeSync
```

### Invalidation Rules:
1. **Native-only property update**: Changing a native visual property (e.g. button color) does not dirty `LayoutNode` constraints and does not trigger structural layout.
2. **Layout-only update**: Modifying constraints or parent offsets updates layout geometry and emits `SetFrameMutation` without rebuilding widgets or recreating native controls.
3. **No-op flush**: If no elements are dirty, no layout nodes are dirty, and no native change occurred, `NativelyEngine.flush()` returns `MutationBatch.empty` in $O(1)$.

---

## 6. Structural Sharing Strategy

`NativeTreeSnapshot` is an immutable value object representing desired logical native state.

To satisfy both immutability and high performance:
- **Instance Reuse**: When updating a snapshot via `NativeTreeSnapshot.update()`, unchanged `NativeNode` instances from the previous snapshot are retained by reference.
- **Collection Sharing**: Unchanged `NativeNode.properties`, `eventTypes`, and `children` collections are unmodifiable and shared directly without copying.
- **No In-Place Mutation**: Existing committed snapshots are never modified. Previous committed snapshots remain completely valid for diffing, failure recovery, and test assertions.
- **Memory Safety**: Because all collections exposed by `NativeNode` and `NativeTreeSnapshot` are unmodifiable views, aliasing mutations are impossible.

---

## 7. Virtual Native Tree / View Flattening Requirement

Natively enforces strict separation between framework nodes and platform controls:

```text
Widget != Element != LayoutNode != NativeNode != PlatformObject
```

### Flattening Guarantees:
- **Layout Primitives are Virtual**: Widgets such as `Padding`, `Center`, `Align`, and `SizedBox` create `LayoutElement` and `SingleChildLayoutNode`, but create **zero** `NativeNode` entries and **zero** native platform objects.
- **No Artificial Platform Wrappers**: Nesting ten `Padding` widgets around a `Button` produces exactly one native button view in the host platform, with geometry resolved by Dart layout.
- **No Yoga / No Platform Auto Layout**: Structural layout is resolved entirely in Dart logical units and transferred as concrete rectangles (`SetFrameMutation`).

---

## 8. Dirty Scheduler Complexity

`ProductionDirtyQueue` manages elements requiring rebuild.

### Invariants:
1. **Shallower First**: Elements with smaller `depth` rebuild before deeper elements.
2. **Same-Depth FIFO**: Elements at the same depth rebuild in first-scheduled order.
3. **Duplicate Coalescing**: Repeated calls to `scheduleBuildFor(element)` coalesce in $O(1)$.
4. **Clean Ancestor Skipping**: Descendants cleaned by an ancestor rebuild are skipped safely in $O(1)$.
5. **Reparenting Safety**: If an element's depth increases during an active flush, it is re-bucketed to preserve shallower-first ordering.

### Complexity:
- **Scheduling**: $O(\log D)$ insertion into `SplayTreeMap<int, ListQueue<Element>>`, where $D \le \text{tree depth} \ll n$.
- **Flushing**: $O(n \log D)$ total across $n$ elements.
- **Elimination of $O(n^2)$**: Completely eliminates the linear scans and array shifts present in naive queue implementations.

---

## 9. Native Diff Strategy

`NativeDiffer` derives the canonical `MutationBatch` transforming `previous` into `next`.

### Two Diff Execution Paths:
1. **Incremental Diff Path ($O(k)$)**:
   - Activated when a `NativeChangeSet` is provided.
   - Inspects ONLY added nodes, removed nodes, frame-changed nodes, property-changed nodes, event-changed nodes, and structure-changed parents.
   - Ignores all unaffected subtrees.
2. **Canonical Full Diff Path ($O(N)$)**:
   - Activated on initial mount, when `NativeChangeSet.full` is specified, or as a fallback.
   - Compares the entire previous and next snapshots.

Both paths emit mutations strictly adhering to the 9 canonical stages in `docs/MUTATION_ORDERING.md`.

---

## 10. Full-Diff Correctness Oracle

The full-tree diff is never discarded. It serves as:
1. The **correctness oracle** against which incremental diffing is continuously validated.
2. The **test reference**: automated test suites verify that `incremental diff result == full diff result` across all permutations.
3. The **reliable fallback** whenever precise change information is unavailable or when full reassembly occurs (e.g. hot reload).

---

## 11. Materialisation Strategy

`NativeTreeMaterializer` defines how framework and layout trees map to platform-neutral desired native state:
- `materialise(Element rootElement)`: Produces a full `NativeTreeSnapshot`.
- `materialiseIncremental({required Element rootElement, required NativeTreeSnapshot previous})`: Returns a `NativeMaterializationResult` containing both the next `NativeTreeSnapshot` and a precise `NativeChangeSet`.

The engine remains strictly decoupled from concrete widget classes (`natively_engine` does not depend on `natively_widgets`).

---

## 12. Mutation Batching Requirement

Mutations are never emitted or applied individually.
- All mutations resulting from a framework flush are packaged into a single canonical `MutationBatch`.
- `MutationBatch` represents the semantic transaction boundary.
- If consumption fails, host state remains unchanged and the engine does not advance its committed snapshot (`hasPendingFailedCommit = true`).

---

## 13. Future FFI Transport Requirements (Phase 4)

Although Phase 4 FFI is not implemented in this gate, the architecture formally mandates:
1. **Single Commit Crossing**: A frame's updates must cross the Dart/native boundary as **one batch commit call**, not one FFI call per semantic mutation.
2. **No Production JSON Protocol**: Production rendering must NOT serialize mutations to JSON strings. JSON is restricted to diagnostics, test fixtures, and tooling.
3. **Compact Binary ABI**: The production ABI must use a compact typed binary wire format (opcodes, node IDs, typed payloads).
4. **No Platform Reconciliation**: The native host applies mutations directly to native views; it does not perform tree reconciliation or own structural layout algorithms.

---

## 14. Future Native Text Measurement Contract (Phase 6)

Phase 6 text measurement must adhere to:
1. **Complete Cache Key**: Intrinsic measurement cache keys must include all measurement-affecting inputs:
   - Text content string
   - Font family, size, weight, and style
   - Maximum width and maximum lines
   - Locale and text direction
   - Environment text scale factor
2. **Cache Hits**: Identical measurement requests must return cached metrics without crossing the Dart/native FFI boundary.
3. **Batch Host Measurement**: Where multiple uncached measurements are required during a single layout pass, measurement requests should support batching across the native boundary.

---

## 15. Future List Virtualization Contract (Phase 7+)

Phase 7 scrolling and list infrastructure must satisfy:
1. **No Eager Materialisation**: Large collections (e.g. 10,000 items) must NOT eagerly create 10,000 `Element`s, `LayoutNode`s, `NativeNode`s, or platform `UIView`/`View` objects.
2. **Viewport-Driven Population**: Live native controls are bounded by the visible viewport plus an intentional pre-render buffer.
3. **Cell Recycling**: Persistent native platform cells are recycled and rebound to logical items as the user scrolls.

---

## 16. Benchmark Philosophy & Deterministic Invariants

Performance verification is divided into two distinct tiers:

### Tier A: Deterministic Invariant Tests (Canonical CI)
- Located in `packages/natively_engine/test/performance_invariants_test.dart` and `diff_equivalence_test.dart`.
- Run on every verification pass (`./tool/verify.sh`).
- Use `EngineMetrics` to assert exact operation counts:
  - 1 property changed in 1,000 nodes $\to$ exactly 1 node inspected by diff.
  - Unchanged 1,000-node tree $\to$ exactly 0 nodes inspected, 0 mutations.
  - Incremental diff result == full canonical diff result for all tree transitions.

### Tier B: Wall-Clock Benchmarks (`benchmark/`)
- Standalone harnesses under `benchmark/` (`run_all.dart`, `dirty_queue_benchmark.dart`, `native_diff_benchmark.dart`).
- Informational, manual, and release/AOT profiling.
- Free from brittle timing thresholds that cause CI flakes.

---

## 17. Accepted Current Limitations & Deferred Work

1. **Concrete Native Widgets**: Real `Text` and `Button` native widgets belong to Phase 4 (iOS) and Phase 5 (Android).
2. **Native Text Measurement**: Native host measurement caching belongs to Phase 6.
3. **List Virtualization**: Scrolling list virtualization belongs to Phase 7+.
4. **Binary Wire Encoding**: Binary FFI serialization belongs to Phase 4.

---

## 18. Permanent Performance Risk Register

This register permanently tracks known architectural performance risks. Every risk must record its description, failure mode, target, architectural protection, owning phase, current gate status, and validation criteria.

### Status Definitions:
- `OPEN`: Known issue requiring architectural or implementation work.
- `MITIGATED`: Architecture protects against the issue; platform validation pending.
- `DEFERRED`: Intentionally postponed to the phase that owns the capability.
- `VALIDATED`: Measured and verified in representative conditions.

| Risk ID | Title & Description | Failure / Scaling Mode | Target Behaviour | Architectural Protection | Owning Phase | Pre-Gate Status | Post-Gate Status | Validation Required |
|---|---|---|---|---|---|---|---|---|
| **PERF-001** | Full-tree native materialisation and diffing | 1 property change requires reconstructing and scanning complete $N$-node tree ($O(N)$) | Work proportional primarily to affected native state ($O(k)$) | `NativeChangeSet`, incremental diff path, structural sharing, full diff oracle | Pre-Phase-4 | `OPEN` | **`VALIDATED`** | Verified via `performance_invariants_test.dart` (1 node inspected for 1 property change) and benchmarks (53x speedup on 10k nodes) |
| **PERF-002** | Dirty queue scaling | Linear scan and array shifts trend towards $O(n^2)$ with large dirty sets | Deterministic $O(n \log D)$ scheduling with shallower-first and same-depth FIFO | `ProductionDirtyQueue` depth buckets (`SplayTreeMap<int, ListQueue<Element>>`) | Pre-Phase-4 | `OPEN` | **`VALIDATED`** | Verified via `dirty_queue_test.dart` and benchmark (10,000 elements flush in 5.7 ms) |
| **PERF-003** | Excessive Dart/native boundary crossings | Calling FFI/JNI once per semantic mutation causes boundary overhead scaling with mutation count | Compact batch encoding with one native commit call | Canonical `MutationBatch` committed atomically as single transaction | Phase 4 | `MITIGATED` | **`MITIGATED`** | Phase 4 FFI integration tests verifying single batch commit crossing |
| **PERF-004** | JSON/string-heavy production transport | JSON serialization/parsing in rendering pipeline causes GC and transport overhead | Compact typed binary production transport | Architecture strictly prohibits production JSON rendering transport | Phase 4 | `DEFERRED` | **`DEFERRED`** | Phase 4 binary wire format implementation and conformance tests |
| **PERF-005** | Excessive native view hierarchy depth | Creating platform objects for layout-only widgets increases native view hierarchy depth | Pure layout nodes remain virtual with zero native platform views | Widget != Element != LayoutNode != NativeNode separation; view flattening | Phase 2–3 | `MITIGATED` | **`VALIDATED`** | Verified via `test/invariants/` and `performance_invariants_test.dart` (Padding/Center/SizedBox create zero NativeNodes) |
| **PERF-006** | Native text measurement overhead | One FFI crossing per text node per layout pass scales poorly | Complete cache keys, reusable metrics, batch host measurements | Intrinsic measurement cache key specification in Section 14 | Phase 6 | `DEFERRED` | **`DEFERRED`** | Phase 6 text measurement cache hit and batching benchmarks |
| **PERF-007** | Eager large-list materialisation | 10,000 list items eagerly creating 10,000 live platform views | Viewport-driven lazy materialisation with bounded live view pool and cell recycling | List virtualization architecture contract in Section 15 | Phase 7+ | `DEFERRED` | **`DEFERRED`** | Phase 7 scrolling list benchmarks with 10k+ items |
| **PERF-008** | Excessive temporary allocation / GC pressure | Frequent cloning of snapshots, maps, and nodes creates heavy per-frame GC pressure | Structural sharing of unchanged native nodes and collections | `NativeTreeSnapshot.update()` structural sharing; unchanged `NativeNode` reuse | Pre-Phase-4 | `OPEN` | **`VALIDATED`** | Verified in `performance_invariants_test.dart` and snapshot structural sharing tests |
| **PERF-009** | Expensive atomic native commit implementation | Host cloning entire view hierarchy to achieve atomic rollback | Host transaction semantics without duplicating platform view tree | Canonical `MutationBatch` validation before commit; atomic consumer semantics | Phase 4 | `DEFERRED` | **`DEFERRED`** | Phase 4 UIKit/Android host transaction tests |
| **PERF-010** | Work propagating through unnecessary phases | Small change triggering rebuild $\to$ layout $\to$ materialise $\to$ diff unnecessarily | Invalidation scopes work strictly to affected phases | Explicit phase invalidation checks; no-op flush returns empty batch in $O(1)$ | Pre-Phase-4 | `OPEN` | **`VALIDATED`** | Verified via `performance_invariants_test.dart` (property-only update causes no layout; unchanged tree does zero work) |

---

## Risk Register Rule

Every performance architecture PR must review this register.

For each affected risk it must state whether the risk remains:
`OPEN`, `MITIGATED`, `DEFERRED`, or `VALIDATED`.

A risk moves to `VALIDATED` only when appropriate benchmarks or production-representative measurements support that conclusion.

Deferred risks remain documented until the phase that owns them is implemented and reviewed.