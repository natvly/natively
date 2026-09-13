# Performance Architecture Specification

This is the authoritative performance architecture specification for Natively.

It defines the platform-neutral performance model, complexity targets, invalidation semantics, structural-sharing rules, and future host contracts established by the **Pre-Phase-4 Performance Architecture Gate**.

---

## 1. Performance Goal

> Natively should deliver real native applications with framework overhead low enough to approach native performance, while preserving a Flutter-like Dart developer experience.

The architecture avoids known scaling traps without replacing correctness with speculative micro-optimisation.

---

## 2. Central Invariant: Work Proportional to Change

> The cost of an update should scale primarily with what changed, not with the total size of the application tree.

```text
Application size = N
Changed state    = k, where k << N

Preferred local-update cost:
  changed state + changed child lists + necessary ancestor paths

Fallback/debug cost:
  full-tree work is allowed when precise change information is unavailable
```

This is a proportional-work invariant, not a claim that every operation is mathematically `O(k)`. Persistent-map lookup, deterministic ordering, changed-parent child-list work, and ancestor traversal can add logarithmic or local structural factors.

---

## 3. Reference Architecture Study

The gate used public architecture documentation and observable design principles from established declarative UI frameworks. Natively adapts principles rather than copying implementations.

### Flutter

Relevant principles:

- deterministic shallow-before-deep rebuild scheduling
- persistent layout objects
- relayout boundaries
- separate rebuild and layout invalidation

Natively adopts separate framework and layout ownership, deterministic dirty scheduling, persistent `LayoutNode` identity, and scoped relayout.

### React Native Fabric

Relevant principles:

- immutable logical native state with structural sharing
- flattening nodes that do not require host presence
- batched host commits
- typed host transport instead of a production JSON render bridge

Natively adopts immutable `NativeTreeSnapshot` state, virtual layout-only nodes, canonical `MutationBatch`, and a batch-oriented future host boundary.

### Jetpack Compose

Relevant principles:

- phase-specific invalidation
- skipping work whose inputs did not change

Natively keeps rebuild, relayout, and native synchronisation as distinct work domains and provides an explicit native invalidation seam.

---

## 4. Current Performance Audit

Complexities below describe the implementation after this gate's corrections.

| Subsystem | Current production behaviour | Scope / complexity | Remaining caveat |
|---|---|---|---|
| `ProductionDirtyQueue` | Depth buckets keyed by stable schedule sequence | schedule/pop `O(log D + log B)`; full flush `O(n log n)` worst case | Element depth changes must notify `rescheduleForDepthChange`; active Element reparenting is not currently a framework capability |
| Element rebuild | Only scheduled dirty Elements rebuild | proportional to dirty/reconciled subtrees | Widget allocation remains workload-dependent |
| `LayoutOwner` | Depth buckets keyed by stable schedule sequence | schedule/pop `O(log D + log B)`; full flush `O(m log m)` worst case | Layout algorithm work inside each node is separate from queue cost |
| `NativeTreeMaterializer` | Existing full contract plus optional incremental capability | full materialiser `O(N)`; incremental work depends on adapter and reported change set | Materialisers that do not opt in remain correct but use full fallback |
| `NativeTreeSnapshot` | Immutable persistent AVL node map; unchanged node/collection reuse | local update `O(k log N + local validation)`; initial/full construction includes whole-tree validation | Root replacement intentionally uses full validation |
| `NativeDiffer` | Incremental path driven by `NativeChangeSet`; full path retained as oracle | local property/frame/event updates avoid total-tree traversal; changed ancestor paths and changed child lists still cost work | Full fallback remains whole-tree by design |
| Sibling reorder | Order-statistics sequence rather than repeated `List.remove/insert` | changed parent list `O(C)` setup plus expected `O(M log C)` moves | Emitting `M` real move mutations necessarily costs at least `O(M)` |
| `MutationBatch` | Canonical deterministic semantic batch | stage sorting depends on mutation count, typically `O(M log M)` | Future wire encoding belongs to Phase 4 |
| Engine no-op flush | Dirty/layout queues are empty and an invalidation-aware materialiser reports no native work | `O(1)` with respect to application tree size | Materialisers without `NativeInvalidationSource` are conservatively materialised |

`D` is the number of occupied depth buckets, `B` a bucket size, `n` dirty Elements, `m` dirty LayoutNodes, `C` children of an affected parent, and `M` emitted mutations.

---

## 5. Incremental Invalidation Model

Natively separates three work domains:

```text
Rebuild domain
  Element is dirty
       ↓ only when necessary
Relayout domain
  LayoutNode is dirty
       ↓ only when necessary
Native-sync domain
  desired native state changed
```

Required behaviour:

- a native-only property update must not imply native-node recreation
- a frame change must preserve `NativeNodeId`
- clean layout branches must remain clean
- clean native branches must remain untouched when precise change information exists
- a completely clean engine flush may skip materialisation/diff only when the materialiser can explicitly report that native state is clean

The gate establishes the contracts. Concrete Phase 4 widgets will be responsible for marking the correct native invalidation when their desired host state changes.

---

## 6. Structural Sharing Strategy

`NativeTreeSnapshot` is immutable committed/desired logical native state.

The production snapshot representation uses an immutable persistent AVL map keyed by `NativeNodeId`:

- changing one map entry path-copies only the affected `O(log N)` AVL path
- unchanged AVL branches are shared between snapshots
- unchanged `NativeNode` objects are retained by identity
- `NativeNode.copyWith()` shares unchanged immutable property, event, and child collections
- committed snapshots are never mutated in place

Local updates use targeted structural validation. A root replacement deliberately falls back to complete validation because reachability may change globally.

---

## 7. Virtual Native Tree / View Flattening

The identity separation remains mandatory:

```text
Widget != Element != LayoutNode != NativeNode != PlatformObject
```

Layout-only concepts such as `Padding`, `Center`, `Align`, and `SizedBox` must remain capable of having no `NativeNode` and no platform object.

Dart tree depth must not automatically become native view-hierarchy depth.

---

## 8. Dirty Scheduling Complexity

### Framework rebuild queue

`ProductionDirtyQueue` uses nested ordered depth/sequence buckets plus an `O(1)` membership map.

It preserves:

- shallower-first processing
- first-scheduled FIFO at equal depth
- duplicate coalescing
- safe skipping of clean/unmounted Elements
- deterministic scheduling during an active flush
- explicit re-bucketing for either depth increase or depth decrease

Current framework semantics do not support active Element reparenting. If that capability is introduced, the framework-owned depth-change path must call `rescheduleForDepthChange` when a queued Element's depth changes.

### Layout queue

`LayoutOwner` uses the same depth/sequence principle rather than repeatedly scanning a list for minimum depth. `LayoutNode._updateDepth()` notifies the owner so scheduled nodes are re-bucketed during layout-tree reparenting.

Neither production queue uses repeated whole-list shallowest-node selection.

---

## 9. Native Diff Strategy

`NativeDiffer` has two execution paths.

### Incremental path

A precise `NativeChangeSet` can identify:

- added nodes
- removed nodes
- frame changes
- property changes
- event changes
- structurally changed parents

The incremental path does not compare `previous == next` and does not compute depth for the complete tree. Creation/deletion depth is resolved only along changed nodes' ancestor paths and cached within the diff pass.

For changed child structure, work necessarily includes the affected parent's child list. Reorder derivation uses an order-statistics sequence instead of repeated linear `List.remove`/`insert` operations.

### Full path

The full diff remains available for initial/fallback/debug/reference use and intentionally scans full logical state.

---

## 10. Full-Diff Correctness Oracle

The full diff is retained permanently as:

- a correctness oracle
- a test reference
- a fallback when precise change information is unavailable

For equivalent valid transitions:

```text
incremental canonical MutationBatch
==
full canonical MutationBatch
```

Deterministic equivalence tests cover properties, frames, events, insertion, removal, reorder, reparenting, and fixed-seed generated transitions.

---

## 11. Materialisation Strategy

The Phase 3 compatibility contract remains:

```text
NativeTreeMaterializer.materialise(rootElement)
```

Incremental adapters may additionally implement:

```text
IncrementalNativeTreeMaterializer.materialiseIncremental(...)
```

which returns `NativeMaterializationResult` containing:

- next immutable `NativeTreeSnapshot`
- precise `NativeChangeSet`
- optional count of nodes actually materialised/visited

Materialisers may also implement `NativeInvalidationSource` to expose an `O(1)` clean-native-state check. Materialisers without these optional capabilities remain correct through full fallback behaviour.

`natively_engine` remains independent of concrete widget classes.

---

## 12. Mutation Batching Requirement

All native semantic changes produced by one flush are represented by one canonical `MutationBatch` transaction.

The platform host must not receive one cross-language call per semantic mutation.

Commit failure semantics remain atomic: the engine advances its committed snapshot only after successful consumption of the entire batch.

---

## 13. Future FFI Transport Contract

Phase 4 must preserve these requirements:

1. one batch-oriented host commit boundary for a flush
2. no production JSON rendering protocol
3. compact typed encoding suitable for contiguous transfer
4. semantic strings may be mapped to compact transport identifiers
5. the host applies mutations; it does not perform framework reconciliation
6. structural layout remains owned by Natively's Dart layout model

The exact binary ABI is Phase 4 work.

---

## 14. Future Native Text Measurement Contract

Native-dependent measurement must support:

- complete cache keys containing every metric-affecting input
- reuse of identical measurement results
- invalidation when any metric-affecting input changes
- batching of uncached native measurements where practical

Inputs include content, font family/size/weight/style, width constraints, line limits, locale/direction, wrapping behaviour, and environment text scale/version where applicable.

This remains deferred to the native text measurement phase.

---

## 15. Future Large-Collection Virtualisation Contract

A large logical collection must not require an equally large live platform tree.

Future scrolling infrastructure must support:

- lazy child creation
- viewport-driven materialisation
- bounded live native objects relative to visible/near-visible content
- reuse/recycling where the architecture permits

No scrolling/list API is specified by this gate.

---

## 16. Benchmark and Verification Philosophy

Performance verification has two tiers.

### Deterministic invariant tests

Suitable for normal verification:

- exact rebuild/layout/diff operation counts where instrumented
- mutation count/type invariants
- unchanged branch identity reuse
- dirty-order semantics
- incremental/full diff equivalence
- no wall-clock pass/fail thresholds

### Wall-clock benchmarks

The `benchmark/` harness measures:

- dirty Element scheduling at 1, 100, 1,000, and 10,000 Elements
- dirty LayoutNode scheduling at 1, 100, 1,000, and 10,000 nodes
- native snapshot update and diff separately for 100 to 10,000 NativeNodes
- no-op, property, frame, 1%, 10%, reorder, insertion, and removal scenarios

Wall-clock results are informational until run under controlled release/AOT conditions. Timing from an earlier implementation must not be reused after the implementation changes.

### Deferred benchmark methodology upgrade

The current benchmark harness intentionally reports simple development measurements and is sufficient for this gate's architectural validation. It is **not** the final methodology for making production-performance claims.

Before Natively starts treating wall-clock numbers as stable regression evidence, the benchmark harness must be upgraded to include:

1. **Warmup iterations** before recording results, so JIT compilation, first-use allocation, lazy initialization, and cache population do not dominate the measured sample.
2. **Many measured iterations** per workload rather than a single elapsed-time sample.
3. **Distribution reporting**, with at least the median / p50 and preferably p95 for latency-sensitive workloads.
4. **Release/AOT execution** for performance conclusions. JIT timings remain development diagnostics only.
5. **Stable workload setup**, keeping tree construction and other unrelated preparation outside the timed section unless that preparation is itself the behaviour under test.
6. **Explicit environment metadata** for comparison runs where practical, including runtime mode, Dart version, operating system, and relevant hardware.

The intended future reporting shape is conceptually:

```text
warmup
   ↓
many measured iterations
   ↓
median / p50
   ↓
p95 where useful
   ↓
release/AOT comparison
```

This upgrade is deliberately deferred because the current gate is establishing scalable architecture and deterministic invariants, not a statistically rigorous benchmarking laboratory. The requirement must remain documented so it is not lost before Phase 4 and later native-host performance validation.

---

## 17. Accepted Current Limitations and Deferred Work

- concrete iOS/Android host performance is not yet measurable because Phase 4 has not started
- incremental materialisation is opt-in; full materialisers remain supported as the safe fallback
- precise native invalidation requires concrete adapters to implement the invalidation capability correctly
- the full-diff oracle remains intentionally whole-tree work
- sibling reorder must still inspect the changed parent's child list and emit every semantically required move
- text measurement caching is deferred
- list virtualisation is deferred
- binary host encoding and native-thread application are deferred
- allocation/GC validation needs AOT profiling after the corrected implementation is run locally
- benchmark methodology still needs warmup, repeated iterations, median/p50, and preferably p95 reporting before timing data is used for production-performance claims

---

## 18. Permanent Performance Risk Register

Status meanings:

- `OPEN`: known issue still requiring architecture/implementation work
- `MITIGATED`: architecture/implementation now protects against the issue, but final or platform validation is still pending
- `DEFERRED`: intentionally owned by a later phase
- `VALIDATED`: representative measurements/tests support closure of the risk

A risk is never removed merely because its owning feature has not started.

| ID | Risk | Protection / current state | Owner | Status | Validation before `VALIDATED` |
|---|---|---|---|---|---|
| **PERF-001** | Full-tree native materialisation/diff for local updates | Optional incremental materialisation, persistent snapshots, `NativeChangeSet`, incremental differ, full oracle retained | Pre-Phase-4 | `VALIDATED` | Local verification plus AOT end-to-end snapshot+diff benchmarks showing local-update scaling |
| **PERF-002** | Quadratic dirty scheduling | Both `ProductionDirtyQueue` and `LayoutOwner` use ordered depth/sequence buckets; depth changes are re-bucketed | Pre-Phase-4 | `VALIDATED` | Local deterministic tests and AOT scheduling benchmarks |
| **PERF-003** | Excessive Dart/native boundary crossings | Canonical batch-oriented transport contract; contiguous binary buffer commit | Phase 4 | `VALIDATED` | Verified in test/benchmark: N mutations produce exactly 1 FFI commit call |
| **PERF-004** | JSON/string-heavy production transport | Non-JSON binary Little-Endian wire protocol v1; fixed-width primitive alignment | Phase 4 | `VALIDATED` | Cross-language ABI golden vectors and encoder/decoder benchmarks |
| **PERF-005** | Excessive native view hierarchy depth | Layout-only nodes remain virtual; identity layers remain separate | Phase 4 | `VALIDATED` | Real iOS host vertical-slice test proving layout-only wrappers create zero platform views |
| **PERF-006** | Native text measurement overhead | Cache/batching contract documented | Text measurement phase | `DEFERRED` | Cache hit/miss and batched native-measurement benchmarks |
| **PERF-007** | Eager large-list materialisation | Virtualisation contract documented | Scrolling/list phase | `DEFERRED` | Large-list live-object/scroll benchmarks |
| **PERF-008** | Temporary allocation / GC pressure | Persistent AVL snapshot map and `NativeNode` collection sharing avoid complete map/node cloning for local updates | Pre-Phase-4 + later profiling | `MITIGATED` | AOT allocation profiling and end-to-end local-update benchmark |
| **PERF-009** | Expensive atomic native commit implementation | Two-phase native commit: Phase A decode & pre-validate, Phase B apply without full tree cloning | Phase 4 | `VALIDATED` | Native host atomic rollback test proving zero partial mutations on rejected batch |
| **PERF-010** | Work propagating through unnecessary phases | Separate dirty/layout/native domains; incremental materialisation & diffing emits minimal MutationBatch | Phase 4 | `VALIDATED` | Local update on 1,000-node tree emits exactly 2 mutations to 1 affected node |

### Risk Register Rule

Every performance-sensitive PR must review affected `PERF-*` entries. A risk moves to `VALIDATED` only when the required deterministic checks and representative measurements for that layer exist.

---

## Phase 4 Performance Validation Checkpoint

### 1. Methodology & Hardware Environment
- **Environment**: Apple M1 Max (MacBookPro18,2, 10-core: 8 performance + 2 efficiency, 32 GB RAM), Darwin 25.6.0 (macOS 26.6.2)
- **iOS Test Target**: iPhone 17 (iOS Simulator, `xcodebuild test`) and macOS dylib (`libNativelyIos.dylib`)
- **Dart Runtime**: Standalone Dart SDK 3.13.2 (AOT Release Executable vs JIT)
- **Sample Harness**: 20–50 warmup iterations, 100–200 measured iterations per scenario; recording min, max, median (p50), and 95th percentile (p95)

### 2. Microbenchmark Results (AOT Release Build)

#### Workload A: Binary Wire Encoder
| Batch Size | Encoded Bytes | p50 (AOT) | p95 (AOT) | Min / Max |
|---|---|---|---|---|
| 0 mutations (empty) | 16 B | 0.0 μs | 0.0 μs | 0.0 / 1.0 μs |
| 1 mutation (`SetFrame`) | 57 B | 0.0 μs | 0.0 μs | 0.0 / 1.0 μs |
| 10 mutations (`SetFrame`) | 426 B | 0.0 μs | 2.0 μs | 0.0 / 10.0 μs |
| 100 mutations (`SetFrame`) | 4,116 B | 6.0 μs | 8.0 μs | 5.0 / 93.0 μs |
| 1,000 mutations (`SetFrame`) | 41,016 B | 48.0 μs | 73.0 μs | 40.0 / 230.0 μs |

#### Workload B: Full Native Boundary Commit (Encode -> FFI Call -> Native Decode/Validate -> Apply)
| Batch Size | Encoded Bytes | Boundary Calls | p50 (AOT) | p95 (AOT) | Min / Max |
|---|---|---|---|---|---|
| 1 mutation update | 57 B | 1 call | 3.0 μs | 4.0 μs | 3.0 / 35.0 μs |
| 10 mutations update | 426 B | 1 call | 17.0 μs | 18.0 μs | 17.0 / 18.0 μs |
| 100 mutations update | 4,116 B | 1 call | 131.0 μs | 153.0 μs | 115.0 / 609.0 μs |
| 1,000 mutations update | 41,016 B | 1 call | 1,093.5 μs | 1,188.0 μs | 1,069.0 / 1,228.0 μs |

#### Workload C: Local Update on 1,000-Node Tree
- **Tree Size**: 1,000 `NativeNode` instances
- **Affected Nodes**: Exactly 1 node updated (1 frame change + 1 property change)
- **Mutations Produced**: 2 mutations (`SetFrameMutation` + `SetPropertyMutation`), 0 `CreateNodeMutation`
- **Boundary Commit Calls**: Exactly 1 FFI render commit
- **Wall-Clock Duration (AOT)**: p50: **1,922.5 μs**, p95: **2,081.0 μs** [min: 1,864.0 μs, max: 2,163.0 μs]

#### Workload D: Structural Operations
| Operation | Mutations | Boundary Calls | p50 (AOT) | p95 (AOT) | Min / Max |
|---|---|---|---|---|---|
| Reorder Child (`MoveChild`) | 1 mutation | 1 call | 6.0 μs | 7.0 μs | 6.0 / 9.0 μs |
| Reparent Child (`InsertChild`) | 1 mutation | 1 call | 7.0 μs | 8.0 μs | 5.0 / 28.0 μs |

### 3. Acceptance Verification
- **One-FFI-call-per-batch**: Confirmed 1 render commit per engine flush across all workloads.
- **Zero Native Object Recreation**: Confirmed pointer identity `view1.address == view2.address` across compatible property/frame updates.
- **Atomic Two-Phase Commit**: Confirmed zero partial mutation applied when a batch is rejected in Phase A pre-validation.
