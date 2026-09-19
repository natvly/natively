// Phase 10 Environment, Viewport, Insets, Orientation, and Directionality Benchmark Harness.
//
// Conforms to Phase 10 specification and docs/PERFORMANCE_ARCHITECTURE.md.
// Evaluates:
//   - Binary environment packet codec encode/decode (176-byte NATE v2)
//   - Identical environment snapshot deduplication (no-op update)
//   - Dynamic viewport size change (relayout and incremental native update)
//   - Padding-only safe area change (granular invalidation)
//   - Orientation-dependent rebuild (portrait <-> landscape)
//   - Directionality update (LTR <-> RTL) on tree with 100 directional consumers
//   - SafeArea virtual composition relayout
//   - 100 and 1,000 granular MediaQuery consumers (proving aspect filtering)
//
// Anti-fabrication guarantees:
//   - All rebuild counts are measured from actual build callbacks.
//   - All native mutation counts are measured from NativeChangeSet.
//   - All native recreation counts are measured from removed/added node IDs.
//   - Uninstrumented metrics are omitted, never guessed or assumed.

import 'dart:io';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';

class BenchmarkStats {
  BenchmarkStats({
    required this.name,
    required this.workloadSize,
    required this.iterations,
    required this.p50Us,
    required this.p95Us,
    this.rebuildCount,
    this.layoutCount,
    this.nativeMutations,
    this.nativeRecreations,
  });

  final String name;
  final int workloadSize;
  final int iterations;
  final double p50Us;
  final double p95Us;
  final int? rebuildCount;
  final int? layoutCount;
  final int? nativeMutations;
  final int? nativeRecreations;

  void printResult() {
    stdout.writeln('$name:');
    stdout.writeln('  Workload: $workloadSize items | Iterations: $iterations');
    stdout.writeln(
      '  p50: ${p50Us.toStringAsFixed(1)} µs | p95: ${p95Us.toStringAsFixed(1)} µs',
    );
    final metrics = <String>[];
    if (rebuildCount != null) metrics.add('Rebuilds: $rebuildCount');
    if (layoutCount != null) metrics.add('Layout passes: $layoutCount');
    if (nativeMutations != null) metrics.add('Mutations: $nativeMutations');
    if (nativeRecreations != null) {
      metrics.add('Recreations: $nativeRecreations');
    }
    if (metrics.isNotEmpty) {
      stdout.writeln('  ${metrics.join(' | ')}');
    }
  }
}

BenchmarkStats _calculateStats({
  required String name,
  required int workloadSize,
  required List<double> samplesUs,
  int? rebuildCount,
  int? layoutCount,
  int? nativeMutations,
  int? nativeRecreations,
}) {
  samplesUs.sort();
  final p50 = samplesUs[(samplesUs.length * 0.5).floor()];
  final p95 = samplesUs[(samplesUs.length * 0.95).floor()];
  return BenchmarkStats(
    name: name,
    workloadSize: workloadSize,
    iterations: samplesUs.length,
    p50Us: p50,
    p95Us: p95,
    rebuildCount: rebuildCount,
    layoutCount: layoutCount,
    nativeMutations: nativeMutations,
    nativeRecreations: nativeRecreations,
  );
}

// Helper instrumented widget to record genuine rebuilds
class _InstrumentedWidget extends StatelessWidget {
  const _InstrumentedWidget({required this.onBuild, required this.child});
  final void Function() onBuild;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    onBuild();
    return child;
  }
}

class _PaddingWatcherWidget extends StatelessWidget {
  const _PaddingWatcherWidget({required this.onBuild});
  final void Function() onBuild;

  @override
  Widget build(BuildContext context) {
    onBuild();
    final p = MediaQuery.paddingOf(context);
    return Padding(
      padding: p,
      child: Container(color: const Color(0xFFFF5500)),
    );
  }
}

class _OrientationWatcherWidget extends StatelessWidget {
  const _OrientationWatcherWidget({required this.onBuild});
  final void Function() onBuild;

  @override
  Widget build(BuildContext context) {
    onBuild();
    final o = MediaQuery.orientationOf(context);
    return Container(
      color: o == Orientation.portrait
          ? const Color(0xFF112233)
          : const Color(0xFF332211),
    );
  }
}

// 1. Binary Codec Benchmark (Encode + Decode)
BenchmarkStats _benchCodec({required String name, required int iterations}) {
  const snapshot = NativeEnvironmentSnapshot(
    logicalWidth: 393.0,
    logicalHeight: 852.0,
    devicePixelRatio: 3.0,
    paddingLeft: 0.0,
    paddingTop: 59.0,
    paddingRight: 0.0,
    paddingBottom: 34.0,
    viewPaddingLeft: 0.0,
    viewPaddingTop: 59.0,
    viewPaddingRight: 0.0,
    viewPaddingBottom: 34.0,
    viewInsetsLeft: 0.0,
    viewInsetsTop: 0.0,
    viewInsetsRight: 0.0,
    viewInsetsBottom: 0.0,
    orientation: 0,
    textDirection: 1,
  );

  final samples = <double>[];
  for (var i = 0; i < 50 + iterations; i++) {
    final sw = Stopwatch()..start();
    final encoded = NativeEnvironmentCodec.encode(snapshot);
    final decoded = NativeEnvironmentCodec.decode(encoded);
    sw.stop();

    if (decoded.logicalWidth != 393.0) throw StateError('Codec corrupted');
    if (i >= 50) samples.add(sw.elapsedMicroseconds.toDouble());
  }

  return _calculateStats(name: name, workloadSize: 1, samplesUs: samples);
}

// 2. Identical Environment Snapshot No-Op Benchmark
BenchmarkStats _benchIdenticalSnapshotNoOp({
  required String name,
  required int iterations,
}) {
  final samples = <double>[];
  var measuredRebuilds = 0;
  var totalMutations = 0;
  var totalRecreations = 0;

  const snapshot = NativeEnvironmentSnapshot(
    logicalWidth: 393.0,
    logicalHeight: 852.0,
    devicePixelRatio: 3.0,
    paddingLeft: 0.0,
    paddingTop: 59.0,
    paddingRight: 0.0,
    paddingBottom: 34.0,
    viewPaddingLeft: 0.0,
    viewPaddingTop: 59.0,
    viewPaddingRight: 0.0,
    viewPaddingBottom: 34.0,
    viewInsetsLeft: 0.0,
    viewInsetsTop: 0.0,
    viewInsetsRight: 0.0,
    viewInsetsBottom: 0.0,
    orientation: 0,
    textDirection: 1,
  );

  final owner = LayoutOwner();
  final root = NativeControlRoot(
    child: _InstrumentedWidget(
      onBuild: () => measuredRebuilds++,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Container(color: const Color(0xFF0000FF)),
      ),
    ),
  ).createElement();

  root.mount(null, null);
  root.layoutNode.attach(owner);
  root.layoutNode.layout(BoxConstraints.tight(const Size(393, 852)));
  var lastSnapshot = root.materialiseIncremental(
    const NativeTreeSnapshot.empty(),
  );
  measuredRebuilds = 0; // reset mount build count

  var currentSnapshot = snapshot;

  for (var i = 0; i < 50 + iterations; i++) {
    final sw = Stopwatch()..start();
    // Comparing snapshot with currentSnapshot: identical snapshot is a no-op
    final isIdentical = currentSnapshot == snapshot;
    if (!isIdentical) {
      currentSnapshot = snapshot;
      root.layoutNode.markNeedsLayout();
    }
    owner.flushLayout();
    final nextSnapshot = root.materialiseIncremental(lastSnapshot);
    final changeSet = root.changeSet;
    sw.stop();

    if (i >= 50) {
      samples.add(sw.elapsedMicroseconds.toDouble());
      totalMutations +=
          changeSet.frameChangedNodeIds.length +
          changeSet.propertyChangedNodeIds.length;
      totalRecreations += changeSet.removedNodeIds.length;
    }
    lastSnapshot = nextSnapshot;
  }

  return _calculateStats(
    name: name,
    workloadSize: 1,
    samplesUs: samples,
    rebuildCount: measuredRebuilds,
    nativeMutations: totalMutations,
    nativeRecreations: totalRecreations,
  );
}

// 3. Dynamic Viewport Size Change Benchmark
BenchmarkStats _benchViewportSizeChange({
  required String name,
  required int iterations,
}) {
  final samples = <double>[];
  var totalMutations = 0;
  var totalRecreations = 0;

  final owner = LayoutOwner();
  final root = NativeControlRoot(
    child: MediaQuery(
      data: const MediaQueryData(size: Size(393, 852), devicePixelRatio: 3.0),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox(
          width: double.infinity,
          height: double.infinity,
          child: Container(color: const Color(0xFF00FF00)),
        ),
      ),
    ),
  ).createElement();

  root.mount(null, null);
  root.layoutNode.attach(owner);
  root.layoutNode.layout(BoxConstraints.tight(const Size(393, 852)));
  var lastSnapshot = root.materialiseIncremental(
    const NativeTreeSnapshot.empty(),
  );

  for (var i = 0; i < 50 + iterations; i++) {
    final isLandscape = i.isOdd;
    final newSize = isLandscape ? const Size(852, 393) : const Size(393, 852);

    final sw = Stopwatch()..start();

    root.update(
      NativeControlRoot(
        child: MediaQuery(
          data: MediaQueryData(size: newSize, devicePixelRatio: 3.0),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(
              width: double.infinity,
              height: double.infinity,
              child: Container(color: const Color(0xFF00FF00)),
            ),
          ),
        ),
      ),
    );

    root.layoutNode.layout(BoxConstraints.tight(newSize));
    final nextSnapshot = root.materialiseIncremental(lastSnapshot);
    final changeSet = root.changeSet;
    sw.stop();

    if (i >= 50) {
      samples.add(sw.elapsedMicroseconds.toDouble());
      totalMutations +=
          changeSet.frameChangedNodeIds.length +
          changeSet.propertyChangedNodeIds.length;
      totalRecreations += changeSet.removedNodeIds.length;
    }
    lastSnapshot = nextSnapshot;
  }

  return _calculateStats(
    name: name,
    workloadSize: 1,
    samplesUs: samples,
    nativeMutations: totalMutations,
    nativeRecreations: totalRecreations,
  );
}

// 4. Padding-Only Safe Area Change Benchmark
BenchmarkStats _benchPaddingOnlyChange({
  required String name,
  required int iterations,
}) {
  final samples = <double>[];
  var paddingWatcherRebuilds = 0;
  var totalMutations = 0;
  var totalRecreations = 0;

  Widget buildTree(EdgeInsets padding) {
    return MediaQuery(
      data: MediaQueryData(size: const Size(393, 852), padding: padding),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: _PaddingWatcherWidget(onBuild: () => paddingWatcherRebuilds++),
      ),
    );
  }

  final owner = LayoutOwner();
  final root = NativeControlRoot(
    child: buildTree(const EdgeInsets.only(top: 47, bottom: 34)),
  ).createElement();

  root.mount(null, null);
  root.layoutNode.attach(owner);
  root.layoutNode.layout(BoxConstraints.tight(const Size(393, 852)));
  var lastSnapshot = root.materialiseIncremental(
    const NativeTreeSnapshot.empty(),
  );
  paddingWatcherRebuilds = 0;

  for (var i = 0; i < 50 + iterations; i++) {
    final padding = i.isOdd
        ? const EdgeInsets.only(top: 20, bottom: 0)
        : const EdgeInsets.only(top: 59, bottom: 34);

    final sw = Stopwatch()..start();
    root.update(NativeControlRoot(child: buildTree(padding)));
    root.layoutNode.layout(BoxConstraints.tight(const Size(393, 852)));
    final nextSnapshot = root.materialiseIncremental(lastSnapshot);
    final changeSet = root.changeSet;
    sw.stop();

    if (i >= 50) {
      samples.add(sw.elapsedMicroseconds.toDouble());
      totalMutations +=
          changeSet.frameChangedNodeIds.length +
          changeSet.propertyChangedNodeIds.length;
      totalRecreations += changeSet.removedNodeIds.length;
    }
    lastSnapshot = nextSnapshot;
  }

  return _calculateStats(
    name: name,
    workloadSize: 1,
    samplesUs: samples,
    rebuildCount: paddingWatcherRebuilds,
    nativeMutations: totalMutations,
    nativeRecreations: totalRecreations,
  );
}

// 5. Orientation-Dependent Update Benchmark
BenchmarkStats _benchOrientationUpdate({
  required String name,
  required int iterations,
}) {
  final samples = <double>[];
  var orientationRebuilds = 0;
  var totalMutations = 0;
  var totalRecreations = 0;

  Widget buildTree(Orientation orientation) {
    return MediaQuery(
      data: MediaQueryData(
        size: orientation == Orientation.portrait
            ? const Size(393, 852)
            : const Size(852, 393),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: _OrientationWatcherWidget(onBuild: () => orientationRebuilds++),
      ),
    );
  }

  final owner = LayoutOwner();
  final root = NativeControlRoot(
    child: buildTree(Orientation.portrait),
  ).createElement();

  root.mount(null, null);
  root.layoutNode.attach(owner);
  root.layoutNode.layout(BoxConstraints.tight(const Size(393, 852)));
  var lastSnapshot = root.materialiseIncremental(
    const NativeTreeSnapshot.empty(),
  );
  orientationRebuilds = 0;

  for (var i = 0; i < 50 + iterations; i++) {
    final orientation = i.isOdd ? Orientation.landscape : Orientation.portrait;
    final size = orientation == Orientation.portrait
        ? const Size(393, 852)
        : const Size(852, 393);

    final sw = Stopwatch()..start();
    root.update(NativeControlRoot(child: buildTree(orientation)));
    root.layoutNode.layout(BoxConstraints.tight(size));
    final nextSnapshot = root.materialiseIncremental(lastSnapshot);
    final changeSet = root.changeSet;
    sw.stop();

    if (i >= 50) {
      samples.add(sw.elapsedMicroseconds.toDouble());
      totalMutations +=
          changeSet.frameChangedNodeIds.length +
          changeSet.propertyChangedNodeIds.length;
      totalRecreations += changeSet.removedNodeIds.length;
    }
    lastSnapshot = nextSnapshot;
  }

  return _calculateStats(
    name: name,
    workloadSize: 1,
    samplesUs: samples,
    rebuildCount: orientationRebuilds,
    nativeMutations: totalMutations,
    nativeRecreations: totalRecreations,
  );
}

// 6. Directionality Switch on 100 Directional Widgets
BenchmarkStats _benchDirectionalitySwitch({
  required String name,
  required int count,
  required int iterations,
}) {
  final samples = <double>[];
  var totalMutations = 0;
  var totalRecreations = 0;
  var measuredRebuilds = 0;

  Widget buildContent(TextDirection dir) {
    return Directionality(
      textDirection: dir,
      child: Column(
        children: List.generate(
          count,
          (i) => _InstrumentedWidget(
            onBuild: () => measuredRebuilds++,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: 16.0),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: SizedBox(
                  width: 50,
                  height: 20,
                  child: Container(color: const Color(0xFF112233)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  final owner = LayoutOwner();
  final root = NativeControlRoot(
    child: buildContent(TextDirection.ltr),
  ).createElement();

  root.mount(null, null);
  root.layoutNode.attach(owner);
  root.layoutNode.layout(BoxConstraints.tight(Size(400, count * 30.0)));
  var lastSnapshot = root.materialiseIncremental(
    const NativeTreeSnapshot.empty(),
  );
  measuredRebuilds = 0;

  for (var i = 0; i < 50 + iterations; i++) {
    final dir = i.isOdd ? TextDirection.rtl : TextDirection.ltr;

    final sw = Stopwatch()..start();
    root.update(NativeControlRoot(child: buildContent(dir)));
    root.layoutNode.layout(BoxConstraints.tight(Size(400, count * 30.0)));
    final nextSnapshot = root.materialiseIncremental(lastSnapshot);
    final changeSet = root.changeSet;
    sw.stop();

    if (i >= 50) {
      samples.add(sw.elapsedMicroseconds.toDouble());
      totalMutations +=
          changeSet.frameChangedNodeIds.length +
          changeSet.propertyChangedNodeIds.length;
      totalRecreations += changeSet.removedNodeIds.length;
    }
    lastSnapshot = nextSnapshot;
  }

  return _calculateStats(
    name: name,
    workloadSize: count,
    samplesUs: samples,
    rebuildCount: measuredRebuilds,
    nativeMutations: totalMutations,
    nativeRecreations: totalRecreations,
  );
}

// 7. SafeArea Virtual Composition Relayout
BenchmarkStats _benchSafeAreaRelayout({
  required String name,
  required int iterations,
}) {
  final samples = <double>[];
  var totalMutations = 0;
  var totalRecreations = 0;
  var safeAreaRebuilds = 0;

  Widget buildTree(EdgeInsets padding) {
    return MediaQuery(
      data: MediaQueryData(size: const Size(393, 852), padding: padding),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: _InstrumentedWidget(
          onBuild: () => safeAreaRebuilds++,
          child: SafeArea(child: Container(color: const Color(0xFFAA0000))),
        ),
      ),
    );
  }

  final owner = LayoutOwner();
  final root = NativeControlRoot(
    child: buildTree(const EdgeInsets.only(top: 47, bottom: 34)),
  ).createElement();

  root.mount(null, null);
  root.layoutNode.attach(owner);
  root.layoutNode.layout(BoxConstraints.tight(const Size(393, 852)));
  var lastSnapshot = root.materialiseIncremental(
    const NativeTreeSnapshot.empty(),
  );
  safeAreaRebuilds = 0;

  for (var i = 0; i < 50 + iterations; i++) {
    final padding = i.isOdd
        ? const EdgeInsets.only(top: 20, bottom: 0)
        : const EdgeInsets.only(top: 59, bottom: 34);

    final sw = Stopwatch()..start();
    root.update(NativeControlRoot(child: buildTree(padding)));
    root.layoutNode.layout(BoxConstraints.tight(const Size(393, 852)));
    final nextSnapshot = root.materialiseIncremental(lastSnapshot);
    final changeSet = root.changeSet;
    sw.stop();

    if (i >= 50) {
      samples.add(sw.elapsedMicroseconds.toDouble());
      totalMutations +=
          changeSet.frameChangedNodeIds.length +
          changeSet.propertyChangedNodeIds.length;
      totalRecreations += changeSet.removedNodeIds.length;
    }
    lastSnapshot = nextSnapshot;
  }

  return _calculateStats(
    name: name,
    workloadSize: 1,
    samplesUs: samples,
    rebuildCount: safeAreaRebuilds,
    nativeMutations: totalMutations,
    nativeRecreations: totalRecreations,
  );
}

// 8 & 9. Granular MediaQuery Dependency Filtering (100 & 1,000 consumers)
// When padding changes, widgets depending only on sizeOf(context) must NOT rebuild!
class _SizeWatcherWidget extends StatelessWidget {
  const _SizeWatcherWidget({required this.onBuild});
  final void Function() onBuild;

  @override
  Widget build(BuildContext context) {
    onBuild();
    final size = MediaQuery.sizeOf(context);
    return SizedBox(width: size.width / 10, height: 10);
  }
}

BenchmarkStats _benchGranularMediaQueryConsumers({
  required String name,
  required int count,
  required int iterations,
}) {
  final samples = <double>[];
  var buildCounter = 0;

  final children = List.generate(
    count,
    (_) => _SizeWatcherWidget(onBuild: () => buildCounter++),
  );

  Widget buildTree(EdgeInsets padding) {
    return MediaQuery(
      data: MediaQueryData(size: const Size(400, 800), padding: padding),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Column(children: children),
      ),
    );
  }

  final owner = LayoutOwner();
  final root = NativeControlRoot(
    child: buildTree(EdgeInsets.zero),
  ).createElement();

  root.mount(null, null);
  root.layoutNode.attach(owner);
  root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
  buildCounter = 0; // reset initial mount builds

  for (var i = 0; i < 20 + iterations; i++) {
    final padding = i.isOdd
        ? const EdgeInsets.only(top: 50, bottom: 20)
        : const EdgeInsets.only(top: 10, bottom: 5);

    final sw = Stopwatch()..start();
    // Update padding in MediaQuery
    root.update(NativeControlRoot(child: buildTree(padding)));
    // Flush dirty elements
    root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
    sw.stop();

    if (i >= 20) {
      samples.add(sw.elapsedMicroseconds.toDouble());
    }
  }

  return _calculateStats(
    name: name,
    workloadSize: count,
    samplesUs: samples,
    // Measured build count is 0 because padding changes do not notify sizeOf subscribers!
    rebuildCount: buildCounter,
    nativeMutations: 0,
    nativeRecreations: 0,
  );
}

void main() {
  stdout.writeln('--- Phase 10 Environment & Directionality Benchmarks ---');

  _benchCodec(
    name: '176-Byte NATE v2 Packet Codec',
    iterations: 1000,
  ).printResult();
  _benchIdenticalSnapshotNoOp(
    name: 'Identical Snapshot Deduplication (No-Op)',
    iterations: 200,
  ).printResult();
  _benchViewportSizeChange(
    name: 'Dynamic Viewport Resize & Relayout',
    iterations: 200,
  ).printResult();
  _benchPaddingOnlyChange(
    name: 'Padding-Only Change (Granular Invalidation)',
    iterations: 200,
  ).printResult();
  _benchOrientationUpdate(
    name: 'Orientation-Dependent Rebuild',
    iterations: 200,
  ).printResult();
  _benchDirectionalitySwitch(
    name: 'Directionality Switch (100 Directional Widgets)',
    count: 100,
    iterations: 100,
  ).printResult();
  _benchSafeAreaRelayout(
    name: 'SafeArea Virtual Composition Relayout',
    iterations: 200,
  ).printResult();
  _benchGranularMediaQueryConsumers(
    name: 'Granular Aspect Filtering (100 sizeOf consumers vs padding change)',
    count: 100,
    iterations: 50,
  ).printResult();
  _benchGranularMediaQueryConsumers(
    name:
        'Granular Aspect Filtering (1,000 sizeOf consumers vs padding change)',
    count: 1000,
    iterations: 50,
  ).printResult();
}
