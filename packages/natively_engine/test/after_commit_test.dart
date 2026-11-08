import 'package:natively_engine/natively_engine.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

class _Root extends Widget {
  const _Root();

  @override
  Element createElement() => _RootElement(this);
}

class _RootElement extends Element {
  _RootElement(super.widget);
}

class _Consumer implements MutationConsumer {
  void Function()? apply;

  @override
  void consume(MutationBatch batch) => apply?.call();
}

void main() {
  const id = NativeNodeId(1);
  const event = NativeEventDescriptor(nodeId: id, eventType: 'observed');

  for (final empty in [false, true]) {
    test(
      'acknowledges, ends transaction, observes, then effect (empty=$empty)',
      () {
        final trace = <String>[];
        final consumer = _Consumer();
        late final NativelyEngine engine;
        final root = const _Root().createElement()..mount(null, null);
        final snapshot = empty
            ? const NativeTreeSnapshot.empty()
            : NativeTreeSnapshot(
                rootId: id,
                nodes: {
                  id: NativeNode(
                    id: id,
                    viewType: const NativeViewType('UIView'),
                  ),
                },
              );

        engine = NativelyEngine(
          consumer: consumer,
          materializer: DelegateNativeTreeMaterializer(
            (_) => snapshot,
            materialiseIncrementalCallback: (_, previous) {
              return NativeMaterializationResult(
                snapshot: snapshot,
                onCommitSuccess: () => trace.add('acknowledged'),
                afterCommit: () {
                  expect(engine.state, EngineState.idle);
                  expect(engine.committedSnapshot, same(snapshot));
                  expect(engine.hasPendingFailedCommit, isFalse);
                  trace.add('effect');
                },
              );
            },
          ),
        )..rootElement = root;
        engine.registerEventCallback(event, (_) => trace.add('observed'));
        consumer.apply = () {
          trace.add('configuration');
          engine.dispatchEvent(event);
        };

        engine.flush();
        expect(
          trace,
          empty
              ? ['acknowledged', 'effect']
              : ['configuration', 'acknowledged', 'observed', 'effect'],
        );
      },
    );
  }

  test('configuration failure never invokes effect', () {
    var effects = 0;
    var failures = 0;
    final consumer = _Consumer()
      ..apply = () => throw StateError('configuration');
    final root = const _Root().createElement()..mount(null, null);
    final engine = NativelyEngine(
      consumer: consumer,
      materializer: DelegateNativeTreeMaterializer(
        (_) => const NativeTreeSnapshot.empty(),
        materialiseIncrementalCallback: (_, previous) {
          return NativeMaterializationResult(
            snapshot: previous,
            additionalMutations: const [DeleteNodeMutation(id: id)],
            afterCommit: () => effects++,
            onCommitFailure: () => failures++,
          );
        },
      ),
    )..rootElement = root;

    expect(engine.flush, throwsStateError);
    expect(effects, 0);
    expect(failures, 1);
    expect(engine.hasPendingFailedCommit, isTrue);
  });

  test(
    'effect failure preserves acknowledged snapshot without rollback or retry',
    () {
      var effects = 0;
      var failures = 0;
      final root = const _Root().createElement()..mount(null, null);
      final engine = NativelyEngine(
        consumer: _Consumer(),
        materializer: DelegateNativeTreeMaterializer(
          (_) => const NativeTreeSnapshot.empty(),
          hasPendingNativeChanges: () => false,
          materialiseIncrementalCallback: (_, previous) {
            return NativeMaterializationResult(
              snapshot: previous,
              afterCommit: () {
                effects++;
                throw StateError('effect');
              },
              onCommitFailure: () => failures++,
            );
          },
        ),
      )..rootElement = root;

      expect(engine.flush, throwsStateError);
      expect(engine.state, EngineState.idle);
      expect(engine.hasPendingFailedCommit, isFalse);
      expect(failures, 0);
      expect(effects, 1);
      engine.flush();
      expect(effects, 1);
    },
  );

  test('reset during deferred observation discards old effect', () {
    var effects = 0;
    final root = const _Root().createElement()..mount(null, null);
    final consumer = _Consumer();
    final engine = NativelyEngine(
      consumer: consumer,
      materializer: DelegateNativeTreeMaterializer(
        (_) => const NativeTreeSnapshot.empty(),
        materialiseIncrementalCallback: (_, previous) =>
            NativeMaterializationResult(
              snapshot: previous,
              additionalMutations: const [DeleteNodeMutation(id: id)],
              afterCommit: () => effects++,
            ),
      ),
    )..rootElement = root;
    engine.registerEventCallback(event, (_) => engine.reset());
    consumer.apply = () => engine.dispatchEvent(event);

    engine.flush();
    expect(effects, 0);
  });

  test('unpublished staging never applies effect', () {
    var effects = 0;
    final root = const _Root().createElement()..mount(null, null);
    final engine = NativelyEngine(
      consumer: _Consumer(),
      materializer: DelegateNativeTreeMaterializer(
        (_) => const NativeTreeSnapshot.empty(),
        materialiseIncrementalCallback: (_, previous) =>
            NativeMaterializationResult(
              snapshot: previous,
              promoteSnapshotOnCommit: false,
              additionalMutations: const [DeleteNodeMutation(id: id)],
              afterCommit: () => effects++,
            ),
      ),
    )..rootElement = root;

    engine.flush();
    expect(effects, 0);
  });
}
