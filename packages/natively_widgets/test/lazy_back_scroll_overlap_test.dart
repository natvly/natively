import 'dart:typed_data';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart' show Color;
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

// ADR-0018 leading-measurement correction. Owner report (iOS 27): after a deep
// fling and a fast scroll back up, 112 pt rows were drawn 56 pt apart. Expected
// values come from the fixture's row height and simulated native motion, not
// from the extent model.

const _rowHeight = 112.0;
const _viewport = 900.0;

class _NativeHost implements MutationConsumer {
  final List<NativeMutation> received = [];

  @override
  void consume(MutationBatch batch) => received.addAll(batch.mutations);
}

class _Fixture {
  _Fixture() {
    engine = NativelyEngine(layoutOwner: owner, consumer: host);
    root =
        NativeControlRoot(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: ListView.builder(
                controller: controller,
                itemCount: 100000,
                // Row 0 is 56 high, so the estimate learned from it (ADR-0018,
                // 2026-11-17) stays 56 and every other row differs from it.
                itemBuilder: (context, index) => Container(
                  key: ValueKey(index),
                  height: index == 0 ? 56 : _rowHeight,
                  color: Color(0xFF000000 | index),
                ),
              ),
            ),
          ).createElement()
          ..assignScheduler(engine.dirtyQueue)
          ..mount(null, null);
    engine.rootElement = root;
    engine.materializer = DelegateNativeTreeMaterializer(
      root.materialise,
      materialiseIncrementalCallback: (_, previous) {
        final next = root.materialiseIncremental(previous);
        return NativeMaterializationResult(
          snapshot: next,
          changeSet: root.changeSet,
        );
      },
    );
    owner.rootNode = root.layoutNode;
    owner.stageRootConstraints(
      BoxConstraints.tight(const Size(300, _viewport)),
    );
    engine.flush();
  }

  final controller = ScrollController();
  final owner = LayoutOwner();
  final host = _NativeHost();
  late final NativelyEngine engine;
  late final NativeControlRootElement root;

  /// The physical offset a native host would hold.
  double nativeOffset = 0;

  NativeNodeId get scrollId =>
      (controller.position as LazyScrollViewElement).nativeId;

  /// Applies what a host does with this flush's scroll commands. Scroll
  /// commands are out-of-band mutations the bootstrap commits with the batch.
  void flush() {
    host.received.clear();
    engine.flush();
    host.received.addAll(root.takePendingMutations());
    root.acknowledgePendingMutations();
    for (final mutation in host.received) {
      if (mutation case ScrollToMutation(:final offset)) nativeOffset = offset;
      if (mutation case CorrectScrollOffsetMutation(:final delta)) {
        nativeOffset += delta;
      }
    }
  }

  /// One native momentum frame: the host moves, then reports.
  void nativeScrollBy(double distance) {
    nativeOffset += distance;
    final payload = ByteData(8)..setFloat64(0, nativeOffset, Endian.little);
    root.dispatchEvent(
      NativeEventDescriptor(nodeId: scrollId, eventType: 'scroll'),
      payload.buffer.asUint8List(),
    );
    flush();
  }

  /// Rows on screen as (key, screen top, height), top to bottom.
  List<(int, double, double)> visibleRows() {
    final nodes = engine.committedSnapshot.nodes;
    final rows = <(int, double, double)>[];
    void walk(NativeNodeId id) {
      final node = nodes[id]!;
      final color = node.properties['backgroundColor'];
      if (color is NativeColorValue && node.dartFrame != null) {
        final top = node.frame.top - nativeOffset;
        if (top < _viewport && top + node.frame.height > 0) {
          rows.add((color.argb & 0xFFFFFF, top, node.frame.height));
        }
        return;
      }
      node.children.forEach(walk);
    }

    nodes[scrollId]!.children.forEach(walk);
    return rows..sort((a, b) => a.$2.compareTo(b.$2));
  }
}

void main() {
  test('rows entering from the top during momentum never overlap', () {
    final fixture = _Fixture();
    fixture.controller.jumpTo(56 * 50000.0);
    fixture.flush();
    fixture.nativeScrollBy(0);
    expect(fixture.nativeOffset, greaterThan(56 * 49000.0));

    var previous = fixture.visibleRows();
    for (var frame = 0; frame < 60; frame++) {
      fixture.nativeScrollBy(-40);
      final rows = fixture.visibleRows();

      for (var i = 0; i + 1 < rows.length; i++) {
        expect(
          rows[i + 1].$2,
          closeTo(rows[i].$2 + rows[i].$3, 0.001),
          reason: 'frame $frame: rows ${rows[i].$1} and ${rows[i + 1].$1}',
        );
      }
      // Rows already on screen move exactly with the finger: 40 down.
      for (final row in rows) {
        final before = previous.where((r) => r.$1 == row.$1);
        if (before.isNotEmpty) {
          expect(row.$2, closeTo(before.single.$2 + 40, 0.001));
        }
      }
      previous = rows;
    }
  });

  test(
    'absolute scrub destinations and committed rows share corrected coordinates',
    () {
      final fixture = _Fixture();
      fixture.flush();
      var corrections = 0;
      for (final requested in [20000.0, 80000.0, 15000.0, 4000.0, 500000.0]) {
        // The async host reports the requested absolute position while holding
        // its old position. A leading correction translates that pending request.
        fixture.nativeScrollBy(requested - fixture.nativeOffset);
        final deltas = fixture.host.received
            .whereType<CorrectScrollOffsetMutation>()
            .map((mutation) => mutation.delta);
        final delta = deltas.fold(0.0, (sum, value) => sum + value);
        if (delta != 0) corrections++;
        expect(fixture.controller.offset, closeTo(requested + delta, 0.001));
        expect(fixture.nativeOffset, closeTo(requested + delta, 0.001));
        final rows = fixture.visibleRows();
        expect(rows, isNotEmpty);
        expect(rows.first.$2, lessThanOrEqualTo(0));
        expect(rows.last.$2 + rows.last.$3, greaterThanOrEqualTo(_viewport));
        for (var i = 1; i < rows.length; i++) {
          expect(rows[i].$2, closeTo(rows[i - 1].$2 + _rowHeight, 0.001));
        }
        final scroll =
            fixture.engine.committedSnapshot.nodes[fixture.scrollId]!;
        final min = scroll.properties['preparedScrollMin'] as NativeDoubleValue;
        final max = scroll.properties['preparedScrollMax'] as NativeDoubleValue;
        expect(fixture.nativeOffset, inInclusiveRange(min.value, max.value));
      }
      expect(
        corrections,
        greaterThan(0),
        reason: 'Exercise exact leading measurement',
      );
    },
  );

  test('momentum receives relative corrections, never a jump', () {
    final fixture = _Fixture();
    fixture.controller.jumpTo(56 * 50000.0);
    fixture.flush();
    fixture.nativeScrollBy(0);

    final commands = <NativeMutation>[];
    for (var frame = 0; frame < 30; frame++) {
      fixture.nativeScrollBy(-40);
      commands.addAll(fixture.host.received);
    }
    expect(commands.whereType<ScrollToMutation>(), isEmpty);
    expect(commands.whereType<CorrectScrollOffsetMutation>(), isNotEmpty);
    expect(fixture.controller.offset, fixture.nativeOffset);
  });

  test('scrolling back to the top lands on item 0 at offset 0', () {
    final fixture = _Fixture();
    fixture.controller.jumpTo(56 * 300.0);
    fixture.flush();
    fixture.nativeScrollBy(0);

    while (fixture.nativeOffset > 0) {
      fixture.nativeScrollBy(-fixture.nativeOffset.clamp(0, 400).toDouble());
    }
    final rows = fixture.visibleRows();
    expect(fixture.nativeOffset, 0);
    expect(rows.first.$1, 0);
    expect(rows.first.$2, 0);
  });
}
