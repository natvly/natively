import 'package:natively_engine/natively_engine.dart';
import 'package:natively_runtime/natively_runtime.dart';
import 'package:test/test.dart';

void main() {
  test('range lifetime survives reload and closes before restart teardown', () {
    final adapter = _Runtime();
    var calls = 0;
    var reloads = 0;
    late RuntimeSession session;
    RangePreparationResult request() => session.prepareVisibleRange(() {
      calls++;
      return RangePreparationResult.complete;
    });
    session = RuntimeSession(
      adapter: adapter,
      engine: NativelyEngine(),
      reassembleTree: () => reloads++,
      closeEvents: () => expect(request(), RangePreparationResult.closed),
      resetHost: () => expect(request(), RangePreparationResult.closed),
      disposeTree: () {},
    );
    session.start();
    expect(request(), RangePreparationResult.complete);
    adapter.reassemble();
    expect(reloads, 1);
    expect(request(), RangePreparationResult.complete);
    adapter.restart();
    expect(request(), RangePreparationResult.closed);
    expect(calls, 2);
    for (final scheduled in adapter.queue) {
      scheduled();
    }
    expect(calls, 2);
  });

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
      expect(events, ['unregister', 'reset', 'dispose']);
      adapter.queue.removeAt(0)();
      session.close();
      expect(events, ['unregister', 'reset', 'dispose']);
      expect(engine.committedSnapshot.isEmpty, isTrue);
    },
  );

  test(
    'native reset failure retains Dart resources and allows cleanup retry',
    () {
      final adapter = _Runtime();
      final events = <String>[];
      var failReset = true;
      var flushes = 0;
      late RuntimeSession session;
      session = RuntimeSession(
        adapter: adapter,
        engine: NativelyEngine(),
        reassembleTree: () => events.add('reassemble'),
        closeEvents: () => events.add('unregister'),
        resetHost: () {
          events.add('reset');
          session.close(); // Cleanup must not reenter itself.
          if (failReset) throw StateError('native ownership not released');
        },
        disposeTree: () => events.add('dispose'),
        afterFlush: () => flushes++,
      );
      session.start();
      session.requestFlush();
      expect(session.close, throwsStateError);
      expect(events, ['unregister', 'reset']);
      adapter.queue.removeAt(0)();
      adapter.reassemble();
      session.requestFlush();
      expect(flushes, 0);
      expect(adapter.queue, isEmpty);
      failReset = false;
      session.close();
      session.close();
      expect(events, ['unregister', 'reset', 'reset', 'dispose']);
    },
  );

  test('Dart disposal failure still resets engine after native release', () {
    final events = <String>[];
    final session = RuntimeSession(
      adapter: _Runtime(),
      engine: NativelyEngine(),
      reassembleTree: () {},
      closeEvents: () => events.add('unregister'),
      resetHost: () => events.add('reset'),
      disposeTree: () {
        events.add('dispose');
        throw StateError('dispose failed');
      },
    );
    expect(session.close, throwsStateError);
    session.close();
    expect(events, ['unregister', 'reset', 'dispose']);
    expect(session.engine.committedSnapshot.isEmpty, isTrue);
  });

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
        'reset',
        'dispose',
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
