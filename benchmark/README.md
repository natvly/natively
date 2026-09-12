# Natively Performance Benchmark Suite

This directory contains standalone wall-clock performance benchmarks for Natively.

## Philosophy

Following `docs/PERFORMANCE_ARCHITECTURE.md`:

1. **Separation from Canonical CI**:
   Wall-clock timing is hardware-dependent and noisy in shared execution environments.
   Deterministic algorithmic invariants (e.g. number of nodes inspected, number of mutations emitted, deduplication) are verified in canonical automated tests under `packages/natively_engine/test/`.
   Wall-clock benchmarks in this directory are informational and used for regression tracking and profiling.

2. **Proportional-Work Invariant**:
   The primary performance target is:
   > The cost of an update should scale primarily with what changed, not with the total size of the application tree.

## Running Benchmarks

### Run all benchmarks:

```bash
dart run benchmark/run_all.dart
```

### Run individual benchmarks:

```bash
# Dirty queue scheduling benchmark (1, 100, 1000, 10000 elements)
dart run benchmark/dirty_queue_benchmark.dart

# Native diffing benchmark (100, 1000, 5000, 10000 nodes across all diff scenarios)
dart run benchmark/native_diff_benchmark.dart
```

### For AOT / Release-equivalent measurements:

```bash
dart compile exe benchmark/run_all.dart -o benchmark/run_all_exe
./benchmark/run_all_exe
rm benchmark/run_all_exe
```

## Workloads Covered

1. **Dirty Queue Scheduling**:
   - 1 dirty element
   - 100 dirty elements
   - 1,000 dirty elements
   - 10,000 dirty elements

2. **Native Logical Diffing**:
   - Tested sizes: 100, 1,000, 5,000, 10,000 nodes
   - Scenarios:
     - No changes (identical snapshot)
     - 1 property changed (incremental vs full diff)
     - 1 frame changed (incremental vs full diff)
     - 1% nodes changed
     - 10% nodes changed
     - Sibling reorder
     - Subtree insertion
     - Subtree removal
