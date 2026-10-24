import 'dart:typed_data';
import 'package:natively_engine/natively_engine.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';

void main() {
  for (final nested in [false, true]) {
    final owner = LayoutOwner();
    final engine = NativelyEngine(layoutOwner: owner);
    final root = NativeControlRoot(
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: ListView.builder(
          itemCount: 100000,
          itemExtent: 50,
          itemBuilder: (_, i) => nested
              ? ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: 20,
                  itemExtent: 50,
                  itemBuilder: (_, j) => const Text('Item'),
                )
              : const Text('Item'),
        ),
      ),
    ).createElement();
    root.assignScheduler(engine.dirtyQueue);
    root.mount(null, null);
    owner.rootNode = root.layoutNode;
    root.layoutNode.layout(
      const BoxConstraints.tightFor(width: 400, height: 850),
    );
    var snapshot = root.materialiseIncremental(
      const NativeTreeSnapshot.empty(),
    );
    final samples = <int>[];
    for (var i = 0; i < 1200; i++) {
      final data = ByteData(8)..setFloat64(0, i * 25.0, Endian.little);
      final watch = Stopwatch()..start();
      root.dispatchEvent(
        const NativeEventDescriptor(
          nodeId: NativeNodeId(1),
          eventType: 'scroll',
        ),
        data.buffer.asUint8List(),
      );
      owner.flushLayout();
      snapshot = root.materialiseIncremental(snapshot);
      watch.stop();
      if (i >= 200) samples.add(watch.elapsedMicroseconds);
    }
    samples.sort();
    print(
      '${nested ? 'nested' : 'plain'} total_ms=${samples.reduce((a, b) => a + b) / 1000} p99_ms=${samples[990] / 1000}',
    );
    owner.rootNode = null;
    root.deactivate();
    root.unmount();
  }
}
