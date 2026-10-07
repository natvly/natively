# Natively Performance Benchmark Suite

This directory contains standalone wall-clock performance benchmarks for Natively.

## Philosophy

Following `docs/PERFORMANCE_ARCHITECTURE.md`:

1. **Wall-clock timing stays outside canonical CI assertions.** Shared machines are noisy. Deterministic operation-count and semantic invariants belong in package tests; these benchmarks are informational and used for profiling/regression investigation.
2. **Measure the whole relevant path.** Native logical benchmarks report snapshot-update time separately from diff time so persistent-state construction cost cannot be hidden outside the stopwatch.
3. **Prefer AOT for conclusions.** JIT runs are useful for development only. Release/AOT measurements are required before a risk can be called validated on timing evidence.
4. **Primary invariant.** The cost of an update should scale primarily with what changed, not with total application-tree size.

## Running Benchmarks

Run all benchmarks:

```bash
dart run benchmark/run_all.dart
```

Run individual benchmarks:

```bash
dart run benchmark/dirty_queue_benchmark.dart
dart run benchmark/layout_owner_benchmark.dart
dart run benchmark/native_diff_benchmark.dart
dart run benchmark/ios_transport_benchmark.dart
```

On macOS, the transport benchmark builds the Swift host in Debug configuration,
discovers its output with `swift build --package-path native/ios --configuration debug --show-bin-path`, and validates the required navigation-epoch export and
wire ABI before any timed work. It uses the same build/output selection as the
repository verifier. `NATIVELY_IOS_TEST_LIBRARY` may select a specific library;
an invalid override fails rather than falling back to a different product.
The selected absolute path and configuration are printed before measurement.
This host uses macOS stub views; its FFI results are not UIKit simulator or
device rendering measurements. The native transport section requires macOS and
Swift, so the complete runner is not supported on other hosts.

For AOT measurements:

```bash
dart compile exe benchmark/run_all.dart -o benchmark/run_all_exe
./benchmark/run_all_exe
rm benchmark/run_all_exe
```

## Workloads Covered

### Dirty element scheduling

- 1 dirty Element
- 100 dirty Elements
- 1,000 dirty Elements
- 10,000 dirty Elements

### Dirty layout scheduling

- 1 dirty LayoutNode
- 100 dirty LayoutNodes
- 1,000 dirty LayoutNodes
- 10,000 dirty LayoutNodes

### Native snapshot + diff

Tree sizes: 100, 1,000, 5,000, and 10,000 NativeNodes.

Scenarios:

- no changes
- one property change, incremental path
- the same one-property transition through the full-diff oracle
- one frame change
- 1% property changes
- 10% property changes
- sibling reorder
- subtree insertion
- subtree removal

The native benchmark reports snapshot update, diff, end-to-end elapsed time, nodes inspected by the differ, and mutation count.

## Planned Methodology Upgrade

The current harness is intentionally lightweight and useful for development comparisons, but it is not the final methodology for production-performance claims.

Before benchmark timing becomes a stable regression signal, upgrade the runner to use:

1. warmup iterations;
2. many measured iterations per workload;
3. median / p50 reporting;
4. p95 reporting where tail latency matters;
5. release/AOT execution for conclusions;
6. stable separation between workload setup and the timed operation; and
7. environment metadata for comparable runs where practical.

Target methodology:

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

This is intentionally deferred from the Pre-Phase-4 gate. Deterministic operation-count and semantic invariant tests remain the canonical protection against architectural regressions until the benchmark methodology is upgraded.

## Phase 4 local-update correction

`ios_transport_benchmark.dart` now measures a 10,000-node local property change through the production incremental materialiser/differ seam. Only one node is materialised; an independent full-construction/full-diff timing remains available. Reparenting explicitly removes the previous edge before insertion, and logical zero is created normally. The transport benchmark loads a macOS stub host, so its timings are not UIKit measurements.

Its encoder and native workloads include warmup, repeated measurement, p50 and p95. The older scheduling/native-diff tables remain single-sample diagnostics. See `docs/PERFORMANCE_ARCHITECTURE.md` for measured SDK/hardware metadata and limitations.

## Transport startup repair — 2026-10-07

The project owner reported two failed `dart run benchmark/run_all.dart` runs at
`NativelyFfiBindings`: the benchmark's hard-coded
`native/ios/.build/arm64-apple-macosx/debug/libNativelyIos.dylib` was a stale
arm64 Debug product lacking `natively_ios_navigation_epoch`. The verifier used
the current Swift-discovered arm64 Debug product under
`native/ios/.build/out/Products/Debug/`, which exports that symbol. The runner
now prepares and validates that discovered product before the transport section.
The failed runs remain historical evidence; the two complete repaired runs and
the standalone transport run exited successfully. They reached the transport
workloads and all later benchmark sections without changing the workloads or
their timing methodology.
