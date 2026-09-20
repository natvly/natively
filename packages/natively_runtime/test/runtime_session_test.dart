import 'package:natively_engine/natively_engine.dart';
import 'package:natively_runtime/natively_runtime.dart';
import 'package:test/test.dart';

void main() {
  test(
    'teardown attempts remaining resources and reports cleanup failures',
    () {
      final events = <String>[];
      final adapter = _Runtime();
      final engine = NativelyEngine();
      final session = RuntimeSession(
        adapter: adapter,
        engine: engine,
        reassembleTree: () {},
        closeEvents: () {
          events.add('unregister');
          throw StateError('close failed');
        },
        disposeTree: () => events.add('dispose'),
        resetHost: () => events.add('reset'),
      );
      session.start();
      session.requestFlush();
      expect(session.close, throwsStateError);
      expect(events, ['unregister', 'dispose', 'reset']);
      adapter.queue.removeAt(0)();
      session.close();
      expect(events, ['unregister', 'dispose', 'reset']);
      expect(engine.committedSnapshot.isEmpty, isTrue);
    },
  );

  test(
    'flushes coalesce, reassemble preserves session, restart cancels queued work',
    () {
      final adapter = _Runtime();
      final events = <String>[];
      final session = RuntimeSession(
        adapter: adapter,
        engine: NativelyEngine(),
        reassembleTree: () => events.add('reassemble'),
        disposeTree: () => events.add('dispose'),
        closeEvents: () => events.add('unregister'),
        resetHost: () => events.add('reset'),
        afterFlush: () => events.add('flush'),
      );
      session.start();
      session.requestFlush();
      session.requestFlush();
      expect(adapter.queue.length, 1);
      expect(events, isEmpty);
      adapter.queue.removeAt(0)();
      adapter.reassemble();
      adapter.queue.removeAt(0)();
      expect(events, ['flush', 'reassemble', 'flush']);
      session.requestFlush();
      adapter.restart();
      adapter.queue.removeAt(0)();
      session.close();
      expect(events, [
        'flush',
        'reassemble',
        'flush',
        'unregister',
        'dispose',
        'reset',
      ]);
    },
  );

  test(
    'event-loop wake turns coalesce and defer to pending framework work',
    () {
      final adapter = _Runtime();
      var flushes = 0;
      final session = RuntimeSession(
        adapter: adapter,
        engine: NativelyEngine(),
        reassembleTree: () {},
        disposeTree: () {},
        closeEvents: () {},
        resetHost: () {},
        afterFlush: () => flushes++,
      );
      session.start();

      session.requestEventLoopTurn();
      session.requestEventLoopTurn();
      expect(adapter.queue.length, 1);

      adapter.queue.removeAt(0)();
      expect(flushes, 0);

      session.requestFlush();
      session.requestEventLoopTurn();
      expect(adapter.queue.length, 1);
      adapter.queue.removeAt(0)();
      expect(flushes, 1);

      session.close();
    },
  );

  test('platform frame consumes pending flush and invalidates stale timer', () {
    final adapter = _Runtime();
    var flushes = 0;
    final session = RuntimeSession(
      adapter: adapter,
      engine: NativelyEngine(),
      reassembleTree: () {},
      disposeTree: () {},
      closeEvents: () {},
      resetHost: () {},
      afterFlush: () => flushes++,
    );
    session.start();

    session.requestFlush();
    expect(adapter.queue.length, 1);
    expect(session.flushPendingNow(), isTrue);
    expect(flushes, 1);

    // The ordinary deferred callback that was queued before the platform-frame
    // service is now stale and must not flush a second time.
    adapter.queue.removeAt(0)();
    expect(flushes, 1);
    expect(session.flushPendingNow(), isFalse);

    session.close();
  });
}

class _Runtime implements RuntimeAdapter {
  final List<void Function()> queue = [];
  late void Function() reassemble;
  late void Function() restart;
  @override
  bool get runsOnPlatformThread => true;
  @override
  void schedule(void Function() callback) => queue.add(callback);
  @override
  void installLifecycleHooks({
    required void Function() reassemble,
    required void Function() restart,
  }) {
    this.reassemble = reassemble;
    this.restart = restart;
  }
}
