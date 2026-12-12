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

### Hot-path boundary rule

Performance-sensitive architecture must also obey this permanent rule:

> Do not place avoidable per-node, per-frame, or per-event cross-boundary work on a hot path when the same work can be cached, batched, coalesced, delegated to the native platform, or avoided entirely.

This applies to, at minimum:

- text measurement
- native mutations
- event delivery
- scrolling
- keyboard choreography
- animations
- large collections
- future package/plugin host integration

The rule does not mean “push everything native”. Ownership remains explicit:

```text
Dart owns:
  Widget/Element/State semantics
  reconciliation
  structural layout
  desired native state

Native owns, where explicitly admitted:
  actual platform objects
  native text shaping/measurement
  native scrolling mechanics
  keyboard/platform choreography
  continuous platform behaviour that would otherwise require avoidable
  per-frame round trips
```

Native ownership of a continuous platform capability must not silently transfer
Natively structural-layout or framework-state ownership to the host.

A feature is not considered performance-ready merely because it is functionally
correct. Its design must also demonstrate that the abstraction does not impose an
avoidable scaling or cross-boundary tax on the feature's hot path.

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

Primary-scroll selection is invalidated by its inputs, separately from native
membership. Candidate mount/removal/candidacy and managed AppBar mount/removal or
large-title changes invalidate the affected presentation boundary. Retained keyed
branch reordering inspects the moved branches for selection inputs after the
new child order is published. The boundary
reference survives logical detachment solely to notify the surviving route on
removal; it is not a second membership registry. Presentation roles are fixed for
an Element lifetime, so replacing a boundary reconciles its selection inputs
through their ordinary mount/removal events. A platform change invalidates all
routes; a metric-only context change does not invalidate primary selection.

Lazy range changes still request full native materialisation for membership
changes, but do not invalidate unrelated primary-scroll layout. A newly mounted
nested scroll validates the existing large-title restriction in its own first
layout; standard chrome does not reselect the outer candidate for nested churn.
See the [2026-10-23 measurements](tasks/stage_3_appbar_evidence/primary_scroll_invalidation_2026-10-23/README.md).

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

Native-dependent text measurement must preserve deterministic layout semantics
while avoiding avoidable native-boundary work.

From the point of view of Natively layout, intrinsic text measurement is a
synchronous dependency:

```text
layout needs text size
        ↓
resolve measurement
        ↓
continue/finalise layout
```

The public/internal layout contract must not require guessed geometry to be
mounted and corrected later through a naive asynchronous `Future<Size>` style
contract.

Synchronous layout semantics do **not** require one native call per `Text`.

The preferred execution model is:

```text
layout pass
    ↓
measurement cache lookup
    ├── hit → Size, no native call
    └── miss
          ↓
      collect requests
          ↓
      batch native measurement where practical
          ↓
      populate cache
          ↓
      continue or deterministically rerun affected layout work
```

Native-dependent measurement must support:

- complete cache keys containing every metric-affecting input
- reuse of identical measurement results
- cache hits that remain entirely in Dart
- invalidation when any metric-affecting input changes
- batching of uncached native measurements where practical
- explicit host-thread requirements
- deterministic mapping of batch results back to requesting text leaves
- failure/reentrancy behaviour that does not silently fall back to guessed metrics
- shared effective text-style resolution between measurement and rendering

Inputs include content, font family/size/weight/style, width constraints, line
limits, locale/direction, wrapping behaviour, and environment text scale/version
where applicable.

Text-style invalidation must distinguish between:

1. **measurement-affecting properties**, and
2. **render-only properties**.

For example:

```text
text changes
    → measurement invalidated

fontSize changes
    → measurement invalidated

available width changes
    → measurement invalidated

color changes
    → measurement remains valid
    → native render-property update only
```

A render-only style update must not trigger native remeasurement or structural
relayout solely because the style object changed.

Measurement and rendering must use the same effective native font/style
resolution. Separate conversion logic that can measure one effective style and
render another is prohibited.

The cache identity must be extensible to future environment inputs such as text
scale, directionality, locale, and platform typography generation without
requiring a redesign of the measurement architecture.

Native text measurement remains a **leaf capability**. UIKit and Android may
determine intrinsic text geometry, but they must not become authoritative for
Natively parent positioning, flex allocation, subtree geometry, or structural
layout.

Production character-count or average-character-width heuristics are prohibited.

Phase 6 implements this leaf capability via `CachedIntrinsicMeasurementService`, a bounded LRU cache, shared native style resolution, and batch-oriented binary FFI transport.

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

- iOS UIKit correctness is now exercised; representative UIKit/device performance and all Android work remain unvalidated
- incremental materialisation is opt-in; full materialisers remain supported as the safe fallback
- precise native invalidation requires concrete adapters to implement the invalidation capability correctly
- the full-diff oracle remains intentionally whole-tree work
- sibling reorder must still inspect the changed parent's child list and emit every semantically required move
- text measurement caching is deferred
- list virtualisation is deferred
- binary host encoding and iOS application are implemented; representative performance profiling remains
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
| **PERF-001** | Full-tree native materialisation/diff for local updates | Incremental materialisation, persistent snapshots, `NativeChangeSet`, incremental differ, precise layout-subtree frame invalidation, full structural oracle retained | Pre-Phase-4 + Phase 7 | `MITIGATED` | Local verification plus AOT end-to-end snapshot+diff benchmarks showing local-update scaling |
| **PERF-002** | Quadratic dirty scheduling | Both `ProductionDirtyQueue` and `LayoutOwner` use ordered depth/sequence buckets; depth changes are re-bucketed | Pre-Phase-4 | `VALIDATED` | Local deterministic tests and AOT scheduling benchmarks |
| **PERF-003** | Excessive Dart/native boundary crossings | Canonical batch-oriented transport contract; contiguous binary buffer commit | Phase 4 | `MITIGATED` | Verified in test/benchmark: N mutations produce exactly 1 FFI commit call |
| **PERF-004** | JSON/string-heavy production transport | Non-JSON binary Little-Endian wire protocol v1; packed binary primitive fields | Phase 4 | `MITIGATED` | Cross-language ABI golden vectors and encoder/decoder benchmarks |
| **PERF-005** | Excessive native view hierarchy depth | Layout-only nodes remain virtual; identity layers remain separate | Phase 4 | `MITIGATED` | Real iOS host vertical-slice test proving layout-only wrappers create zero platform views |
| **PERF-006** | Native text measurement overhead or invalidation causing avoidable host calls/relayout | Synchronous layout semantics, true LRU cache, deduplicated batch-capable binary transport, canonical text-metrics identity, shared measurement/render style defaults, and render-only invalidation | Phase 6 | `OPEN` | Repaired canonical cache/invalidation suites, real iOS simulator XCTest and Android connected instrumentation passed on 2026-09-14, including fresh generated apps (see `docs/reports/phase_6_repair_acceptance.md`). Synthetic Dart `measureBatch` benchmarks prove transport batching only; they do not prove generic recursive layout coalesces arbitrary leaves. Phase 7 must batch independently constrained misses where safe and profile representative native measurement cost before this risk can move to `MITIGATED`/`VALIDATED`. |
| **PERF-007** | Eager large-list materialisation | Virtualisation contract documented | Scrolling/list phase | `DEFERRED` | Large-list live-object/scroll benchmarks |
| **PERF-008** | Temporary allocation / GC pressure | Persistent AVL snapshot map and `NativeNode` collection sharing avoid complete map/node cloning for local updates | Pre-Phase-4 + later profiling | `MITIGATED` | AOT allocation profiling and end-to-end local-update benchmark |
| **PERF-009** | Expensive atomic native commit implementation | Two-phase native commit: Phase A decode & pre-validate, Phase B apply without full tree cloning | Phase 4 | `MITIGATED` | Native host atomic rollback test proving zero partial mutations on rejected batch |
| **PERF-010** | Work propagating through unnecessary phases | Separate dirty/layout/native domains; incremental materialisation & diffing emits minimal MutationBatch | Phase 4 | `MITIGATED` | Local update on 1,000-node tree emits exactly 2 mutations to 1 affected node |
| **PERF-011** | Avoidable per-node/per-frame/per-event cross-boundary work on future hot paths | Permanent hot-path boundary rule requires caching, batching, coalescing, native delegation where appropriate, or elimination while preserving Dart semantic/structural ownership | All performance-sensitive phases | `OPEN` | Each owning phase must provide deterministic crossing-count/invalidation tests plus representative release/AOT profiling for its hot path before closure |

### Risk Register Rule

Every performance-sensitive PR must review affected `PERF-*` entries. A risk moves to `VALIDATED` only when the required deterministic checks and representative measurements for that layer exist.

`PERF-011` is cross-cutting. New phases that introduce continuous platform behaviour
or a new Dart/native hot path must explicitly state how they avoid unnecessary
round trips and whether the work is cached, batched, coalesced, delegated, or
eliminated.

---

## Phase 4 measurements — 2026-09-13

Earlier Phase 4 timing tables have been removed: they mixed unverified metadata, a full-snapshot local-update workload and invalid implicit-reparenting semantics. They must not be used for comparison.

Actual environment: Apple M1 Max, MacBookPro18,2, 32 GiB; macOS 26.6.2 (25G83). The full suite was compiled with standalone Dart **3.12.2** using `dart compile exe benchmark/run_all.dart`. This is the installed measurement SDK, not the repository's pinned compatibility baseline (Flutter 3.47.2 / Dart 3.13.2). Native transport measurements load the **macOS debug Swift host with stub views**, not UIKit.

The corrected transport harness uses 20 warmups and 100 measured iterations for local/host workloads, and 50/200 for the encoder, reporting p50/p95. No wall-clock thresholds are test assertions. The older scheduling/native-diff workloads still report development single-sample diagnostics; only the repeated workloads support distribution claims.

| Workload | p50 (microseconds) | p95 (microseconds) |
|---|---:|---:|
| 10,000-node incremental materialisation + diff + macOS stub FFI, one property mutation | 1090.5 | 1292.0 |
| Full 10,000-node snapshot construction + full diff oracle, no FFI | 23731.5 | 26818.0 |
| Encoder, 1,000 frame mutations | 34.0 | 51.0 |
| Encode + stub-host application, 1,000 frame mutations | 1200.0 | 1306.0 |
| Canonical reparent, RemoveChild + InsertChild, one commit | 10.5 | 12.0 |

The local workload exercises `DelegateNativeTreeMaterializer.materialiseIncrementalCallback`, updates only one persistent snapshot node, reports `materializedNodeCount = 1`, and passes `NativeChangeSet(propertyChangedNodeIds: {targetId})` through the production engine/differ. Every measured update asserts one mutation and one FFI commit. Full materialisation/diff remains an explicitly measured oracle. These two timing rows have different boundary scope and are not a pure differ speed ratio.

The native host still constructs shadow registry/hierarchy state for atomic validation; native validation therefore retains tree-size cost. The Dart local-update path is incremental, but this does not establish end-to-end O(k) UIKit performance. Representative UIKit performance and allocation profiling remain open.

The real Flutter Zero Counter simulator acceptance in `examples/counter` proves UIKit action ingress, deferred Dart setState, one-node materialisation, one second render commit and retained UILabel/UIButton object identity. It is a correctness test, not a representative device performance benchmark. The feasibility spike under `spikes/flutter_zero/spike_app` remains dedicated to Phase -1 feasibility and does not host Phase 4 acceptance. See `phase_4_implementation_report.md` for the exact trace and validation layers.

### Transport benchmark startup repair — 2026-10-07

The owner reported two `dart run benchmark/run_all.dart` failures after the
scheduling, layout and diff sections: the benchmark loaded a stale arm64 Debug
library from `native/ios/.build/arm64-apple-macosx/debug/` that did not export
`natively_ios_navigation_epoch`. The repository verifier instead selected the
current arm64 Debug library through Swift's `--show-bin-path` output at
`native/ios/.build/out/Products/Debug/libNativelyIos.dylib`; that product exports
the epoch and reports wire ABI v5. The failed runs remain historical evidence.

The repaired runner and verifier share Debug build/output discovery and validate
the selected binary before measurement. On this macOS 27.0.1 arm64 host with
standalone Dart 3.13.5 and Apple Swift 6.4, two complete runs of
`dart run benchmark/run_all.dart` and one standalone run of
`dart run benchmark/ios_transport_benchmark.dart` exited 0. Both complete runs
executed scheduling, layout, snapshot/diff, native transport, text, Flex, Stack,
box decoration, environment and scrolling sections. This establishes benchmark
startup and execution through the macOS stub host, not iPhone/UIKit performance
or release/AOT timing.

The focused library-selection regression (`dart test
test/tool/native_ios_library_test.dart`) passed 3 tests. The complete
`dart run tool/verify.dart` pipeline passed, including formatting, analysis,
architecture, hygiene, root/conformance suites and all package suites. The
benchmark repair did not change the native library or wire ABI.

---

## Phase 6 historical synthetic measurements — 2026-09-14

The following timings predate the repair and are retained as historical diagnostics only. They are not performance evidence for the repaired implementation. Cache and invalidation workloads use fake Dart delegates, not native measurement. PERF-006 remains OPEN for representative native profiling.

Actual environment: Apple M1 Max, MacBookPro18,2, 32 GiB; macOS 26.6.2 (25G83). The suite was executed with standalone Dart **3.12.2** via `dart run benchmark/run_all.dart`.

The historical JIT harness includes these parts of Section 16; it does not establish release/AOT or representative native performance:
1. **Warmup iterations** (50 warmups) before measuring so JIT compilation, caching, and allocations stabilize.
2. **Repeated iterations** (200 measured samples).
3. **Distribution reporting** with median / p50 and p95.
4. **Boundary tracking** counting synthetic delegate invocations, cache hits, and cache misses.

### 1. Measurement Cache & Boundary Crossings

| Workload | p50 (microseconds) | p95 (microseconds) | Synthetic delegate calls | Cache Hits | Cache Misses |
|---|---:|---:|---:|---:|---:|
| 1 Text cache miss | 3.0 | 3.0 | 1 per sample | 0 | 1 |
| 1 Text cache hit | 1.0 | 1.0 | 0 | 1 per sample | 0 |
| 100 identical cache hits | 32.0 | 84.0 | 0 | 100 per sample | 0 |
| 1,000 identical cache hits | 96.0 | 106.0 | 0 | 1,000 per sample | 0 |
| Batched 10 uncached requests | 8.0 | 10.0 | 1 per sample | 0 | 10 |

**Observations**:
- Cache hits require **0 host crossings** and execute purely in Dart memory in this synthetic benchmark.
- The 10-request row explicitly calls `measureBatch`; it proves the batch transport performs one delegate/host-style crossing for an already formed batch. It does **not** prove that generic recursive production layout automatically coalesces ten arbitrary text leaves.
- These cache/miss timings use a fake Dart measurement delegate and therefore are not UIKit/Android native measurement timings.

### 2. Binary Wire Protocol Serialization Cost (FFI Layer)

| Operation | Buffer Size | p50 (microseconds) | p95 (microseconds) |
|---|---:|---:|---:|
| Encode 20 measurement requests | 1,206 bytes | 12.0 | 14.0 |
| Decode 20 measurement results | 576 bytes | 6.0 | 6.0 |

**Observations**:
- The binary wire protocol v1 (magic `NATM` / `NATR`) achieves sub-microsecond packing per text node without any production JSON or reflection.

### 3. Invalidation & Reconciliation Invariants

| Operation | p50 (microseconds) | p95 (microseconds) | Synthetic measurement calls | Hits | Misses |
|---|---:|---:|---:|---:|---:|
| Render-only color toggle | 7.0 | 8.0 | 0 | 0 | 0 |
| Measurement-affecting font size change | 13.0 | 37.0 | 1 (miss) / 0 (hit) | 1 | 0 (cached) |

**Observations**:
- Changing `color` produces **zero measurements and zero measurement crossings**. The render-property mutation still crosses the native mutation transport; it does not require structural layout.
- Changing `fontSize` invalidates the metric identity, updating layout geometry while preserving the compatible `NativeNodeId` and live platform control identity.

## Phase 7 benchmark methodology

Phase 7 adds Flex layout benchmarks in `benchmark/flex_benchmark.dart`. The benchmark source is the canonical methodology and currently uses **5 warmup iterations and 50 measured iterations** per workload. It covers:

- Row with 100 and 1,000 non-flex children
- Column with 100 and 1,000 non-flex children
- mixed fixed/flex children
- nested Flex
- local alignment updates
- local flex-factor updates
- Flex with 50 cached Text measurements

The cached-text workload now wraps its fake delegate with `CachedIntrinsicMeasurementService`, explicitly marks intrinsic leaves dirty with unchanged measurement keys, and measures the resulting cache-hit relayout. Delegate crossings during the measured cache-hit loop must therefore remain zero. This is a synthetic Dart cache benchmark, not representative UIKit/Android native measurement evidence.

Phase 7 layout-only geometry invalidation now records the smallest safe relayout-boundary subtree and incrementally rematerializes only native frames beneath that subtree. Native membership/order changes still use the canonical full-materialization fallback. Deterministic mutation tests cover local alignment/flex-factor frame updates and zero native-object recreation.

## Phase 8 benchmark methodology and actual results

> Repair note (2026-09-16): the previously reported `Visited` field in the Stack benchmark was not instrumented and has been removed. The timings below are historical pre-repair measurements and must be rerun before Phase 8 completion. The current Stack layout algorithm scans its child list O(N) when the Stack is invalidated; incremental native materialisation and mutation emission remain precise to changed native frames.

Phase 8 adds Stack layout benchmarks in `benchmark/stack_benchmark.dart`. Registered in `benchmark/run_all.dart`, the methodology uses **5 warmup iterations and 50 measured iterations** per workload on macOS (Darwin 25.3.0, Apple Silicon, Dart 3.13.2).

Workloads covered:
- Stack with 100 non-positioned children
- Stack with 1,000 non-positioned children
- Stack with 100 positioned children
- Stack with 1,000 positioned children
- Stack mixed (50 non-positioned + 50 positioned children)
- Nested Stack (10x10 = 100 leaves)
- Local positioned offset update (e.g. `left: 10 -> 20` with 100 children)
- Local positioned size update (e.g. `width: 100 -> 120` with 100 children)
- Alignment update across 100 non-positioned children
- Overlapping child reorder across 100 children

### Recorded results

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

**Observations**:
- Full Stack layout is O(N) in the number of direct Stack children when the Stack is invalidated.
- The historical local-update runs emitted exactly **1 frame mutation** for the affected child and **0 native object recreations**; these measurements must be rerun after the conformance repair.
- Reordering preserves native view object identity while updating native order.

**PERF-006 remains `OPEN`** pending representative physical-device native text-measurement profiling. Synthetic cache timings and simulator correctness do not close it.
