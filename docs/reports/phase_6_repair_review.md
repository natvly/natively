# Phase 6 repair review

## Status

Phase 6 remains **IN PROGRESS** until the repaired branch passes the full repository verification plus real iOS simulator XCTest and Android connected instrumentation.

## Source-review fixes applied

The repair addresses the source-level issues found during post-implementation review:

1. **Canonical text metric identity**
   - Added `TextMetricsIdentity` as the single effective metric identity used by `TextStyle`, layout invalidation, and `MeasurementRequest` cache equality.
   - Default font metrics are canonicalised to 14 logical units, regular weight, normal style, and platform-default family.

2. **Measurement/render default-style consistency**
   - `Text` now emits effective metric defaults to native controls instead of measuring with Natively defaults while leaving `UILabel`/`TextView` on unrelated platform defaults.

3. **True bounded LRU cache**
   - Cache hits promote entries to most-recently-used.
   - Invalid non-positive capacities fail in release as well as debug.

4. **Batch miss deduplication**
   - Equal uncached requests inside one explicit `measureBatch` call are measured once and fanned out to every matching request index.

5. **iOS wrapping consistency**
   - Live `UILabel` uses unlimited lines with word wrapping.
   - UIKit measurement uses matching word-wrapping paragraph semantics.

6. **Android typography consistency**
   - Measurement and rendering share the same logical-size-to-pixel conversion.
   - Phase 6 deliberately uses display density rather than SP/scaled density until Phase 9 owns live text-scale environment propagation.
   - Live `TextView` and `StaticLayout` use matching simple break strategy and no hyphenation on supported Android versions.

7. **Native result failure handling**
   - Non-zero per-result native measurement status now fails loudly instead of being converted into a `MeasurementResult` silently.

8. **iOS application integration**
   - The canonical Counter Xcode project now compiles `NativelyTextStyleResolver.swift` and `NativelyMeasurementHost.swift` into the Runner target.
   - CLI generation tests assert that generated Xcode projects retain these source references.

9. **Acceptance assertions**
   - iOS Runner XCTest now checks the live label wrapping/default font configuration.
   - Android connected acceptance checks the rendered default font size against the same density semantics used by measurement.

10. **Benchmark/documentation accuracy**
    - Synthetic Dart cache/batch timings are explicitly labelled synthetic.
    - `PERF-006` is returned to `OPEN` pending repaired native acceptance and representative native measurement profiling.
    - ADR-0012 no longer claims generic recursive layout automatically coalesces every uncached text leaf into one FFI call.

## Batching boundary

The transport is batch-capable, but the current generic recursive layout path cannot safely promise one host crossing for arbitrary text leaves whose constraints may depend on earlier measured sizes.

`measureBatch` is therefore reserved for sets of requests whose constraints are independently known. Phase 7 Flex must explicitly review where independent child measurements can be batched without speculative geometry or incorrect constraint propagation.

This is intentionally stricter than pretending the existing `measureBatch` API proves production-wide cross-node batching.

## Required verification before Phase 6 completion

Run on the actual Natively development machine:

```bash
./tool/verify.sh
swift test --package-path native/ios
cd example/counter/android && ./gradlew testDebugUnitTest
```

Then run the repository's real platform acceptance workflows:

```text
iOS simulator RunnerTests / XCTest
Android connectedDebugAndroidTest
```

Also rebuild a fresh app from `natively create` to verify the generated iOS Xcode project includes the Phase 6 measurement/resolver sources and both generated native hosts build successfully.

Only after those pass should the roadmap status and `PERF-006` be reconsidered.

## Development-machine acceptance follow-up

The requested verification and additional source fixes are recorded in [phase_6_repair_acceptance.md](phase_6_repair_acceptance.md). All local correctness/build gates passed on 2026-09-14. The roadmap records the completion recommendation while retaining IN PROGRESS for maintainer acceptance; PERF-006 remains OPEN.
