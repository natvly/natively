import 'package:natively_engine/natively_engine.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_runtime/natively_runtime.dart';
import 'package:test/test.dart';

void main() {
  test('existing frame service defers nested geometry and accepts reversal', () {
    const id = NativeNodeId(0);
    final adapter = _DeferredRuntime();
    final committedOcclusions = <double>[];
    var occlusion = 0.0;
    late RuntimeSession session;
    late _ProbeElement root;

    final engine = NativelyEngine(
      materializer: DelegateNativeTreeMaterializer((_) {
        return NativeTreeSnapshot(
          rootId: id,
          nodes: {
            id: NativeNode(
              id: id,
              viewType: const NativeViewType('probe'),
              properties: {'occlusion': NativeValue.double(occlusion)},
            ),
          },
        );
      }),
    );

    session = RuntimeSession(
      adapter: adapter,
      engine: engine,
      reassembleTree: () {},
      disposeTree: () {},
      closeEvents: () {},
      resetHost: () {},
    );
    session.start();

    root = _ProbeElement(const _ProbeWidget())
      ..assignScheduler(engine.dirtyQueue)
      ..mount(null, null)
      ..performRebuild();
    engine.rootElement = root;
    engine.consumer = _ProbeConsumer(() {
      expect(engine.state, EngineState.committingNative);
      committedOcclusions.add(occlusion);

      if (committedOcclusions.length == 1) {
        // Model two actual environment observations nested in native commitment.
        // Only the latest sample is eligible for the next ordinary frame.
        occlusion = 200;
        root.markNeedsBuild();
        session.requestFlush();
        expect(session.flushPendingNow(), isFalse);

        occlusion = 140;
        session.requestFlush();
        expect(session.flushPendingNow(), isFalse);
      }
    });

    engine.flush();
    expect(committedOcclusions, [0.0]);
    expect(adapter.queue.length, 1);
    expect(session.flushPendingNow(), isTrue);
    expect(committedOcclusions, [0.0, 140.0]);

    adapter.queue.removeAt(0)();
    expect(committedOcclusions, [0.0, 140.0]);

    // Cancellation reverses observed motion. No monotonicity rule or animator
    // belongs between these samples and the existing structural layout owner.
    for (final sample in [90.0, 180.0, 240.0, 0.0]) {
      occlusion = sample;
      root.markNeedsBuild();
      session.requestFlush();
      expect(session.flushPendingNow(), isTrue);
      adapter.queue.removeAt(0)();
    }

    expect(committedOcclusions, [0.0, 140.0, 90.0, 180.0, 240.0, 0.0]);
    expect(engine.state, EngineState.idle);
    session.close();
  });
}

class _ProbeWidget extends Widget {
  const _ProbeWidget();

  @override
  Element createElement() => _ProbeElement(this);
}

class _ProbeElement extends Element {
  _ProbeElement(super.widget);
}

class _ProbeConsumer implements MutationConsumer {
  _ProbeConsumer(this.onConsume);

  final void Function() onConsume;

  @override
  void consume(MutationBatch batch) {
    onConsume();
  }
}

class _DeferredRuntime implements RuntimeAdapter {
  final List<void Function()> queue = [];

  @override
  bool get runsOnPlatformThread => true;

  @override
  void schedule(void Function() callback) {
    queue.add(callback);
  }

  @override
  void installLifecycleHooks({
    required void Function() reassemble,
    required void Function() restart,
  }) {}
}
